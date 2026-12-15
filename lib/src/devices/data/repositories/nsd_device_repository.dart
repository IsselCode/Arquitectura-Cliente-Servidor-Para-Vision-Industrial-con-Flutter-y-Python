import 'dart:convert';

import 'package:issel_code_widgets/issel_core.dart';
import 'package:nsd/nsd.dart';

import '../../../../core/errors/repository_result.dart';
import '../../../../core/services/server_api.dart';
import '../../domain/entities/device_entity.dart';
import '../../domain/repositories/device_repository.dart';

class NsdDeviceRepository implements DeviceRepository {
  NsdDeviceRepository(this._serverApi);

  final ServerApi _serverApi;

  @override
  Future<AppResult<DeviceEntity>> verifyConnection({
    required String host,
    required int port,
  }) => repositoryResult(() async {
    await _serverApi.verifyConnection(host: host, port: port);
    return DeviceEntity('', host, port, const {}, false);
  });

  @override
  Future<AppResult<List<DeviceEntity>>> discover() async {
    try {
      return AppResult.success(await _discoverWithNsd());
    } on NsdError catch (error) {
      return AppResult.error(
        AppFailure(message: 'No se pudo completar la búsqueda.', cause: error),
      );
    }
  }

  Future<List<DeviceEntity>> _discoverWithNsd() async {
    final discovery = await startDiscovery('_http._tcp');
    try {
      await Future<void>.delayed(const Duration(seconds: 5));
      return [
        for (final service in discovery.services)
          if (service.host case final host? when host.isNotEmpty)
            _toDevice(service, host),
      ];
    } finally {
      await stopDiscovery(discovery);
    }
  }

  DeviceEntity _toDevice(Service service, String host) {
    final properties = {
      for (final entry in (service.txt ?? {}).entries)
        entry.key: entry.value == null
            ? ''
            : utf8.decode(entry.value!, allowMalformed: true),
    };
    return DeviceEntity(
      service.name ?? '',
      host,
      service.port ?? 80,
      properties,
      properties['license'] == 'true',
    );
  }
}
