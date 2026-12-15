import 'package:issel_code_widgets/issel_app.dart';
import 'package:issel_code_widgets/issel_core.dart';

import '../../domain/entities/config_entity.dart';
import '../../domain/repositories/workspace_repository.dart';

class ConfigController extends IsselController {
  ConfigController({required this._repository});

  final WorkspaceRepository _repository;
  List<ConfigEntity> configs = [];
  ConfigEntity? selectedConfig;
  int _selectionGeneration = 0;

  Future<AppResult<ConfigEntity?>> recoverActiveWorkspace() async {
    final generation = _selectionGeneration;
    final result = await _repository.loadActiveConfig();
    if (result case AppSuccess(value: final active?)
        when !isDisposed &&
            selectedConfig == null &&
            generation == _selectionGeneration) {
      selectedConfig = active;
      notifyIfActive();
    }
    return result;
  }

  Future<AppResult<ConfigEntity?>> restoreWorkspace(String? key) async {
    final generation = _selectionGeneration;
    final result = await _repository.restoreConfig(key);
    if (result case AppSuccess(
      :final value,
    ) when !isDisposed && generation == _selectionGeneration) {
      _selectionGeneration++;
      selectedConfig = value;
      notifyIfActive();
    }
    return result;
  }

  Future<AppResult<List<ConfigEntity>>> loadDatabases() async {
    final result = await _repository.listConfigs();
    if (result case AppSuccess<List<ConfigEntity>>(
      value: final values,
    ) when !isDisposed) {
      configs = values;
      if (selectedConfig case final current?) {
        selectedConfig = values
            .where((item) => item.filename == current.filename)
            .firstOrNull;
      }
      notifyIfActive();
    }
    return result;
  }

  Future<AppResult<ConfigEntity>> createDatabase(String name) async {
    final result = await _repository.createConfig(name);
    if (result case AppSuccess<ConfigEntity>(
      value: final created,
    ) when !isDisposed) {
      configs = [...configs, created];
      notifyIfActive();
    }
    return result;
  }

  Future<AppResult<ConfigEntity>> renameDatabase(
    ConfigEntity config,
    String name,
  ) async {
    final key = config.filename;
    final result = await _repository.renameConfig(key, name);
    if (result case AppSuccess<ConfigEntity>(
      value: final updated,
    ) when !isDisposed) {
      configs = [
        for (final item in configs) item.filename == key ? updated : item,
      ];
      if (selectedConfig?.filename == key) selectedConfig = updated;
      notifyIfActive();
    }
    return result;
  }

  Future<AppResult<void>> deleteDatabase(ConfigEntity config) async {
    final result = await _repository.deleteConfig(config.filename);
    if (result is AppSuccess<void> && !isDisposed) {
      configs = configs
          .where((item) => item.filename != config.filename)
          .toList();
      if (selectedConfig?.filename == config.filename) selectedConfig = null;
      notifyIfActive();
    }
    return result;
  }

  void clearSelection() {
    _selectionGeneration++;
    configs = [];
    selectedConfig = null;
    notifyIfActive();
  }

  Future<AppResult<ConfigEntity>> selectCurrentDatabase(
    ConfigEntity selected,
  ) async {
    final result = await _repository.selectConfig(selected.filename);
    if (result case AppError<void>(:final failure)) {
      return AppResult.error(failure);
    }
    if (!isDisposed) {
      _selectionGeneration++;
      selectedConfig = selected;
      notifyIfActive();
    }
    return AppResult.success(selected);
  }
}
