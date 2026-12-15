import 'package:issel_code_widgets/issel_app.dart';
import 'package:issel_code_widgets/issel_core.dart';

import '../../domain/repositories/machine_io_repository.dart';

class MachineIoController extends IsselController {
  MachineIoController(this._repository, this._workspace);

  final MachineIoRepository _repository;
  final String _workspace;
  MachineSettings? settings;
  PlcStatus? status;
  AppFailure? loadFailure;
  bool busy = false;
  bool? lastLightCommand;

  Future<AppResult<MachineSettings>> load() => _run(() async {
    final result = await _repository.load(_workspace);
    if (isDisposed) return result;
    switch (result) {
      case AppSuccess(:final value):
        settings = value;
        status = value.plc;
        loadFailure = null;
      case AppError(:final failure):
        loadFailure = failure;
    }
    return result;
  });

  Future<AppResult<PlcStatus>> refreshStatus() => _run(() async {
    final result = await _repository.plcStatus(_workspace);
    if (!isDisposed) {
      status = switch (result) {
        AppSuccess(:final value) => value,
        AppError() => null,
      };
    }
    return result;
  });

  Future<AppResult<MachineSettings>> save({
    String? ip,
    bool? externalScanner,
    int? ok,
    int? ng,
  }) => _run(() async {
    final result = await _repository.update(
      _workspace,
      ip: ip,
      externalScanner: externalScanner,
      ok: ok,
      ng: ng,
    );
    if (result case AppSuccess(:final value) when !isDisposed) {
      settings = value;
      status = value.plc;
      if (ip != null) lastLightCommand = null;
    }
    return result;
  });

  Future<AppResult<PieceCounters>> resetCounters() => _run(() async {
    final result = await _repository.resetCounters(_workspace);
    if ((settings, result) case (
      final current?,
      AppSuccess(:final value),
    ) when !isDisposed) {
      settings = (
        ip: current.ip,
        externalScanner: current.externalScanner,
        counters: value,
        plc: current.plc,
      );
    }
    return result;
  });

  Future<AppResult<bool>> setLight(bool enabled) => _run(() async {
    final result = await _repository.setLight(_workspace, enabled);
    if (!isDisposed) {
      if (result case AppSuccess(:final value)) {
        lastLightCommand = value;
      } else {
        final refreshed = await _repository.plcStatus(_workspace);
        if (!isDisposed) {
          status = refreshed.fold(
            onSuccess: (value) => value,
            onError: (_) => null,
          );
        }
      }
    }
    return result;
  });

  Future<AppResult<T>> _run<T>(Future<AppResult<T>> Function() action) async {
    if (isDisposed || busy) {
      return const AppResult.error(
        AppFailure(message: 'Hay una operación en curso.'),
      );
    }
    busy = true;
    notifyIfActive();
    try {
      return await action();
    } finally {
      if (!isDisposed) {
        busy = false;
        notifyIfActive();
      }
    }
  }
}
