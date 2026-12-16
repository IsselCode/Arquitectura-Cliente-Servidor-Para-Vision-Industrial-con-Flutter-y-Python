import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:issel_code_widgets/issel_core.dart';
import 'package:provider/provider.dart';

import '../../../../commons/dialogs/confirm_dialog.dart';
import '../../../../core/services/app_preferences.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/server_api.dart';
import '../../../../core/services/toast_service.dart';
import '../../../../inject_container.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../inspection_setup/presentation/views/inspection_tools_view.dart';
import '../../../inspection_setup/presentation/views/machine_io_view.dart';
import '../../../startup/presentation/views/splash_view.dart';
import '../../../system_settings/presentation/views/system_settings_view.dart';
import '../../../traceability/presentation/views/traceability_view.dart';
import '../../../users/presentation/views/users_view.dart';
import '../controllers/config_controller.dart';
import '../views/database_selection_view.dart';

class WorkspaceMenu extends StatelessWidget {
  const WorkspaceMenu({
    super.key,
    required this.navigation,
    required this.destination,
    required this.width,
    required this.onClose,
  });

  final NavigationService navigation;
  final VisionDestination destination;
  final double width;
  final VoidCallback onClose;

  static const _destinations = [
    (VisionDestination.evaluation, Icons.visibility_outlined, true),
    (VisionDestination.machine, Icons.lan_outlined, true),
    (VisionDestination.inspectionTools, Icons.build_outlined, true),
    (VisionDestination.traceability, Icons.fact_check_outlined, true),
    (VisionDestination.users, Icons.people_outline, false),
    (VisionDestination.systemSettings, Icons.settings_outlined, false),
  ];

  static bool _canOpen(
    VisionDestination route, {
    required bool isAdministrator,
  }) =>
      isAdministrator ||
      route == VisionDestination.evaluation ||
      route == VisionDestination.systemSettings;

  @override
  Widget build(BuildContext context) {
    final administrator = context.watch<ServerApi?>()?.isAdministrator;
    if (administrator == null) {
      return _buildMenu(context, isAdministrator: false);
    }
    return ValueListenableBuilder(
      valueListenable: administrator,
      builder: (context, isAdministrator, _) =>
          _buildMenu(context, isAdministrator: isAdministrator),
    );
  }

  Widget _buildMenu(BuildContext context, {required bool isAdministrator}) {
    final config = context.watch<ConfigController>().selectedConfig;
    final colors = Theme.of(context).colorScheme;
    return IsselNavigationPane(
      width: width,
      header: config == null
          ? null
          : Tooltip(
              message: config.dpName,
              child: Text(
                config.dpName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
      items: [
        for (final (route, icon, needsWorkspace) in _destinations)
          if (_canOpen(route, isAdministrator: isAdministrator))
            IsselNavigationItem(
              id: route.name,
              label: route == VisionDestination.inspectionTools
                  ? 'Herramientas'
                  : route.label,
              icon: icon,
              enabled: !needsWorkspace || config != null,
            ),
      ],
      selectedId: destination.name,
      onSelected: (id) {
        final route = VisionDestination.values.byName(id);
        if (!_canOpen(
          route,
          isAdministrator:
              context.read<ServerApi?>()?.isAdministrator.value == true,
        )) {
          return;
        }
        onClose();
        if (route == destination) return;
        final page = switch (route) {
          VisionDestination.machine when config != null => MachineIoView(
            config: config,
            repository: locator(),
          ),
          VisionDestination.inspectionTools when config != null =>
            InspectionToolsView.init(config),
          VisionDestination.traceability when config != null =>
            TraceabilityView(
              workspaceKey: config.filename,
              repository: locator(),
            ),
          VisionDestination.users => UsersView(repository: locator()),
          VisionDestination.systemSettings => SystemSettingsView(
            repository: locator(),
            preferences: locator(),
          ),
          _ => null,
        };
        if (destination != VisionDestination.evaluation) {
          navigation.backToEvaluation();
        }
        if (page != null) navigation.navigateTo(page, route);
      },
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          IsselButton(
            text: VisionDestination.workspaceConfigurations.label,
            height: 40,
            onTap: () {
              onClose();
              navigation.backToEvaluation();
              navigation.navigateTo(
                const DatabaseSelectionView(returnToEvaluation: true),
                VisionDestination.workspaceConfigurations,
              );
            },
          ),
          IsselButton(
            text: 'Cerrar sesión',
            height: 40,
            color: colors.error,
            textColor: colors.onError,
            onTap: () async {
              final navigatorContext = navigation.navigatorKey.currentContext;
              if (navigatorContext == null) return;
              final auth = context.read<AuthController>();
              final configs = context.read<ConfigController>();
              final preferences = locator.isRegistered<AppPreferences>()
                  ? locator<AppPreferences>()
                  : null;
              if (preferences?.confirmExit ?? true) {
                // The desktop sidebar is outside the Navigator and is hidden
                // while the dialog is open.
                final confirmed = await showDialog<bool>(
                  context: navigatorContext,
                  builder: (_) => const ConfirmDialog(
                    title: 'Cerrar sesión',
                    message: '¿Quieres cerrar la sesión actual?',
                    icon: Icons.logout,
                    confirmText: 'Cerrar sesión',
                  ),
                );
                if (confirmed != true || !navigatorContext.mounted) return;
              }
              final result = await auth.clearSession();
              if (!navigatorContext.mounted) return;
              if (result case AppError<void>(:final failure)) {
                locator<ToastService>().error(failure.message);
                return;
              }
              configs.clearSelection();
              onClose();
              navigation.pushAndRemoveUntil(
                const SplashView(),
                VisionDestination.startup,
              );
            },
          ),
        ],
      ),
    );
  }
}
