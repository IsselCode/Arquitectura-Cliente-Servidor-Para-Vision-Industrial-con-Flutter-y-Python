import 'package:issel_code_widgets/issel_core.dart';

import '../../../../core/errors/repository_result.dart';
import '../../../../core/services/server_api.dart';
import '../../domain/entities/config_entity.dart';
import '../../domain/repositories/workspace_repository.dart';

class ServerWorkspaceRepository implements WorkspaceRepository {
  ServerWorkspaceRepository({required this.serverApi});

  final ServerApi serverApi;

  @override
  Future<AppResult<List<ConfigEntity>>> listConfigs() =>
      repositoryResult(_listConfigs);

  Future<List<ConfigEntity>> _listConfigs({
    ServerRequestPurpose purpose = ServerRequestPurpose.operation,
  }) async {
    final response = await serverApi.request(
      'GET',
      '/workspaces',
      purpose: purpose,
    );
    if (response is! List) {
      throw const AppException(
        message: 'Formato de configuraciones no válido.',
      );
    }
    return response.map(_readWorkspace).toList();
  }

  @override
  Future<AppResult<ConfigEntity?>> loadActiveConfig() =>
      repositoryResult(() async {
        final config = await _findActiveConfig(ServerRequestPurpose.operation);
        if (config != null) await serverApi.rememberWorkspace(config.filename);
        return config;
      });

  @override
  Future<AppResult<ConfigEntity?>> restoreConfig(String? key) =>
      repositoryResult(() async {
        const purpose = ServerRequestPurpose.recovery;
        var config = await _findActiveConfig(purpose);
        if (config == null && key != null) {
          config = (await _listConfigs(
            purpose: purpose,
          )).where((config) => config.filename == key).firstOrNull;
          if (config != null) {
            try {
              await _activateConfig(key, purpose: purpose);
            } on AppException catch (error) {
              if (error.code != 'inference_conflict') rethrow;
              config = await _findActiveConfig(purpose);
              if (config == null) rethrow;
            }
          }
        }
        if (config != null) await serverApi.rememberWorkspace(config.filename);
        return config;
      });

  Future<ConfigEntity?> _findActiveConfig(ServerRequestPurpose purpose) async {
    try {
      final response = await serverApi.request(
        'GET',
        '/workspaces/status',
        purpose: purpose,
        expectedStatus: 200,
      );
      return response == null ? null : _readWorkspace(response);
    } on AppException catch (error) {
      if (error.code != 'not_found') rethrow;
    }
    // Older stations expose inference status only for the active workspace.
    final lookupPurpose = purpose == ServerRequestPurpose.recovery
        ? purpose
        : ServerRequestPurpose.workspaceLookup;
    for (final config in await _listConfigs(purpose: purpose)) {
      if (await _isActiveConfig(config.filename, purpose: lookupPurpose)) {
        return config;
      }
    }
    return null;
  }

  Future<bool> _isActiveConfig(
    String key, {
    required ServerRequestPurpose purpose,
  }) async {
    try {
      final status = await serverApi.request(
        'GET',
        '${_workspacePath(key)}/inference',
        purpose: purpose,
      );
      return switch (status) {
        {'workspace_key': final String activeKey} => activeKey == key,
        _ => false,
      };
    } on AppException catch (error) {
      switch (error.code) {
        case 'workspace_inactive':
        case 'authorization_error':
        case 'not_found':
          return false;
        default:
          rethrow;
      }
    }
  }

  @override
  Future<AppResult<ConfigEntity>> createConfig(String name) =>
      repositoryResult(() async {
        final response = await serverApi.request(
          'POST',
          '/workspaces',
          body: {'display_name': name},
        );
        return _readWorkspace(response);
      });

  @override
  Future<AppResult<ConfigEntity>> renameConfig(String key, String name) =>
      repositoryResult(() async {
        final response = await serverApi.request(
          'PATCH',
          _workspacePath(key),
          body: {'display_name': name},
        );
        return _readWorkspace(response);
      });

  @override
  Future<AppResult<void>> deleteConfig(String key) =>
      repositoryResult(() async {
        await serverApi.request('DELETE', _workspacePath(key));
      });

  @override
  Future<AppResult<void>> selectConfig(String key) =>
      repositoryResult(() async {
        await _activateConfig(key);
        await serverApi.rememberWorkspace(key);
      });

  Future<void> _activateConfig(
    String key, {
    ServerRequestPurpose purpose = ServerRequestPurpose.operation,
  }) async {
    await serverApi.request(
      'POST',
      '${_workspacePath(key)}/select',
      purpose: purpose,
    );
  }

  String _workspacePath(String key) =>
      '/workspaces/${Uri.encodeComponent(key)}';

  ConfigEntity _readWorkspace(Object? response) {
    if (response case {
      'workspace_key': final String key,
      'display_name': final String name,
      'created_at': final String createdAt,
    }) {
      return ConfigEntity(
        dpName: name,
        filename: key,
        createdAt: DateTime.tryParse(createdAt),
      );
    }
    throw const AppException(message: 'Formato de configuración no válido.');
  }
}
