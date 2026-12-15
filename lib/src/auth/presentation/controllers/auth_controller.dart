import 'package:issel_code_widgets/issel_app.dart';
import 'package:issel_code_widgets/issel_core.dart';

import '../../domain/repositories/auth_repository.dart';

class AuthController extends IsselController {
  AuthController({required this._repository});

  final AuthRepository _repository;

  Future<AppResult<void>> authenticate(String name, String password) =>
      _repository.authenticate(name, password);

  Future<AppResult<RestoredSession?>> restoreSession() =>
      _repository.restoreSession();

  Future<AppResult<void>> clearSession() => _repository.clearSession();
}
