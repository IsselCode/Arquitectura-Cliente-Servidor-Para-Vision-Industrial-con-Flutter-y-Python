import 'package:issel_code_widgets/issel_core.dart';

import '../../../../core/errors/repository_result.dart';
import '../../../../core/services/server_api.dart';
import '../../domain/repositories/auth_repository.dart';

class ServerAuthRepository implements AuthRepository {
  const ServerAuthRepository(this._api);

  final ServerApi _api;

  @override
  Future<AppResult<void>> authenticate(String username, String password) =>
      repositoryResult(() => _api.login(username, password));

  @override
  Future<AppResult<RestoredSession?>> restoreSession() =>
      repositoryResult(_api.restoreSession);

  @override
  Future<AppResult<void>> clearSession() => repositoryResult(_api.clearSession);
}
