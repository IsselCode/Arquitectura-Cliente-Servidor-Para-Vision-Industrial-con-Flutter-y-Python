import 'package:flutter/material.dart';

import '../../../../commons/dialogs/confirm_dialog.dart';

class DeleteDBDialog extends StatelessWidget {
  const DeleteDBDialog({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) => ConfirmDialog(
    title: 'Eliminar configuración',
    message:
        'Se eliminará «$name» junto con sus imágenes y datos de trazabilidad.',
    icon: Icons.delete_outline,
    confirmText: 'Eliminar',
    destructive: true,
  );
}
