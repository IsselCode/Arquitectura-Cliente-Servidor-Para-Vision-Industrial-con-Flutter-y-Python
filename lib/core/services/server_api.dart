import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import '../errors/exceptions.dart';
import 'camera_stream.dart';
import 'host_port_device_service.dart';

enum ServerRecoveryReason { connection, workspace, session }

enum ServerRequestPurpose { operation, workspaceLookup, recovery }

class ServerApi {
  ServerApi(
    this._server, {
    http.Client? client,
    WebSocketChannel Function(Uri)? connectSocket,
    this._storage,
  }) : _client = client ?? http.Client(),
       _connectSocket = connectSocket ?? WebSocketChannel.connect;

  final HostPortDeviceService _server;
  final http.Client _client;
  final WebSocketChannel Function(Uri) _connectSocket;
  final FlutterSecureStorage? _storage;
  ({String access, String refresh, String? uid, String? role})? _tokens;
  String? _sessionBase;
  String? _workspaceKey;
  Future<void>? _refreshing;
  Future<void> _storageQueue = Future<void>.value();
  int _session = 0;
  final _unavailable = ValueNotifier(false);
  final _isAdministrator = ValueNotifier(false);
  ServerRecoveryReason? _recoveryReason;
  Future<void>? _availabilityProbe;
  int _connectionVersion = 0;
  bool _closed = false;

  String? get currentUserUid => _tokens?.uid;
  ValueListenable<bool> get isAdministrator => _isAdministrator;
  ValueListenable<bool> get unavailable => _unavailable;
  ServerRecoveryReason? get recoveryReason => _recoveryReason;

  Future<void> clearSession() {
    _session++;
    _tokens = null;
    _isAdministrator.value = false;
    _sessionBase = null;
    _workspaceKey = null;
    _refreshing = null;
    _availabilityProbe = null;
    return _persistSession();
  }

  Future<({Uri server, bool authenticated, String? workspaceKey})?>
  restoreSession() async {
    final session = _session;
    await _storageQueue;
    final saved = await _storageOperation(
      () async => await _storage?.read(key: _storageKey),
    );
    if (saved == null || session != _session) return null;
    Object? decoded;
    try {
      decoded = jsonDecode(saved);
    } on FormatException {
      await clearSession();
      return null;
    }
    if (decoded
        case final Map data &&
            {
              'server': final String base,
              'access': final String access,
              'refresh': final String refresh,
            } when access.isNotEmpty && refresh.isNotEmpty) {
      final server = Uri.tryParse(base);
      if (server != null &&
          server.scheme == 'http' &&
          server.host.isNotEmpty &&
          server.port > 0 &&
          server.port <= 65535 &&
          server.origin == base) {
        _server.configure(host: server.host, port: server.port.toString());
        _sessionBase = base;
        final uid = data['uid'];
        _tokens = (
          access: access,
          refresh: refresh,
          uid: uid is String ? uid : null,
          role: null,
        );
        final workspaceKey = data['workspace'];
        _workspaceKey = workspaceKey is String ? workspaceKey : null;
        return _validateSession(server, session);
      }
    }
    await clearSession();
    return null;
  }

  Future<({Uri server, bool authenticated, String? workspaceKey})?>
  recoverSession() async {
    final base = _sessionBase;
    if (base != null) return _validateSession(Uri.parse(base), _session);
    if (!_server.isConfigured) return null;
    final origin = _server.baseUrl;
    await _verifyAvailability(origin);
    return (
      server: Uri.parse(origin),
      authenticated: false,
      workspaceKey: null,
    );
  }

  Future<({Uri server, bool authenticated, String? workspaceKey})>
  _validateSession(Uri server, int session) async {
    try {
      final profile = await request(
        'GET',
        '/auth/me',
        purpose: ServerRequestPurpose.recovery,
      );
      if (session == _session) {
        _isAdministrator.value = profile is Map && profile['role'] == 'admin';
      }
    } on AppException catch (error) {
      if (error.code != 'authentication_error' || session != _session) rethrow;
      await clearSession();
      return (server: server, authenticated: false, workspaceKey: null);
    }
    return (server: server, authenticated: true, workspaceKey: _workspaceKey);
  }

  void finishRecovery() {
    _connectionVersion++;
    _availabilityProbe = null;
    _recoveryReason = null;
    _unavailable.value = false;
  }

  Future<void> rememberWorkspace(String key) {
    if (_tokens == null) throw _sessionExpired;
    _workspaceKey = key;
    return _persistSession();
  }

  Future<void> _persistSession() {
    final store = _storage;
    if (store == null) return Future<void>.value();
    final tokens = _tokens;
    final data = tokens == null
        ? null
        : jsonEncode({
            'server': _sessionBase,
            'access': tokens.access,
            'refresh': tokens.refresh,
            'uid': tokens.uid,
            'workspace': _workspaceKey,
          });
    final write = _storageQueue.then(
      (_) => _storageOperation(
        () => data == null
            ? store.delete(key: _storageKey)
            : store.write(key: _storageKey, value: data),
      ),
    );
    _storageQueue = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }

  Future<T> _storageOperation<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on PlatformException {
      throw const AppException(
        message: 'No se pudo acceder a la sesión guardada.',
      );
    }
  }

  static const _storageKey = 'vision.server_session';

  void close() {
    _closed = true;
    _client.close();
    _unavailable.dispose();
    _isAdministrator.dispose();
  }

  static const _apiPrefix = '/api/v1';
  static const _incompatibleServer = AppException(
    message: 'La API de esta dirección no es compatible con la aplicación.',
  );

  Future<void> verifyConnection({
    required String host,
    required int port,
  }) async {
    final origin = Uri(scheme: 'http', host: host, port: port).origin;
    final response = await _send(
      origin,
      'GET',
      '/openapi.json',
      timeout: const Duration(seconds: 3),
    );
    if (response.statusCode != 200) throw _incompatibleServer;

    try {
      final schema = jsonDecode(utf8.decode(response.bodyBytes));
      if (schema case {
        'openapi': String(),
        'paths': {
          '$_apiPrefix/auth/login': {'post': Map()},
          '$_apiPrefix/auth/me': {'get': Map()},
          '$_apiPrefix/workspaces/': {'get': Map()},
        },
      }) {
        return;
      }
    } on FormatException {
      throw _incompatibleServer;
    }
    throw _incompatibleServer;
  }

  Future<void> login(String username, String password) async {
    if (_unavailable.value) throw _recoveryPending;
    final cleared = clearSession();
    final session = _session;
    final base = _server.baseUrl;
    await cleared;
    _checkSession(session, base);
    final response = await _send(
      base,
      'POST',
      '$_apiPrefix/auth/login',
      body: {'username': username.trim(), 'password': password},
      monitorConnection: true,
    );
    _checkSession(session, base);
    if (response.statusCode == 401) {
      throw const AppException(message: 'Usuario o contraseña incorrectos.');
    }
    _tokens = _readTokens(response);
    _isAdministrator.value = _tokens?.role == 'admin';
    _sessionBase = base;
    await _persistSession();
    _checkSession(session, base);
  }

  Future<Object?> request(
    String method,
    String path, {
    Map<String, Object?>? body,
    Map<String, Object>? queryParameters,
    int? expectedStatus,
    ServerRequestPurpose purpose = ServerRequestPurpose.operation,
  }) async {
    final response = await _request(
      method,
      path,
      body: body,
      queryParameters: queryParameters,
      purpose: purpose,
    );
    final value = _decode(response);
    if (expectedStatus != null && response.statusCode != expectedStatus) {
      throw const AppException(
        message: 'El servidor devolvió una respuesta inesperada.',
        code: 'invalid_response',
      );
    }
    return value;
  }

  Stream<CameraFrame> cameraPreview() => cameraStream()
      .where((packet) => packet is CameraPreviewPacket)
      .cast<CameraPreviewPacket>()
      .map((packet) => packet.frame);

  Stream<CameraPacket> cameraStream({String? workspace}) => Stream.multi((
    output,
  ) {
    if (_unavailable.value) {
      output.addError(_recoveryPending);
      output.close();
      return;
    }
    final token = _tokens?.access;
    final base = _sessionBase;
    if (token == null || base == null) {
      output.addError(_sessionExpired);
      output.close();
      return;
    }

    final session = _session;
    final connectionVersion = _connectionVersion;
    final decoder = CameraStreamDecoder();
    final uri = Uri.parse('$base$_apiPrefix/camera/stream');
    WebSocketChannel? channel;
    StreamSubscription<Object?>? messages;
    Timer? idle;
    var closed = false;

    Future<void> close() async {
      if (closed) return;
      closed = true;
      idle?.cancel();
      final canceled = messages?.cancel();
      channel?.sink.close().ignore();
      await canceled;
    }

    void fail(AppException error) {
      if (closed) return;
      output.addError(error);
      output.close();
      unawaited(close());
    }

    void transportFailure(AppException error) {
      if (closed) return;
      unawaited(_probeAvailability(session, base, connectionVersion));
      fail(error);
    }

    void resetIdleTimer() {
      idle?.cancel();
      idle = Timer(_cameraTimeout, () => transportFailure(_cameraIdle));
    }

    Future<void> connect() async {
      try {
        _checkSession(session, base);
        final socket = channel = _connectSocket(
          uri.replace(
            scheme: uri.scheme == 'https' ? 'wss' : 'ws',
            queryParameters: workspace == null
                ? null
                : {'workspace_key': workspace},
          ),
        );
        await socket.ready.timeout(_cameraTimeout);
        if (closed) return;
        _checkSession(session, base);
        socket.sink.add(
          jsonEncode({'type': 'authenticate', 'access_token': token}),
        );
        resetIdleTimer();
        messages = socket.stream.listen(
          (message) {
            try {
              _checkSession(session, base);
              resetIdleTimer();
              if (decoder.read(message) case final packet?) output.add(packet);
            } on AppException catch (error) {
              fail(error);
            }
          },
          onError: (Object _) => transportFailure(_cameraConnectionError),
          onDone: () async {
            if (closed) return;
            idle?.cancel();
            const disconnected = AppException(
              message: 'Se cerró la transmisión de la cámara.',
            );
            if (!_isCurrentConnection(session, base, connectionVersion)) {
              fail(disconnected);
              return;
            }
            final closeCode = socket.closeCode;
            if (closeCode == 1008 || (closeCode == 4403 && workspace != null)) {
              // The socket uses 4403 for both an inactive workspace and a
              // denied role. The inference endpoint distinguishes them.
              final path = closeCode == 4403
                  ? '/workspaces/${Uri.encodeComponent(workspace!)}/inference'
                  : '/auth/me';
              try {
                _checkSession(session, base);
                await request('GET', path);
                _checkSession(session, base);
              } on AppException catch (error) {
                fail(error);
                return;
              }
              fail(disconnected);
              return;
            }
            if (closeCode == 4403) {
              fail(_forbidden);
              return;
            }
            transportFailure(disconnected);
          },
        );
      } on AppException catch (error) {
        fail(error);
      } on TimeoutException {
        transportFailure(_cameraConnectionError);
      } on WebSocketChannelException {
        transportFailure(_cameraConnectionError);
      }
    }

    output.onCancel = close;
    unawaited(connect());
  });

  static const _cameraTimeout = Duration(seconds: 10);
  static const _cameraIdle = AppException(
    message: 'La cámara no envió una imagen a tiempo.',
  );
  static const _cameraConnectionError = AppException(
    message: 'No se pudo conectar a la transmisión de la cámara.',
  );

  Future<Uint8List> requestPng(String method, String path) async {
    final response = await _request(method, path);
    final type = response.headers['content-type']?.split(';').first.trim();
    if (type != 'image/png' || response.bodyBytes.isEmpty) {
      throw const AppException(
        message: 'El servidor no devolvió una imagen PNG válida.',
      );
    }
    return response.bodyBytes;
  }

  Future<({Uint8List bytes, Map<String, String> headers})> getBytes(
    String path, {
    required String contentType,
  }) async {
    final response = await _request('GET', path);
    final headers = {
      for (final entry in response.headers.entries)
        entry.key.toLowerCase(): entry.value,
    };
    final type = headers['content-type']?.split(';').first.trim().toLowerCase();
    if (response.statusCode != 200 ||
        type != contentType ||
        response.bodyBytes.isEmpty) {
      throw const AppException(
        message: 'El servidor devolvió un archivo no válido.',
        code: 'invalid_response',
      );
    }
    return (bytes: response.bodyBytes, headers: headers);
  }

  Future<http.Response> _request(
    String method,
    String path, {
    Map<String, Object?>? body,
    Map<String, Object>? queryParameters,
    ServerRequestPurpose purpose = ServerRequestPurpose.operation,
  }) async {
    final duringRecovery = purpose == ServerRequestPurpose.recovery;
    if (!duringRecovery && _unavailable.value) throw _recoveryPending;
    final tokens = _tokens;
    final base = _sessionBase;
    if (tokens == null || base == null) throw _sessionExpired;
    final session = _session;
    final version = _connectionVersion;
    _checkSession(session, base);
    final requestPath = '$_apiPrefix$path';
    void checkRetry() {
      if (!duringRecovery &&
          (_unavailable.value || version != _connectionVersion)) {
        throw _recoveryPending;
      }
    }

    Future<http.Response> send(String token) => _send(
      base,
      method,
      requestPath,
      body: body,
      queryParameters: queryParameters,
      token: token,
      monitorConnection: true,
    );
    try {
      var response = await send(tokens.access);
      _checkSession(session, base);
      if (response.statusCode == 401) {
        checkRetry();
        if (_refreshing case final pending?) {
          await pending;
        } else if (_tokens == tokens) {
          await (_refreshing = _renew(session, base, tokens.refresh));
        }
        _checkSession(session, base);
        checkRetry();
        final renewed = _tokens;
        if (renewed == null) throw _sessionExpired;
        response = await send(renewed.access);
        _checkSession(session, base);
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        _decode(response);
      }
      return response;
    } on AppException catch (error) {
      final reason = switch (error.code) {
        'authentication_error' when !duringRecovery =>
          ServerRecoveryReason.session,
        'workspace_inactive' when purpose == ServerRequestPurpose.operation =>
          ServerRecoveryReason.workspace,
        _ => null,
      };
      if (reason != null && _beginRecovery(reason, session, base, version)) {
        throw _recoveryPending;
      }
      rethrow;
    }
  }

  Future<void> _renew(int session, String base, String refresh) async {
    try {
      final response = await _send(
        base,
        'POST',
        '$_apiPrefix/auth/refresh',
        body: {'refresh_token': refresh},
        monitorConnection: true,
      );
      _checkSession(session, base);
      _tokens = _readTokens(response);
      _isAdministrator.value = _tokens?.role == 'admin';
      await _persistSession();
    } finally {
      if (session == _session) _refreshing = null;
    }
  }

  void _checkSession(int session, String base) {
    if (session != _session || _server.baseUrl != base) throw _sessionExpired;
  }

  bool _isCurrentConnection(int session, String base, int version) =>
      !_closed &&
      session == _session &&
      _server.isConfigured &&
      base == _server.baseUrl &&
      version == _connectionVersion;

  bool _beginRecovery(
    ServerRecoveryReason reason,
    int session,
    String base,
    int version,
  ) {
    if (!_isCurrentConnection(session, base, version)) return false;
    if (!_unavailable.value) {
      _recoveryReason = reason;
      _unavailable.value = true;
    }
    return true;
  }

  Future<void> _probeAvailability(int session, String base, int version) async {
    if (!_isCurrentConnection(session, base, version) || _unavailable.value) {
      return;
    }
    if (_availabilityProbe case final pending?) return pending;
    final probe = _availabilityProbe = _checkAvailability(
      session,
      base,
      version,
    );
    try {
      await probe;
    } finally {
      if (identical(_availabilityProbe, probe)) _availabilityProbe = null;
    }
  }

  Future<void> _checkAvailability(int session, String base, int version) async {
    try {
      await _verifyAvailability(base);
    } on AppException {
      _beginRecovery(ServerRecoveryReason.connection, session, base, version);
    }
  }

  Future<void> _verifyAvailability(String base) async {
    // A 401 here still confirms that the API is reachable.
    final response = await _send(
      base,
      'GET',
      '$_apiPrefix/auth/me',
      token: _tokens?.access,
      timeout: const Duration(seconds: 3),
    );
    if (response.statusCode >= 500) {
      throw const AppException(message: 'La estación aún no está disponible.');
    }
  }

  Future<http.Response> _send(
    String base,
    String method,
    String path, {
    Map<String, Object?>? body,
    Map<String, Object>? queryParameters,
    String? token,
    Duration timeout = const Duration(seconds: 15),
    bool monitorConnection = false,
  }) async {
    final session = _session;
    final version = _connectionVersion;
    final uri = Uri.parse('$base$path');
    final request = http.Request(
      method,
      queryParameters == null
          ? uri
          : uri.replace(queryParameters: queryParameters),
    )..followRedirects = false;
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    try {
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
      if (monitorConnection &&
          (response.statusCode == 502 || response.statusCode == 504)) {
        await _probeAvailability(session, base, version);
      }
      return response;
    } on TimeoutException {
      if (monitorConnection) await _probeAvailability(session, base, version);
      throw const AppException(
        message: 'El servidor tardó demasiado en responder.',
        code: 'request_timeout',
      );
    } on http.ClientException {
      // A response can be lost after the station accepted the operation.
      if (monitorConnection) await _probeAvailability(session, base, version);
      throw const AppException(
        message: 'No se pudo conectar al servidor.',
        code: 'connection_error',
      );
    }
  }

  static const _sessionExpired = AppException(
    message: 'La sesión del servidor venció. Vuelve a iniciar sesión.',
    code: 'authentication_error',
  );

  static const _recoveryPending = AppException(
    message: 'Recupera la conexión con la estación para continuar.',
    code: 'station_recovery_required',
  );

  static const _forbidden = AppException(
    message: 'Tu cuenta no tiene permiso para esta operación.',
    code: 'authorization_error',
  );

  ({String access, String refresh, String? uid, String? role}) _readTokens(
    http.Response response,
  ) {
    final decoded = _decode(response);
    if (decoded
        case final Map data &&
            {
              'access_token': final String access,
              'refresh_token': final String refresh,
            } when access.isNotEmpty && refresh.isNotEmpty) {
      final uid = data['uid'];
      final role = data['role'];
      return (
        access: access,
        refresh: refresh,
        uid: uid is String ? uid : null,
        role: role is String ? role : null,
      );
    }
    throw const AppException(
      message: 'El servidor no devolvió una sesión válida.',
    );
  }

  Object? _decode(http.Response response) {
    if (response.statusCode == 401) throw _sessionExpired;
    Object? decoded;
    if (response.bodyBytes.isNotEmpty) {
      try {
        decoded = jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        if (response.statusCode == 403) throw _forbidden;
        if (response.statusCode == 404) throw _notFound;
        throw const AppException(
          message: 'El servidor devolvió una respuesta no válida.',
          code: 'invalid_response',
        );
      }
    }
    if (response.statusCode == 403) {
      // The backend uses authorization_error for both workspace and role checks.
      if (decoded case {
        'error': {
          'code': 'authorization_error',
          'detail': 'Workspace must be active',
        },
      }) {
        throw const AppException(
          message: 'El workspace ya no está activo en la estación.',
          code: 'workspace_inactive',
        );
      }
      throw _forbidden;
    }
    if (response.statusCode >= 200 && response.statusCode < 300) return decoded;
    if (decoded case {
      'error': final Map error && {'detail': final String detail},
    }) {
      final code = error['code'];
      if (response.statusCode == 404 && code != 'training_not_found') {
        throw _notFound;
      }
      throw AppException(
        message: detail,
        code: code is String ? code : null,
        cause: error['meta'],
      );
    }
    if (response.statusCode == 404) throw _notFound;
    throw const AppException(
      message: 'El servidor no pudo completar la operación.',
    );
  }

  static const _notFound = AppException(
    message: 'El recurso no está disponible en este servidor.',
    code: 'not_found',
  );
}
