import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';

import '../../../../commons/dialogs/vision_dialog.dart';
import '../../../../core/app/consts.dart';

enum ConfigEvalType { config, eval }

class ConfigEvalDialog extends StatelessWidget {
  const ConfigEvalDialog({super.key});

  @override
  Widget build(BuildContext context) => VisionDialog(
    title: 'Configuración y evaluación',
    badge: const Icon(Icons.alt_route_rounded),
    content: LayoutBuilder(
      builder: (context, constraints) {
        final options = [
          _option(
            context,
            asset: AppAssets.pieza,
            title: 'Configurar',
            operation: ConfigEvalType.config,
          ),
          _option(
            context,
            asset: AppAssets.configuracion,
            title: 'Evaluar',
            operation: ConfigEvalType.eval,
          ),
        ];
        if (constraints.maxWidth < 272) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: options,
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [for (final option in options) Expanded(child: option)],
          ),
        );
      },
    ),
    onCancel: () => Navigator.of(context).pop(),
  );

  Widget _option(
    BuildContext context, {
    required String asset,
    required String title,
    required ConfigEvalType operation,
  }) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      child: IsselPill(
        height: null,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        color: theme.colorScheme.surfaceContainer,
        onTap: () => Navigator.of(context).pop(operation),
        widget: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Image.asset(
              asset,
              width: 56,
              height: 56,
              excludeFromSemantics: true,
            ),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall,
            ),
          ],
        ),
      ),
    );
  }
}
