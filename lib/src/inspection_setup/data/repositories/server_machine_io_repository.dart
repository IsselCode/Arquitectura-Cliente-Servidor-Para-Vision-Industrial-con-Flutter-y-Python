import 'package:issel_code_widgets/issel_core.dart';

import '../../../../core/errors/repository_result.dart';
import '../../../../core/services/server_api.dart';
import '../../domain/repositories/machine_io_repository.dart';

class ServerMachineIoRepository implements MachineIoRepository {
  const ServerMachineIoRepository(this._api);

  final ServerApi _api;

  String _path(String workspace) =>
      '/workspaces/${Uri.encodeComponent(workspace)}';

  @override
  Future<AppResult<MachineSettings>> load(String workspace) => repositoryResult(
    () async {
      return _settings(await _api.request('GET', '${_path(workspace)}/config'));
    },
  );

  @override
  Future<AppResult<PlcStatus>> plcStatus(String workspace) =>
      repositoryResult(() async {
        return _status(
          await _api.request('GET', '${_path(workspace)}/plc/status'),
        );
      });

  @override
  Future<AppResult<MachineSettings>> update(
    String workspace, {
    String? ip,
    bool? externalScanner,
    int? ok,
    int? ng,
  }) => repositoryResult(() async {
    return _settings(
      await _api.request(
        'PATCH',
        '${_path(workspace)}/config',
        body: {
          if (ip != null) 'config_plc': {'ip': ip},
          'external_scanner': ?externalScanner,
          'ok_piece': ?ok,
          'ng_piece': ?ng,
        },
      ),
    );
  });

  @override
  Future<AppResult<PieceCounters>> resetCounters(String workspace) =>
      repositoryResult(() async {
        return _counters(
          await _api.request('POST', '${_path(workspace)}/counters/reset'),
        );
      });

  @override
  Future<AppResult<bool>> setLight(String workspace, bool enabled) =>
      repositoryResult(() async {
        final response = await _api.request(
          'POST',
          '${_path(workspace)}/plc/outputs/q1',
          body: {'value': enabled},
        );
        if (response case {
          'output_name': 'q1',
          'value': final bool value,
          'success': final bool success,
        }) {
          if (success) return value;
          throw const AppException(
            message: 'El PLC no confirmó el cambio de iluminación.',
          );
        }
        throw _invalidResponse;
      });

  MachineSettings _settings(Object? response) {
    if (response case {
      'config_plc': {'ip': final String ip},
      'external_scanner': final bool externalScanner,
      'plc_status': final Object? plc,
    }) {
      return (
        ip: ip,
        externalScanner: externalScanner,
        counters: _counters(response),
        plc: _status(plc),
      );
    }
    throw _invalidResponse;
  }

  PieceCounters _counters(Object? response) {
    if (response case {'ok_piece': final int ok, 'ng_piece': final int ng}) {
      return (ok: ok, ng: ng);
    }
    throw _invalidResponse;
  }

  PlcStatus _status(Object? response) {
    if (response case {
      'connected': final bool connected,
      'connected_ip': final Object? ip,
    } when ip == null || ip is String) {
      return (connected: connected, connectedIp: ip as String?);
    }
    throw _invalidResponse;
  }

  static const _invalidResponse = AppException(
    message: 'El servidor devolvió datos de configuración I/O no válidos.',
  );
}
