import 'package:issel_code_widgets/issel_core.dart';

import '../entities/license_entity.dart';

abstract interface class LicenseRepository {
  Future<AppResult<LicenseEntity>> activateLicense(String key);
  Future<AppResult<LicenseEntity>> verifyLicense();
}
