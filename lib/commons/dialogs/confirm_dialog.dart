import 'package:flutter/material.dart';

import 'vision_dialog.dart';

class ConfirmDialog extends StatelessWidget {
  const ConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    required this.icon,
    this.confirmText = 'Confirmar',
    this.destructive = false,
  });

  final String title;
  final String message;
  final IconData icon;
  final String confirmText;
  final bool destructive;

  @override
  Widget build(BuildContext context) => VisionDialog(
    title: title,
    badge: Icon(icon),
    description: message,
    actionText: confirmText,
    destructive: destructive,
    onAction: () => Navigator.of(context).pop(true),
    onCancel: () => Navigator.of(context).pop(false),
  );
}
