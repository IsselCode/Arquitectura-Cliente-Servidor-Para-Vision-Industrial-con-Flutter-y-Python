import 'package:issel_code_widgets/issel_core.dart';

import '../entities/device_entity.dart';

abstract interface class DeviceRepository {
  Future<AppResult<List<DeviceEntity>>> discover();

  Future<AppResult<DeviceEntity>> verifyConnection({
    required String host,
    required int port,
  });
}
