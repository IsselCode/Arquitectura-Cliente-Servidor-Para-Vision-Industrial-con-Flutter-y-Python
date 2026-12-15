import 'package:arquitectura_cliente_sistema_vision/core/services/app_preferences.dart';
import 'package:arquitectura_cliente_sistema_vision/core/services/host_port_device_service.dart';
import 'package:arquitectura_cliente_sistema_vision/core/services/navigation_service.dart';
import 'package:arquitectura_cliente_sistema_vision/core/services/server_api.dart';
import 'package:arquitectura_cliente_sistema_vision/core/services/toast_service.dart';
import 'package:arquitectura_cliente_sistema_vision/src/auth/presentation/controllers/auth_controller.dart';
import 'package:arquitectura_cliente_sistema_vision/src/workspace/presentation/controllers/config_controller.dart';
import 'package:arquitectura_cliente_sistema_vision/src/devices/presentation/controllers/device_controller.dart';
import 'package:arquitectura_cliente_sistema_vision/src/workspace/data/repositories/server_workspace_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'src/licensing/presentation/controllers/license_controller.dart';
import 'src/devices/data/repositories/nsd_device_repository.dart';
import 'src/licensing/data/repositories/firebase_license_repository.dart';
import 'src/auth/data/repositories/server_auth_repository.dart';
import 'src/auth/domain/repositories/auth_repository.dart';
import 'src/devices/domain/repositories/device_repository.dart';
import 'src/evaluation/data/repositories/server_evaluation_repository.dart';
import 'src/evaluation/domain/repositories/evaluation_repository.dart';
import 'src/inspection_setup/data/repositories/server_inspection_features_repository.dart';
import 'src/inspection_setup/data/repositories/server_master_image_repository.dart';
import 'src/inspection_setup/data/repositories/server_machine_io_repository.dart';
import 'src/inspection_setup/domain/repositories/inspection_features_repository.dart';
import 'src/inspection_setup/domain/repositories/machine_io_repository.dart';
import 'src/inspection_setup/domain/repositories/master_image_repository.dart';
import 'src/licensing/domain/repositories/license_repository.dart';
import 'src/workspace/domain/repositories/workspace_repository.dart';
import 'src/users/data/repositories/server_users_repository.dart';
import 'src/users/domain/repositories/users_repository.dart';
import 'src/system_settings/data/repositories/server_business_settings_repository.dart';
import 'src/system_settings/domain/repositories/business_settings_repository.dart';
import 'src/traceability/data/server_traceability_repository.dart';
import 'src/traceability/domain/traceability_repository.dart';

GetIt locator = GetIt.instance;

Future<void> injectContainer() async {
  const storage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false),
  );

  // Packages
  locator.registerLazySingleton(() => storage);
  locator.registerLazySingleton(() => FirebaseFirestore.instance);

  // Services
  locator.registerLazySingleton(
    () => ToastService(recovering: locator<ServerApi>().unavailable),
  );
  locator.registerSingleton(
    AppPreferences(await SharedPreferences.getInstance()),
  );
  locator.registerLazySingleton(() => NavigationService());
  locator.registerLazySingleton(() => HostPortDeviceService());
  locator.registerLazySingleton(
    () => ServerApi(locator(), storage: locator()),
    dispose: (api) => api.close(),
  );

  // Repositories
  locator.registerLazySingleton<DeviceRepository>(
    () => NsdDeviceRepository(locator()),
  );
  locator.registerLazySingleton<LicenseRepository>(
    () => FirebaseLicenseRepository(firestore: locator(), storage: locator()),
  );
  locator.registerLazySingleton<WorkspaceRepository>(
    () => ServerWorkspaceRepository(serverApi: locator()),
  );
  locator.registerLazySingleton<UsersRepository>(
    () => ServerUsersRepository(locator()),
  );
  locator.registerLazySingleton<AuthRepository>(
    () => ServerAuthRepository(locator()),
  );
  locator.registerLazySingleton<MasterImageRepository>(
    () => ServerMasterImageRepository(locator()),
  );
  locator.registerLazySingleton<InspectionFeaturesRepository>(
    () => ServerInspectionFeaturesRepository(locator()),
  );
  locator.registerLazySingleton<MachineIoRepository>(
    () => ServerMachineIoRepository(locator()),
  );
  locator.registerLazySingleton<EvaluationRepository>(
    () => ServerEvaluationRepository(locator()),
  );
  locator.registerLazySingleton<BusinessSettingsRepository>(
    () => ServerBusinessSettingsRepository(locator()),
  );
  locator.registerLazySingleton<TraceabilityRepository>(
    () => ServerTraceabilityRepository(locator()),
  );

  // Controllers
  locator.registerLazySingleton(
    () => DeviceController(
      repository: locator(),
      hostPortDeviceService: locator(),
    ),
  );
  locator.registerLazySingleton(() => LicenseController(repository: locator()));
  locator.registerLazySingleton(() => AuthController(repository: locator()));
  locator.registerLazySingleton(() => ConfigController(repository: locator()));
}
