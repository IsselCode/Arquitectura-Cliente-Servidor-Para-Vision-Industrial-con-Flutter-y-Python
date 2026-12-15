import 'package:flutter/material.dart';

import '../../../../commons/dialogs/name_dialog.dart';

class WorkspaceNameDialog extends StatelessWidget {
  const WorkspaceNameDialog({super.key, this.currentName});

  final String? currentName;

  static final _allowedName = RegExp(r'^[\p{L}\p{N}\s]+$', unicode: true);

  @override
  Widget build(BuildContext context) {
    final editing = currentName != null;
    return NameDialog(
      title: editing ? 'Editar nombre' : 'Nueva configuración',
      field: 'Nombre de la configuración',
      action: editing ? 'Guardar nombre' : 'Crear configuración',
      icon: editing ? Icons.edit_outlined : Icons.create_new_folder_outlined,
      initialValue: currentName ?? '',
      validator: _validateName,
    );
  }

  static String? _validateName(String? value) {
    final input = value ?? '';
    final name = input.trim();
    if (name.isEmpty) return 'Campo requerido';
    if (input.runes.length > 100) return 'Usa un máximo de 100 caracteres.';
    if (!_allowedName.hasMatch(name)) {
      return 'Usa solo letras, números y espacios.';
    }
    return null;
  }
}
