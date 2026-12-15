import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import '../../src/workspace/presentation/widgets/workspace_menu.dart';
import '../../src/issel/presentation/controllers/app_issel_controller.dart';

import '../../src/workspace/presentation/controllers/config_controller.dart';

import '../services/navigation_service.dart';
import 'vision_window_controls.dart';

typedef VisionRouteState = ({
  VisionDestination destination,
  bool canPop,
  bool modal,
  PageRoute<dynamic>? page,
});

typedef VisionCaptionActionBuilder =
    Widget? Function(BuildContext context, bool enabled);

class VisionRouteObserver extends NavigatorObserver {
  VisionRouteState _current = (
    destination: VisionDestination.startup,
    canPop: false,
    modal: false,
    page: null,
  );
  late final routeState = ValueNotifier(_current);
  bool _disposed = false;

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    final destination = topRoute.settings.arguments;
    _current = topRoute is PageRoute
        ? (
            destination: destination is VisionDestination
                ? destination
                : VisionDestination.startup,
            canPop: !topRoute.isFirst,
            modal: false,
            page: topRoute,
          )
        : (
            destination: _current.destination,
            canPop: _current.canPop,
            modal: true,
            page: _current.page,
          );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) routeState.value = _current;
    });
  }

  void dispose() {
    _disposed = true;
    routeState.dispose();
  }
}

class VisionDesktopShell extends StatefulWidget {
  const VisionDesktopShell({
    super.key,
    required this.issel,
    required this.navigation,
    required this.routeState,
    required this.child,
    this.useWindowsCaption = false,
  });

  final AppIsselController issel;
  final NavigationService navigation;
  final ValueListenable<VisionRouteState> routeState;
  final Widget child;
  final bool useWindowsCaption;

  static VoidCallback? registerCaptionAction(
    BuildContext context,
    VisionCaptionActionBuilder builder,
  ) {
    final shell = context.findAncestorStateOfType<_VisionDesktopShellState>();
    if (shell == null) return null;
    final route = ModalRoute.of(context);
    return route is PageRoute<dynamic>
        ? shell._registerCaptionAction(route, builder)
        : null;
  }

  @override
  State<VisionDesktopShell> createState() => _VisionDesktopShellState();
}

class _VisionDesktopShellState extends State<VisionDesktopShell> {
  final _captionActions = <PageRoute<dynamic>, VisionCaptionActionBuilder>{};
  bool _menuOpen = false;

  @override
  Widget build(BuildContext context) => Overlay.wrap(
    child: ValueListenableBuilder(
      valueListenable: widget.routeState,
      child: widget.child,
      builder: (context, route, child) {
        final desktop = widget.issel.config.desktop;
        final destination = route.destination;
        final workspaceTitle = destination.isWorkspace
            ? context.watch<ConfigController>().selectedConfig?.dpName
            : null;
        final selectingConfiguration =
            destination == VisionDestination.initialConfiguration ||
            destination == VisionDestination.workspaceConfigurations;
        final useWindowsCaption = widget.useWindowsCaption;
        final dark = Theme.of(context).brightness == Brightness.dark;
        final captionAction = _captionActions[route.page]?.call(
          context,
          !route.modal,
        );
        return IsselDesktopScaffold(
          config: desktop,
          edgeToEdge:
              !useWindowsCaption &&
              (selectingConfiguration ||
                  destination == VisionDestination.login),
          sidebarOpen: destination.isWorkspace && _menuOpen && !route.modal,
          onSidebarClose: _closeMenu,
          sidebar: destination.isWorkspace
              ? WorkspaceMenu(
                  navigation: widget.navigation,
                  destination: destination,
                  width: desktop.sidebarWidth,
                  onClose: _closeMenu,
                )
              : null,
          caption: selectingConfiguration && !useWindowsCaption
              ? const IgnorePointer(child: SizedBox.shrink())
              : IsselDesktopCaption(
                  height: desktop.captionHeight,
                  dragAreaBuilder: useWindowsCaption
                      ? (_, child) => DragToMoveArea(child: child)
                      : null,
                  windowControls: useWindowsCaption
                      ? const VisionWindowControls()
                      : null,
                  leading: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (destination.isWorkspace && !_menuOpen)
                        IsselCaptionButton(
                          size: desktop.captionHeight,
                          tooltip: 'Abrir menú',
                          icon: const Icon(Icons.menu),
                          onPressed: route.modal
                              ? null
                              : () => setState(() => _menuOpen = true),
                        ),
                      if (route.canPop &&
                          !destination.isWorkspace &&
                          !selectingConfiguration)
                        IsselCaptionButton(
                          size: desktop.captionHeight,
                          tooltip: 'Volver',
                          icon: const Icon(Icons.arrow_back),
                          onPressed: route.modal
                              ? null
                              : () => widget.navigation.issel.goBack<void>(),
                        ),
                    ],
                  ),
                  title:
                      destination == VisionDestination.license ||
                          selectingConfiguration
                      ? const SizedBox.shrink()
                      : IsselBreadcrumbs(
                          items: [
                            IsselBreadcrumbItem(
                              label:
                                  workspaceTitle ?? widget.issel.config.title,
                              onTap:
                                  route.modal ||
                                      workspaceTitle == null ||
                                      destination ==
                                          VisionDestination.evaluation
                                  ? null
                                  : widget.navigation.backToEvaluation,
                            ),
                            if (destination.isWorkspace)
                              IsselBreadcrumbItem(label: destination.label),
                          ],
                        ),
                  trailing: IsselCaptionButton(
                    size: desktop.captionHeight,
                    tooltip: 'Cambiar tema',
                    icon: Icon(
                      dark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                    ),
                    onPressed: route.modal
                        ? null
                        : () => widget.issel.setThemeMode(
                            dark ? ThemeMode.light : ThemeMode.dark,
                          ),
                  ),
                  actions: [?captionAction],
                ),
          child: child!,
        );
      },
    ),
  );

  VoidCallback _registerCaptionAction(
    PageRoute<dynamic> route,
    VisionCaptionActionBuilder builder,
  ) {
    var removed = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !removed) {
        setState(() => _captionActions[route] = builder);
      }
    });
    return () {
      removed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(_captionActions[route], builder)) {
          setState(() => _captionActions.remove(route));
        }
      });
    };
  }

  void _closeMenu() {
    if (_menuOpen) setState(() => _menuOpen = false);
  }
}
