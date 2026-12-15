import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:issel_code_widgets/issel_app.dart';
import 'package:issel_code_widgets/issel_core.dart';

import '../../../inspection_setup/domain/entities/inspection_feature.dart';
import '../../../inspection_setup/domain/repositories/inspection_features_repository.dart';
import '../../../inspection_setup/domain/repositories/machine_io_repository.dart';
import '../../domain/entities/inspection.dart';
import '../../domain/repositories/evaluation_repository.dart';

class EvaluationController extends IsselController {
  EvaluationController({
    required this._repository,
    required this._features,
    required this._workspace,
    this._serverUnavailable,
    this._canResume,
  });

  final EvaluationRepository _repository;
  final InspectionFeaturesRepository _features;
  final String _workspace;
  final ValueListenable<bool>? _serverUnavailable;
  final bool Function()? _canResume;

  PieceCounters? counters;
  InspectionUpdate? latest;
  double? triggerToSendMs;
  InspectionResult? visibleInspection;
  Map<String, String> featureNames = const {};
  bool connected = false;
  AppFailure? sessionFailure;
  AppFailure? commandFailure;
  AppFailure? countersFailure;
  AppFailure? streamFailure;
  AppFailure? featuresFailure;

  InferenceSession? _session;
  InferencePhase? _command;
  Future<AppResult<InferenceSession>>? _sessionRead;
  Future<AppResult<PieceCounters>>? _counterRead;
  Future<AppResult<List<InspectionFeature>>>? _featureRead;
  StreamSubscription<EvaluationEvent>? _subscription;
  Timer? _reconnectTimer;
  Timer? _inspectionDisplayTimer;
  final _preview = ValueNotifier<InspectionImage?>(null);
  bool _usesSessionEvents = false;
  int _sessionEventVersion = 0;

  ValueListenable<InspectionImage?> get preview => _preview;
  bool get recovering => _serverUnavailable?.value ?? false;

  InferencePhase? get phase => _command ?? _session?.phase;
  String? get sessionError => _session?.error;
  bool get commanding => _command != null;
  bool get canStart =>
      !isDisposed &&
      !recovering &&
      !commanding &&
      phase == InferencePhase.stopped;
  bool get canStop =>
      !isDisposed &&
      !recovering &&
      !commanding &&
      switch (phase) {
        InferencePhase.ready ||
        InferencePhase.busy ||
        InferencePhase.starting ||
        InferencePhase.error => true,
        _ => false,
      };
  bool get canRetry =>
      !recovering &&
      ((streamFailure != null && _subscription == null) ||
          sessionFailure != null ||
          countersFailure != null ||
          featuresFailure != null);

  void open() {
    _serverUnavailable?.addListener(_connectionChanged);
    retry();
  }

  void _connectionChanged() {
    if (!recovering) {
      if (_canResume?.call() == false) return;
      unawaited(_refreshSession());
      retry();
      return;
    }
    _reconnectTimer?.cancel();
    unawaited(_subscription?.cancel());
    _subscription = null;
    connected = false;
    _preview.value = null;
    _session = null;
    _sessionRead = null;
    _counterRead = null;
    _featureRead = null;
    sessionFailure = null;
    commandFailure = null;
    countersFailure = null;
    featuresFailure = null;
    streamFailure = null;
    _sessionEventVersion++;
    _inspectionDisplayTimer?.cancel();
    visibleInspection = null;
    notifyIfActive();
  }

  void retry() {
    if (isDisposed || recovering) return;
    if (sessionFailure != null) unawaited(_refreshSession());
    unawaited(_refreshCounters());
    unawaited(_refreshFeatures());
    if (_subscription == null) {
      _reconnectTimer?.cancel();
      _connect();
    }
  }

  String toolName(InspectionToolResult tool) =>
      featureNames[tool.id] ??
      InspectionToolType.values
          .where((type) => type.apiValue == tool.type)
          .firstOrNull
          ?.label ??
      tool.type;

  Future<AppResult<InferenceSession>> start() => _changeSession(starting: true);
  Future<AppResult<InferenceSession>> stop() => _changeSession(starting: false);

  Future<AppResult<InferenceSession>> _changeSession({
    required bool starting,
  }) async {
    if (starting ? !canStart : !canStop) {
      return const AppResult.error(
        AppFailure(message: 'La sesión cambió de estado. Vuelve a intentarlo.'),
      );
    }
    _sessionRead = null;
    commandFailure = null;
    _command = starting ? InferencePhase.starting : InferencePhase.stopping;
    final sessionVersion = _sessionEventVersion;
    notifyIfActive();
    final result = await (starting
        ? _repository.start(_workspace)
        : _repository.stop(_workspace));
    if (isDisposed) return result;
    _command = null;
    switch (result) {
      case AppSuccess(:final value):
        if (_sessionEventVersion == sessionVersion) {
          _session = value;
          sessionFailure = null;
        }
        if (starting) unawaited(_refreshFeatures());
      case AppError(:final failure):
        if (!recovering) commandFailure = failure;
        if (!_usesSessionEvents || !connected) unawaited(_refreshSession());
    }
    notifyIfActive();
    return result;
  }

  Future<void> _refreshSession() async {
    if (recovering || commanding || _sessionRead != null) return;
    final request = _sessionRead = _repository.loadSession(_workspace);
    final result = await request;
    if (isDisposed || !identical(_sessionRead, request)) return;
    _sessionRead = null;
    final previous = (_session, sessionFailure?.message);
    switch (result) {
      case AppSuccess(:final value):
        _session = value;
        sessionFailure = null;
      case AppError(:final failure):
        sessionFailure = failure;
    }
    if (previous != (_session, sessionFailure?.message)) notifyIfActive();
  }

  Future<void> _refreshCounters() async {
    if (recovering) return;
    final request = _counterRead = _repository.loadCounters(_workspace);
    final result = await request;
    // A newer reload or a confirmed WebSocket result supersedes this request.
    if (isDisposed || !identical(_counterRead, request)) return;
    _counterRead = null;
    switch (result) {
      case AppSuccess(:final value):
        counters = value;
        countersFailure = null;
      case AppError(:final failure):
        countersFailure = failure;
    }
    notifyIfActive();
  }

  Future<void> _refreshFeatures() async {
    if (recovering || _featureRead != null) return;
    final request = _featureRead = _features.list(_workspace);
    final result = await request;
    if (isDisposed || !identical(_featureRead, request)) return;
    _featureRead = null;
    switch (result) {
      case AppSuccess(:final value):
        featureNames = {
          for (final feature in value)
            if (feature.type != InspectionToolType.positionAdjustment)
              feature.id.toString(): switch (feature.tag?.trim()) {
                final tag? when tag.isNotEmpty => tag,
                _ => feature.type.label,
              },
        };
        featuresFailure = null;
      case AppError(:final failure):
        featuresFailure = failure;
    }
    notifyIfActive();
  }

  void _connect() {
    if (isDisposed || recovering) return;
    _subscription = _repository
        .watchInspections(_workspace)
        .listen(
          _receive,
          onError: (Object error) => _disconnect(
            error is AppException
                ? AppFailure.fromException(error)
                : const AppFailure(message: 'Se interrumpió la transmisión.'),
          ),
          onDone: () => _disconnect(
            const AppFailure(message: 'Se cerró la transmisión de la cámara.'),
          ),
          cancelOnError: true,
        );
    notifyIfActive();
  }

  void _receive(EvaluationEvent event) {
    switch (event) {
      case EvaluationPreviewFrame(:final image):
        _preview.value = image;
        return;
      case EvaluationConnected(:final hasSessionStatus):
        final reconnecting = streamFailure != null;
        connected = true;
        streamFailure = null;
        _usesSessionEvents = hasSessionStatus;
        if (!hasSessionStatus) unawaited(_refreshSession());
        if (reconnecting) {
          unawaited(_refreshCounters());
          unawaited(_refreshFeatures());
        }
      case EvaluationSessionChanged(:final session):
        _usesSessionEvents = true;
        _sessionEventVersion++;
        _sessionRead = null;
        _session = session;
        sessionFailure = null;
      case InspectionResult(counters: final totals):
        latest = event;
        triggerToSendMs = null;
        visibleInspection = event;
        _inspectionDisplayTimer?.cancel();
        _inspectionDisplayTimer = Timer(const Duration(milliseconds: 1500), () {
          visibleInspection = null;
          notifyIfActive();
        });
        if (totals != null) _updateCounters(totals);
      case InspectionSent(:final frameId, :final triggerToSendMs):
        if (latest case InspectionResult(
          frameId: final latestId,
        ) when latestId == frameId) {
          this.triggerToSendMs = triggerToSendMs;
        } else {
          return;
        }
      case EvaluationCountersChanged(counters: final totals):
        _updateCounters(totals);
      case InspectionError(code: 'plc_trigger_error', :final detail):
        if (!_usesSessionEvents) {
          _sessionRead = null;
          _session = (phase: InferencePhase.error, error: detail);
          sessionFailure = null;
        }
      case InspectionError(:final code):
        latest = event;
        triggerToSendMs = null;
        _inspectionDisplayTimer?.cancel();
        visibleInspection = null;
        if (code == 'inspection_publication_error') {
          unawaited(_refreshCounters());
        }
    }
    notifyIfActive();
  }

  void _updateCounters(PieceCounters totals) {
    _counterRead = null;
    counters = totals;
    countersFailure = null;
  }

  void _disconnect(AppFailure failure) {
    if (isDisposed || recovering) return;
    _subscription = null;
    connected = false;
    _preview.value = null;
    streamFailure = failure;
    if (!_requiresAccess(failure)) {
      if (_session == null && sessionFailure == null) {
        unawaited(_refreshSession());
      }
      _reconnectTimer = Timer(const Duration(seconds: 3), _connect);
    }
    notifyIfActive();
  }

  bool _requiresAccess(AppFailure? failure) => switch (failure?.code) {
    'authentication_error' || 'authorization_error' => true,
    _ => false,
  };

  @override
  void dispose() {
    _serverUnavailable?.removeListener(_connectionChanged);
    _reconnectTimer?.cancel();
    _inspectionDisplayTimer?.cancel();
    unawaited(_subscription?.cancel());
    _preview.dispose();
    super.dispose();
  }
}
