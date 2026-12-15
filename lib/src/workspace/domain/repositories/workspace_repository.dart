import 'package:issel_code_widgets/issel_core.dart';

import '../entities/config_entity.dart';

abstract interface class WorkspaceRepository {
  Future<AppResult<List<ConfigEntity>>> listConfigs();
  Future<AppResult<ConfigEntity?>> loadActiveConfig();
  Future<AppResult<ConfigEntity?>> restoreConfig(String? key);
  Future<AppResult<ConfigEntity>> createConfig(String name);
  Future<AppResult<ConfigEntity>> renameConfig(String key, String name);
  Future<AppResult<void>> deleteConfig(String key);
  Future<AppResult<void>> selectConfig(String key);
}
