import 'package:issel_code_widgets/issel_core.dart';

enum BusinessSetting {
  userCreated('user_created', 'Creación de usuarios'),
  userDeleted('user_deleted', 'Eliminación de usuarios'),
  userModified('user_modified', 'Modificación de usuarios'),
  login('login', 'Inicio de sesión'),
  logout('logout', 'Cierre de sesión'),
  cameraAlwaysOn('camera_always_on', 'Mantener webcam encendida'),
  traceDrawOverlays(
    'trace_draw_overlays',
    'Dibujar marcas en imágenes de trazabilidad',
  );

  const BusinessSetting(this.apiKey, this.label);

  final String apiKey;
  final String label;
}

typedef BusinessSettings = Map<BusinessSetting, bool>;

abstract interface class BusinessSettingsRepository {
  Future<AppResult<BusinessSettings>> load();
  Future<AppResult<BusinessSettings>> update(
    BusinessSetting setting,
    bool enabled,
  );
}
