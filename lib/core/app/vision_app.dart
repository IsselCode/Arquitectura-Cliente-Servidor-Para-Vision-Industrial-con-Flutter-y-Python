import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:issel_code_widgets/issel_core.dart';
import 'package:provider/provider.dart';
import 'package:toastification/toastification.dart';
import 'package:window_manager/window_manager.dart';

import 'vision_desktop_shell.dart';
import 'vision_platform.dart';
import '../services/app_preferences.dart';
import '../../commons/dialogs/confirm_dialog.dart';
import '../../commons/widgets/server_unavailable_view.dart';
import '../services/navigation_service.dart';
import '../services/server_api.dart';
import '../services/toast_service.dart';
import '../../inject_container.dart';
import '../../src/auth/presentation/controllers/auth_controller.dart';
import '../../src/auth/presentation/views/login_view.dart';
import '../../src/workspace/presentation/controllers/config_controller.dart';
import '../../src/workspace/presentation/views/database_selection_view.dart';
import '../../src/evaluation/presentation/views/eval_view.dart';
import '../../src/devices/domain/entities/device_entity.dart';
import '../../src/devices/presentation/controllers/device_controller.dart';
import '../../src/devices/presentation/views/scan_devices_view.dart';
import '../../src/licensing/presentation/controllers/license_controller.dart';
import '../../src/issel/presentation/controllers/app_issel_controller.dart';
import '../../src/startup/presentation/views/splash_view.dart';

class MyApp extends StatefulWidget {
  const MyApp({super.key, this.useWindowsCaption = false});

  final bool useWindowsCaption;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WindowListener {
  final _navigation = locator<NavigationService>();
  final _routeObserver = VisionRouteObserver();
  late final _preferences = locator<AppPreferences>();
  late final _api = locator<ServerApi>();
  late final _issel = AppIsselController(
    navigation: _navigation.issel,
    preferences: _preferences,
  );
  bool _checkingClose = false;
  Route<void>? _recoveryRoute;

  @override
  void initState() {
    super.initState();
    _api.unavailable.addListener(_updateRecoveryView);
    if (isVisionWindows) windowManager.addListener(this);
  }

  @override
  void dispose() {
    _api.unavailable.removeListener(_updateRecoveryView);
    if (isVisionWindows) windowManager.removeListener(this);
    _issel.dispose();
    _routeObserver.dispose();
    super.dispose();
  }

  @override
  Future<void> onWindowClose() async {
    if (_checkingClose) return;
    _checkingClose = true;
    try {
      if (_preferences.confirmExit) {
        final context = _navigation.navigatorKey.currentContext;
        if (context == null) return;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (_) => const ConfirmDialog(
            title: 'Salir de la aplicación',
            message: '¿Quieres cerrar la aplicación?',
            icon: Icons.exit_to_app,
            confirmText: 'Salir',
          ),
        );
        if (confirmed != true || !mounted) return;
      }
      await windowManager.destroy();
    } finally {
      _checkingClose = false;
    }
  }

  void _updateRecoveryView() {
    final navigator = _navigation.navigatorKey.currentState;
    if (navigator == null) return;
    final current = _recoveryRoute;
    final reason = _api.recoveryReason;
    if (reason == null) {
      _recoveryRoute = null;
      if (current != null && current.isActive) navigator.removeRoute(current);
      return;
    }
    if (current?.isActive == true) return;
    final route = RawDialogRoute<void>(
      barrierDismissible: false,
      transitionDuration: Duration.zero,
      pageBuilder: (context, _, _) => PopScope(
        canPop: false,
        child: SafeArea(
          child: ServerUnavailableView(
            reason: reason,
            onRetry: _recoverServer,
            onChangeServer: _changeServer,
          ),
        ),
      ),
    );
    _recoveryRoute = route;
    navigator.push(route).ignore();
  }

  Future<void> _recoverServer() async {
    final configs = locator<ConfigController>();
    final previousKey = configs.selectedConfig?.filename;
    final session = await _api.recoverSession();
    if (!mounted) return;
    if (session == null) {
      _openServerSelection();
    } else if (!session.authenticated) {
      if (_routeObserver.routeState.value.destination !=
          VisionDestination.login) {
        _openLogin(session.server);
      }
    } else {
      _selectServer(session.server);
      final key = previousKey ?? session.workspaceKey;
      final result = await configs.restoreWorkspace(key);
      if (!mounted) return;
      if (result case AppError(:final failure)) {
        switch (failure.code) {
          case 'authentication_error':
            await _api.clearSession();
            if (!mounted) return;
            _openLogin(session.server);
            _api.finishRecovery();
            return;
          case 'authorization_error':
          case 'not_found':
          case 'inference_conflict':
            configs.clearSelection();
          default:
            throw AppException(message: failure.message, code: failure.code);
        }
      }
      final destination = _routeObserver.routeState.value.destination;
      if (destination == VisionDestination.startup ||
          destination == VisionDestination.login ||
          (previousKey != null &&
              configs.selectedConfig?.filename != previousKey)) {
        final config = configs.selectedConfig;
        _navigation.pushAndRemoveUntil(
          config == null
              ? const DatabaseSelectionView()
              : EvalView.forWorkspace(config),
          config == null
              ? VisionDestination.initialConfiguration
              : VisionDestination.evaluation,
        );
      }
    }
    _api.finishRecovery();
  }

  DeviceEntity _selectServer(Uri server) {
    final devices = locator<DeviceController>();
    final device = devices.device;
    if (device != null &&
        device.host == server.host &&
        device.port == server.port) {
      return device;
    }
    final selected = DeviceEntity(
      server.host,
      server.host,
      server.port,
      {},
      false,
    );
    devices.selectDevice(selected);
    return selected;
  }

  void _openLogin(Uri server) {
    final selected = _selectServer(server);
    locator<ConfigController>().clearSelection();
    _navigation.pushAndRemoveUntil(
      LoginView(server: selected, canChangeServer: true),
      VisionDestination.login,
    );
  }

  void _openServerSelection() {
    locator<ConfigController>().clearSelection();
    _navigation.pushAndRemoveUntil(
      const ScanDevicesView(),
      VisionDestination.devices,
    );
  }

  Future<void> _changeServer() async {
    await _api.clearSession();
    if (!mounted) return;
    _openServerSelection();
    _api.finishRecovery();
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      Provider<ServerApi>.value(value: _api),
      ChangeNotifierProvider.value(value: _issel),
      ChangeNotifierProvider.value(value: locator<DeviceController>()),
      ChangeNotifierProvider.value(value: locator<LicenseController>()),
      ChangeNotifierProvider.value(value: locator<AuthController>()),
      ChangeNotifierProvider.value(value: locator<ConfigController>()),
    ],
    child: ToastificationWrapper(
      config: ToastService.config,
      child: ListenableBuilder(
        listenable: _issel,
        builder: (context, _) => MaterialApp(
          title: _issel.config.title,
          debugShowCheckedModeBanner: false,
          navigatorKey: _issel.navigation.navigatorKey,
          navigatorObservers: [_routeObserver],
          theme: _issel.theme.lightTheme,
          darkTheme: _issel.theme.darkTheme,
          themeMode: _issel.theme.themeMode,
          home: const SplashView(),
          builder: (context, child) {
            final appContent = usesVisionDesktopShell
                ? VisionDesktopShell(
                    issel: _issel,
                    navigation: _navigation,
                    useWindowsCaption: widget.useWindowsCaption,
                    routeState: _routeObserver.routeState,
                    child: child!,
                  )
                : child!;

            if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
              return appContent;
            }

            final theme = Theme.of(context);
            final navigationIconBrightness = theme.brightness == Brightness.dark
                ? Brightness.light
                : Brightness.dark;

            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle(
                systemNavigationBarColor: theme.scaffoldBackgroundColor,
                systemNavigationBarDividerColor: theme.scaffoldBackgroundColor,
                systemNavigationBarIconBrightness: navigationIconBrightness,
                systemNavigationBarContrastEnforced: false,
              ),
              child: ColoredBox(
                color: theme.scaffoldBackgroundColor,
                child: appContent,
              ),
            );
          },
        ),
      ),
    ),
  );
}
