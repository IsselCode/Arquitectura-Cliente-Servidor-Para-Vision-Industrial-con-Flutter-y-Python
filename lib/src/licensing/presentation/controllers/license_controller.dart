import 'package:issel_code_widgets/issel_app.dart';
import 'package:issel_code_widgets/issel_core.dart';

import '../../domain/entities/license_entity.dart';
import '../../domain/repositories/license_repository.dart';

class LicenseController extends IsselController {
  LicenseController({required this._repository});

  final LicenseRepository _repository;
  LicenseEntity? license;
  bool _activating = false;

  Future<AppResult<LicenseEntity>> activateLicense(String key) async {
    if (_activating) {
      return const AppResult.error(
        AppFailure(message: 'Ya se está activando la licencia.'),
      );
    }
    _activating = true;
    try {
      return await _load(_repository.activateLicense(key));
    } finally {
      if (!isDisposed) _activating = false;
    }
  }

  Future<AppResult<LicenseEntity>> verifyLicense() =>
      _load(_repository.verifyLicense());

  Future<AppResult<LicenseEntity>> _load(
    Future<AppResult<LicenseEntity>> operation,
  ) async {
    final result = await operation;
    if (result case AppSuccess<LicenseEntity>(:final value) when !isDisposed) {
      license = value;
      notifyIfActive();
    }
    return result;
  }
}
