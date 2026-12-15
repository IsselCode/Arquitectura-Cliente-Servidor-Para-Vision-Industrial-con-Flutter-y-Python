import 'package:flutter/material.dart';

import '../../../../commons/dialogs/vision_dialog.dart';

enum WorkspaceAction { rename, delete }

class WorkspaceActionsDialog extends StatelessWidget {
  const WorkspaceActionsDialog({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.of(context);
    final colors = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    );
    return VisionDialog(
      title: name,
      badge: const Icon(Icons.tune_rounded),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          FilledButton.icon(
            onPressed: () => navigator.pop(WorkspaceAction.rename),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 48),
              shape: shape,
            ),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Actualizar nombre'),
          ),
          OutlinedButton.icon(
            onPressed: () => navigator.pop(WorkspaceAction.delete),
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.error,
              minimumSize: const Size(0, 48),
              shape: shape,
            ),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Eliminar'),
          ),
        ],
      ),
      onCancel: () => navigator.pop(),
    );
  }
}
