import 'package:issel_code_widgets/issel_core.dart';

import '../../../../core/errors/repository_result.dart';
import '../../../../core/services/server_api.dart';
import '../../domain/repositories/business_settings_repository.dart';

class ServerBusinessSettingsRepository implements BusinessSettingsRepository {
  const ServerBusinessSettingsRepository(this._api);

  final ServerApi _api;
  static const _path = '/settings/general';

  @override
  Future<AppResult<BusinessSettings>> load() => repositoryResult(
    () async => _read(await _api.request('GET', _path, expectedStatus: 200)),
  );

  @override
  Future<AppResult<BusinessSettings>> update(
    BusinessSetting setting,
    bool enabled,
  ) => repositoryResult(
    () async => _read(
      await _api.request(
        'PATCH',
        _path,
        body: {setting.apiKey: enabled},
        expectedStatus: 200,
      ),
    ),
  );

  BusinessSettings _read(Object? response) {
    const invalidSettings = AppException(
      message: 'El servidor devolvió ajustes generales no válidos.',
    );
    if (response is Map) {
      final settings = <BusinessSetting, bool>{};
      for (final setting in BusinessSetting.values) {
        if (setting == BusinessSetting.traceDrawOverlays &&
            !response.containsKey(setting.apiKey)) {
          continue;
        }
        final value = response[setting.apiKey];
        if (value is! bool) throw invalidSettings;
        settings[setting] = value;
      }
      return Map.unmodifiable(settings);
    }
    throw invalidSettings;
  }
}
