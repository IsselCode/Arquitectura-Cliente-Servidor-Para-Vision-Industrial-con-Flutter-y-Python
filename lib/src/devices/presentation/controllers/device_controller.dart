import 'package:arquitectura_cliente_sistema_vision/core/services/host_port_device_service.dart';
import 'package:issel_code_widgets/issel_app.dart';
import 'package:issel_code_widgets/issel_core.dart';

import '../../domain/entities/device_entity.dart';
import '../../domain/repositories/device_repository.dart';

class DeviceController extends IsselController {
  final DeviceRepository repository;
  final HostPortDeviceService hostPortDeviceService;

  DeviceController({
    required this.repository,
    required this.hostPortDeviceService,
  });

  // Device
  DeviceEntity? _device;
  DeviceEntity? get device => _device;
  void selectDevice(DeviceEntity value) {
    _device = value;
    hostPortDeviceService.configure(
      host: value.host,
      port: value.port.toString(),
    );
  }

  Future<AppResult<List<DeviceEntity>>> discover() => repository.discover();

  Future<AppResult<DeviceEntity>> verifyConnection({
    required String host,
    required int port,
  }) => repository.verifyConnection(host: host, port: port);
}
