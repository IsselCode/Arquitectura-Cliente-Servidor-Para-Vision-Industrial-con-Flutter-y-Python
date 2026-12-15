import 'package:issel_code_widgets/issel_core.dart';

import '../../../../core/errors/repository_result.dart';
import '../../../../core/services/server_api.dart';
import '../../domain/entities/server_user.dart';
import '../../domain/repositories/users_repository.dart';

class ServerUsersRepository implements UsersRepository {
  ServerUsersRepository(this._api);

  final ServerApi _api;
  static final _roles = UserRole.values.asNameMap();

  @override
  String? get currentUserUid => _api.currentUserUid;

  @override
  Future<AppResult<List<ServerUser>>> listUsers({String? name}) =>
      _userResult(() async {
        final response = await _api.request(
          'GET',
          '/users',
          queryParameters: name == null || name.isEmpty ? null : {'name': name},
        );
        if (response is! List) {
          throw const AppException(
            message: 'El servidor devolvió un listado de usuarios no válido.',
          );
        }
        return response.map(_readUser).toList(growable: false);
      });

  @override
  Future<AppResult<ServerUser>> createUser(NewUser user) =>
      _userResult(() async {
        final response = await _api.request(
          'POST',
          '/users',
          body: {
            'username': user.username,
            'display_name': user.displayName,
            'password': user.password,
            'role': user.role.name,
          },
        );
        return _readUser(response);
      });

  @override
  Future<AppResult<ServerUser>> updateUser(String uid, UserChanges changes) =>
      _userResult(() async {
        final response = await _api.request(
          'PATCH',
          '/users/${Uri.encodeComponent(uid)}',
          body: {
            'username': ?changes.username,
            'display_name': ?changes.displayName,
            'password': ?changes.password,
            'role': ?changes.role?.name,
            'is_active': ?changes.isActive,
          },
        );
        return _readUser(response);
      });

  @override
  Future<AppResult<void>> deleteUser(String uid) => _userResult(() async {
    await _api.request('DELETE', '/users/${Uri.encodeComponent(uid)}');
  });

  ServerUser _readUser(Object? entry) {
    if (entry case {
      'uid': final String uid,
      'display_name': final String name,
      'username': final String username,
      'role': final String role,
      'is_active': final bool active,
      'created_at': final String createdAt,
    } when uid.isNotEmpty) {
      final userRole = _roles[role];
      final creationDate = DateTime.tryParse(createdAt);
      if (userRole != null && creationDate != null) {
        return (
          uid: uid,
          displayName: name,
          username: username,
          role: userRole,
          isActive: active,
          createdAt: creationDate,
        );
      }
    }
    throw const AppException(
      message: 'El servidor devolvió datos de usuario no válidos.',
    );
  }

  Future<AppResult<T>> _userResult<T>(
    Future<T> Function() operation,
  ) => repositoryResult(() async {
    try {
      return await operation();
    } on AppException catch (error, stackTrace) {
      final message = switch ((error.code, error.message)) {
        (_, 'Username already exists') =>
          'Ese nombre de usuario ya está registrado.',
        (_, 'Admin cannot deactivate the current authenticated user') =>
          'No puedes desactivar tu propia cuenta.',
        (_, 'Admin cannot delete the current authenticated user') =>
          'No puedes eliminar tu propia cuenta.',
        ('integrity_error', _) => 'Ya existe una cuenta con estos datos.',
        ('validation_error', _) =>
          'El servidor rechazó los datos. Revisa los campos e inténtalo de nuevo.',
        ('internal_error', _) => 'El servidor no pudo completar la operación.',
        _ => null,
      };
      if (message == null) rethrow;
      throw AppException(
        message: message,
        code: error.code,
        cause: error,
        stackTrace: stackTrace,
      );
    }
  });
}
