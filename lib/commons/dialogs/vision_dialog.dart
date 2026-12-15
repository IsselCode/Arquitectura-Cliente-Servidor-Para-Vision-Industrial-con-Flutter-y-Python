import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';

import 'notched_dialog.dart';

class VisionDialog extends StatelessWidget {
  const VisionDialog({
    super.key,
    required this.title,
    required this.badge,
    this.description,
    this.content,
    this.actionText = 'Confirmar',
    this.cancelText = 'Cancelar',
    this.actionKey,
    this.onAction,
    this.onCancel,
    this.destructive = false,
    this.actionsEnabled = true,
  });

  final String title;
  final Widget badge;
  final String? description;
  final Widget? content;
  final String actionText;
  final String cancelText;
  final Key? actionKey;
  final VoidCallback? onAction;
  final VoidCallback? onCancel;
  final bool destructive;
  final bool actionsEnabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final actionHeight = math.max(
      48.0,
      MediaQuery.textScalerOf(context).scale(48),
    );
    final actionButton = IsselButton(
      key: actionKey,
      text: actionText,
      height: actionHeight,
      color: destructive ? colors.error : null,
      textColor: destructive ? colors.onError : null,
      onTap: actionsEnabled ? onAction : null,
    );

    return NotchedDialog(
      badge: IconTheme.merge(
        data: IconThemeData(
          size: 28,
          color: destructive ? colors.error : colors.primary,
        ),
        child: badge,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 20,
        children: [
          Column(
            spacing: 8,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              if (description case final message?)
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.outline,
                  ),
                ),
            ],
          ),
          ?content,
          if (onAction != null || onCancel != null)
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                if (onAction != null) actionButton,
                if (onCancel != null)
                  IsselButton(
                    text: cancelText,
                    height: actionHeight,
                    color: Colors.transparent,
                    textColor: actionsEnabled
                        ? colors.onSurface
                        : colors.outline,
                    onTap: actionsEnabled ? onCancel : null,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
