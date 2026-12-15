import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:issel_code_widgets/issel_core.dart';

import '../../../../commons/dialogs/vision_dialog.dart';
import '../../domain/entities/server_user.dart';
import '../controllers/users_controller.dart';

class UserFormDialog extends StatefulWidget {
  const UserFormDialog({super.key, required this.controller, this.user});

  final UsersController controller;
  final ServerUser? user;

  @override
  State<UserFormDialog> createState() => _UserFormDialogState();
}

class _UserFormDialogState extends State<UserFormDialog> {
  final _form = GlobalKey<FormState>();
  late final _username = TextEditingController(text: widget.user?.username);
  late final _displayName = TextEditingController(
    text: widget.user?.displayName,
  );
  final _password = TextEditingController();
  late UserRole? _role = widget.user?.role;
  late bool _active = widget.user?.isActive ?? true;
  String? _error;
  bool _submitting = false;

  @override
  void dispose() {
    _username.dispose();
    _displayName.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final user = widget.user;
    final editing = user != null;
    final height = math.max(
      48.0,
      MediaQuery.textScalerOf(context).scale(22) + 20,
    );

    return PopScope(
      canPop: !_submitting,
      child: Form(
        key: _form,
        child: VisionDialog(
          title: editing ? 'Editar usuario' : 'Nuevo usuario',
          badge: Icon(
            editing
                ? Icons.manage_accounts_outlined
                : Icons.person_add_outlined,
          ),
          actionText: _submitting
              ? 'Guardando…'
              : editing
              ? 'Guardar cambios'
              : 'Crear usuario',
          actionsEnabled: !_submitting,
          onAction: _submit,
          onCancel: () => Navigator.of(context).pop(false),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              ExcludeFocus(
                excluding: _submitting,
                child: IgnorePointer(
                  ignoring: _submitting,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      _field(
                        'Nombre de usuario',
                        IsselTextFormField(
                          controller: _username,
                          hintText: '',
                          height: height,
                          fillColor: colors.surfaceContainer,
                          textInputAction: TextInputAction.next,
                          validator: (value) => _validateLength(
                            _normalizeUsername(value),
                            min: 3,
                            max: 50,
                            original: user?.username,
                          ),
                        ),
                      ),
                      _field(
                        'Nombre visible',
                        IsselTextFormField(
                          controller: _displayName,
                          hintText: '',
                          height: height,
                          fillColor: colors.surfaceContainer,
                          textInputAction: TextInputAction.next,
                          validator: (value) => _validateLength(
                            value,
                            min: 3,
                            max: 100,
                            original: user?.displayName,
                          ),
                        ),
                      ),
                      _field(
                        editing ? 'Nueva contraseña' : 'Contraseña',
                        IsselTextFormField(
                          controller: _password,
                          hintText: editing ? 'Opcional' : '',
                          height: height,
                          obscureText: true,
                          fillColor: colors.surfaceContainer,
                          validator: (value) => _validateLength(
                            value,
                            min: 6,
                            max: 128,
                            original: editing ? '' : null,
                          ),
                        ),
                      ),
                      _field(
                        'Rol',
                        DropdownButtonFormField<UserRole>(
                          initialValue: _role,
                          isExpanded: true,
                          style: theme.textTheme.bodyMedium,
                          borderRadius: BorderRadius.circular(10),
                          decoration: InputDecoration(
                            hintText: 'Selecciona un rol',
                            filled: true,
                            fillColor: colors.surfaceContainer,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 14,
                            ),
                            border: OutlineInputBorder(
                              borderSide: BorderSide.none,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          items: [
                            for (final role in UserRole.values)
                              DropdownMenuItem(
                                value: role,
                                child: Text(role.label),
                              ),
                          ],
                          onChanged: (role) => setState(() => _role = role),
                          validator: (role) =>
                              role == null ? 'Selecciona un rol.' : null,
                        ),
                      ),
                      if (user != null && !widget.controller.isOwnAccount(user))
                        SwitchListTile(
                          title: const Text('Cuenta activa'),
                          value: _active,
                          onChanged: (value) => setState(() => _active = value),
                          tileColor: colors.surfaceContainer,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (_error case final error?)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(String label, Widget field) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelMedium),
      Semantics(label: label, child: field),
    ],
  );

  String _normalizeUsername(String? value) {
    final username = value ?? '';
    return username == widget.user?.username ? username : username.trim();
  }

  String? _validateLength(
    String? value, {
    required int min,
    required int max,
    required String? original,
  }) {
    final text = value ?? '';
    if (text == original) return null;
    if (text.isEmpty) return 'Campo requerido.';
    final length = text.runes.length;
    return length < min || length > max
        ? 'Escribe entre $min y $max caracteres.'
        : null;
  }

  Future<void> _submit() async {
    if (_submitting || !_form.currentState!.validate()) return;
    final user = widget.user;
    final username = _normalizeUsername(_username.text);
    final displayName = _displayName.text;
    final password = _password.text;
    final role = _role!;
    final changes = user == null
        ? null
        : UserChanges(
            username: username == user.username ? null : username,
            displayName: displayName == user.displayName ? null : displayName,
            password: password.isEmpty ? null : password,
            role: role == user.role ? null : role,
            isActive: _active == user.isActive ? null : _active,
          );
    if (changes?.isEmpty == true) {
      Navigator.of(context).pop(false);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await (user == null
          ? widget.controller.createUser((
              username: username,
              displayName: displayName,
              password: password,
              role: role,
            ))
          : widget.controller.updateUser(user.uid, changes!));
      if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
      switch (result) {
        case AppSuccess<ServerUser>():
          Navigator.of(context).pop(true);
        case AppError<ServerUser>(:final failure):
          setState(() => _error = failure.message);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }
}
