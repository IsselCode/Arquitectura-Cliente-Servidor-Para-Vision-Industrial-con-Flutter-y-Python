import 'package:issel_code_widgets/issel_core.dart';

typedef RestoredSession = ({
  Uri server,
  bool authenticated,
  String? workspaceKey,
});

abstract interface class AuthRepository {
  Future<AppResult<void>> authenticate(String username, String password);
  Future<AppResult<RestoredSession?>> restoreSession();
  Future<AppResult<void>> clearSession();
}
