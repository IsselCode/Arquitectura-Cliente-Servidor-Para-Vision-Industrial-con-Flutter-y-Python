import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:issel_code_widgets/issel_core.dart';
import 'package:provider/provider.dart';

import '../../../../core/app/consts.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/toast_service.dart';
import '../../../../inject_container.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../auth/presentation/views/login_view.dart';
import '../../../devices/domain/entities/device_entity.dart';
import '../../../devices/presentation/controllers/device_controller.dart';
import '../../../licensing/domain/entities/license_entity.dart';
import '../../../workspace/presentation/controllers/config_controller.dart';
import '../../../workspace/presentation/views/database_selection_view.dart';
import '../../../evaluation/presentation/views/eval_view.dart';
import '../../../../commons/widgets/vision_content.dart';
import '../../../licensing/presentation/controllers/license_controller.dart';
import '../../../licensing/presentation/views/license_view.dart';
import '../../../devices/presentation/views/scan_devices_view.dart';

class SplashView extends StatefulWidget {
  const SplashView({super.key});

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView> {
  bool _checking = true;
  bool _restoring = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _check();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: VisionContent(
          maxWidth: 360,
          centerWhenWide: true,
          child: VisionSurface(
            child: Column(
              spacing: 16,
              mainAxisSize: MainAxisSize.min,
              children: [
                IsselAssetContainer(
                  asset: AppAssets.logo,
                  width: 64,
                  height: 64,
                  color: theme.colorScheme.surfaceContainer,
                ),
                Text('Visión industrial', style: theme.textTheme.titleLarge),
                if (_checking) ...[
                  IsselCircularProgressIndicator(),
                  Text(
                    _restoring
                        ? 'Restaurando la sesión…'
                        : 'Verificando la licencia…',
                  ),
                ] else ...[
                  Text(_error!, textAlign: TextAlign.center),
                  IsselButton(text: 'Reintentar', onTap: _check),
                  if (_restoring)
                    TextButton(
                      onPressed: _openServerSelection,
                      child: const Text('Cambiar servidor'),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _check() async {
    final license = context.read<LicenseController>();
    final navigation = locator<NavigationService>();
    setState(() {
      _checking = true;
      _restoring = false;
      _error = null;
    });
    try {
      final result = await license.verifyLicense();
      if (!mounted) return;
      if (result case AppError<LicenseEntity>(:final failure)) {
        if (failure.code != 'license_not_activated') {
          setState(() {
            _checking = false;
            _error = failure.message;
          });
          return;
        }
        navigation.pushReplacement(
          const LicenseView(),
          VisionDestination.license,
        );
        return;
      }
      setState(() => _restoring = true);
      await _restore();
    } on AppException catch (exception) {
      if (!mounted) return;
      locator<ToastService>().error(exception.message);
      setState(() {
        _checking = false;
        _error = exception.message;
      });
    }
  }

  Future<void> _restore() async {
    final auth = context.read<AuthController>();
    final devices = context.read<DeviceController>();
    final configs = context.read<ConfigController>();
    final navigation = locator<NavigationService>();
    final session = _requireSuccess(await auth.restoreSession());
    if (!mounted) return;
    if (session == null) {
      _openServerSelection();
      return;
    }

    final server = session.server;
    final device = DeviceEntity(
      server.host,
      server.host,
      server.port,
      {},
      false,
    );
    devices.selectDevice(device);
    configs.clearSelection();
    if (!session.authenticated) {
      navigation.pushReplacement(
        LoginView(server: device, canChangeServer: true),
        VisionDestination.login,
      );
      return;
    }

    try {
      _requireSuccess(await configs.restoreWorkspace(session.workspaceKey));
      if (!mounted) return;
    } on AppException catch (error) {
      if (!mounted) return;
      switch (error.code) {
        case 'authorization_error':
        case 'not_found':
        case 'inference_conflict':
          break;
        case 'authentication_error':
          _requireSuccess(await auth.clearSession());
          if (!mounted) return;
          navigation.pushReplacement(
            LoginView(server: device, canChangeServer: true),
            VisionDestination.login,
          );
          return;
        default:
          rethrow;
      }
    }
    final config = configs.selectedConfig;
    navigation.pushReplacement(
      config == null
          ? const DatabaseSelectionView()
          : EvalView.forWorkspace(config),
      config == null
          ? VisionDestination.initialConfiguration
          : VisionDestination.evaluation,
    );
  }

  T _requireSuccess<T>(AppResult<T> result) => switch (result) {
    AppSuccess<T>(:final value) => value,
    AppError<T>(:final failure) => throw AppException(
      message: failure.message,
      code: failure.code,
    ),
  };

  void _openServerSelection() => locator<NavigationService>().pushReplacement(
    const ScanDevicesView(),
    VisionDestination.devices,
  );
}
