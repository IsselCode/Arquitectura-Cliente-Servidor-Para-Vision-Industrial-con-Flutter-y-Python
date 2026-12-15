import 'package:issel_code_widgets/issel_app.dart';
import 'package:issel_code_widgets/issel_core.dart';

import '../../domain/repositories/business_settings_repository.dart';

class BusinessSettingsController extends IsselController {
  BusinessSettingsController(this._repository);

  final BusinessSettingsRepository _repository;
  BusinessSettings? settings;
  AppFailure? failure;
  bool _loading = false;
  final _pending = <BusinessSetting>{};
  Future<void> _updates = Future<void>.value();

  bool get busy => _loading || _pending.isNotEmpty;
  bool isSaving(BusinessSetting setting) => _pending.contains(setting);

  static const _operationInProgress = AppResult<BusinessSettings>.error(
    AppFailure(message: 'Hay una operación en curso.'),
  );

  Future<AppResult<BusinessSettings>> load() async {
    if (isDisposed || busy) return _operationInProgress;
    _loading = true;
    notifyIfActive();
    try {
      final result = await _repository.load();
      _apply(result);
      return result;
    } finally {
      _loading = false;
      notifyIfActive();
    }
  }

  Future<AppResult<BusinessSettings>> update(
    BusinessSetting setting,
    bool enabled,
  ) async {
    if (isDisposed || _loading || settings == null || !_pending.add(setting)) {
      return _operationInProgress;
    }
    // Each PATCH returns all settings. Apply snapshots in the order sent.
    final operation = _updates.then((_) async {
      if (isDisposed) return _operationInProgress;
      if (failure case final failure? when settings == null) {
        return AppResult<BusinessSettings>.error(failure);
      }
      final result = await _repository.update(setting, enabled);
      if (!isDisposed) {
        final current = switch (result) {
          AppError(:final failure)
              when failure.code != 'authorization_error' &&
                  failure.code != 'authentication_error' =>
            await _repository.load(),
          _ => result,
        };
        _apply(current);
      }
      return result;
    });
    _updates = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    notifyIfActive();
    try {
      return await operation;
    } finally {
      _pending.remove(setting);
      notifyIfActive();
    }
  }

  void _apply(AppResult<BusinessSettings> result) {
    if (isDisposed) return;
    switch (result) {
      case AppSuccess(:final value):
        settings = value;
        failure = null;
      case AppError(:final failure):
        settings = null;
        this.failure = failure;
    }
  }
}
