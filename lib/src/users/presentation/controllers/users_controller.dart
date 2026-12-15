import 'dart:async';

import 'package:issel_code_widgets/issel_app.dart';
import 'package:issel_code_widgets/issel_core.dart';

import '../../domain/entities/server_user.dart';
import '../../domain/repositories/users_repository.dart';

class UsersController extends IsselController {
  UsersController(this._repository);

  final UsersRepository _repository;
  AppResult<List<ServerUser>>? _listing;
  String _query = '';
  String? _selectedUid;
  bool _isSaving = false;
  int _requestNumber = 0;

  String get query => _query;
  String? get selectedUid => _selectedUid;
  bool get isLoading => _listing == null;
  bool get isSaving => _isSaving;
  bool get canCreate => !_isSaving && _listing is AppSuccess<List<ServerUser>>;

  AppFailure? get listFailure => switch (_listing) {
    AppError<List<ServerUser>>(:final failure) => failure,
    _ => null,
  };

  bool get isAccessDenied => _isAccessError(listFailure);

  List<ServerUser> get users => switch (_listing) {
    AppSuccess<List<ServerUser>>(:final value) => value,
    _ => const [],
  };

  ServerUser? get selectedUser {
    if (_selectedUid == null) return null;
    for (final user in users) {
      if (user.uid == _selectedUid) return user;
    }
    return null;
  }

  bool isOwnAccount(ServerUser user) => user.uid == _repository.currentUserUid;

  void selectUser(ServerUser user) {
    if (_isSaving) return;
    _selectedUid = _selectedUid == user.uid ? null : user.uid;
    notifyIfActive();
  }

  Future<AppResult<List<ServerUser>>> load({String? name}) async {
    final requestNumber = ++_requestNumber;
    final query = name ?? _query;
    _query = query;
    _listing = null;
    notifyIfActive();

    final result = await _repository.listUsers(
      name: query.isEmpty ? null : query,
    );
    if (!isDisposed && requestNumber == _requestNumber) {
      _listing = result;
      if (result.isSuccess && selectedUser == null) _selectedUid = null;
      notifyIfActive();
    }
    return result;
  }

  Future<AppResult<ServerUser>> createUser(NewUser user) =>
      _save(() => _repository.createUser(user));

  Future<AppResult<ServerUser>> updateUser(String uid, UserChanges changes) =>
      _save(() => _repository.updateUser(uid, changes));

  Future<AppResult<void>> deleteUser(String uid) =>
      _save(() => _repository.deleteUser(uid));

  Future<AppResult<T>> _save<T>(
    Future<AppResult<T>> Function() operation,
  ) async {
    if (isDisposed || _isSaving) {
      return const AppResult.error(
        AppFailure(message: 'La operación no está disponible en este momento.'),
      );
    }
    _isSaving = true;
    notifyIfActive();
    try {
      final result = await operation();
      if (!isDisposed) {
        switch (result) {
          case AppSuccess<T>():
            unawaited(load());
          case AppError<T>(:final failure):
            if (_isAccessError(failure)) {
              _requestNumber++;
              _listing = AppResult.error(failure);
            }
        }
      }
      return result;
    } finally {
      if (!isDisposed) {
        _isSaving = false;
        notifyIfActive();
      }
    }
  }

  static bool _isAccessError(AppFailure? failure) =>
      failure?.code == 'authentication_error' ||
      failure?.code == 'authorization_error';
}
