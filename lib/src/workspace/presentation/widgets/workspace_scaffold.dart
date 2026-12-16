import 'package:flutter/material.dart';

import '../../../../core/app/vision_platform.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../inject_container.dart';
import 'workspace_menu.dart';

class WorkspaceScaffold extends StatelessWidget {
  const WorkspaceScaffold({
    super.key,
    required this.destination,
    required this.body,
    this.title,
    this.actions,
    this.showAppBar = true,
  });

  final VisionDestination destination;
  final Widget body;
  final String? title;
  final List<Widget>? actions;
  final bool showAppBar;

  @override
  Widget build(BuildContext context) {
    if (usesVisionDesktopShell) return Scaffold(body: body);
    const drawerWidth = 300.0;
    final verticalInsets = MediaQuery.viewPaddingOf(context);
    return Scaffold(
      appBar: showAppBar
          ? AppBar(title: Text(title ?? destination.label), actions: actions)
          : null,
      drawer: Drawer(
        width: drawerWidth,
        backgroundColor: Theme.of(context).colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadiusDirectional.horizontal(
            end: Radius.circular(16),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.only(
            top: verticalInsets.top,
            bottom: verticalInsets.bottom,
          ),
          child: Builder(
            builder: (context) => WorkspaceMenu(
              navigation: locator<NavigationService>(),
              destination: destination,
              width: drawerWidth,
              onClose: () {
                if (context.mounted) Scaffold.of(context).closeDrawer();
              },
            ),
          ),
        ),
      ),
      body: body,
    );
  }
}
