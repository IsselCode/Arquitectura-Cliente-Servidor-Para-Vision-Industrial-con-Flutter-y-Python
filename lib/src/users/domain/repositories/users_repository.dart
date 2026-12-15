import 'package:issel_code_widgets/issel_core.dart';

import '../entities/server_user.dart';

abstract interface class UsersRepository {
  String? get currentUserUid;

  Future<AppResult<List<ServerUser>>> listUsers({String? name});
  Future<AppResult<ServerUser>> createUser(NewUser user);
  Future<AppResult<ServerUser>> updateUser(String uid, UserChanges changes);
  Future<AppResult<void>> deleteUser(String uid);
}
