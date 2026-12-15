import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:issel_code_widgets/issel_core.dart';

import '../../../../commons/dialogs/confirm_dialog.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/toast_service.dart';
import '../../../../inject_container.dart';
import '../../../workspace/presentation/widgets/workspace_scaffold.dart';
import '../../domain/entities/server_user.dart';
import '../../domain/repositories/users_repository.dart';
import '../controllers/users_controller.dart';
import '../dialogs/user_form_dialog.dart';
import '../widgets/user_details.dart';
import '../widgets/users_directory.dart';
import '../widgets/users_toolbar.dart';

class UsersView extends StatefulWidget {
  const UsersView({super.key, required this.repository});

  final UsersRepository repository;

  @override
  State<UsersView> createState() => _UsersViewState();
}

class _UsersViewState extends State<UsersView> {
  late UsersController _controller;

  @override
  void initState() {
    super.initState();
    _controller = UsersController(widget.repository)..load();
  }

  @override
  void didUpdateWidget(covariant UsersView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.repository != oldWidget.repository) {
      _controller.dispose();
      _controller = UsersController(widget.repository)..load();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final controlHeight = math.max(48.0, scaler.scale(22) + 20);
    final inlineMenu =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    const menu = DrawerButton();
    return WorkspaceScaffold(
      destination: VisionDestination.users,
      showAppBar: !inlineMenu,
      body: SafeArea(
        top: inlineMenu,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 600;
            final horizontalMargin = wide ? 8.0 : 14.0;
            final sideBySide =
                constraints.maxWidth - 2 * horizontalMargin >= 900 &&
                scaler.scale(14) < 22;
            return Padding(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalMargin,
                vertical: wide ? 16 : 8,
              ),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1440),
                  child: ListenableBuilder(
                    listenable: _controller,
                    builder: (context, _) => Row(
                      spacing: 14,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: UsersDirectory(
                            controller: _controller,
                            inlineDetails: !sideBySide,
                            toolbar: _controller.isAccessDenied
                                ? (inlineMenu
                                      ? const Align(
                                          alignment:
                                              AlignmentDirectional.centerStart,
                                          child: menu,
                                        )
                                      : null)
                                : UsersToolbar(
                                    key: ObjectKey(_controller),
                                    query: _controller.query,
                                    searchEnabled: !_controller.isSaving,
                                    controlHeight: controlHeight,
                                    leading: inlineMenu ? menu : null,
                                    onSearch: _search,
                                    action: IsselButton(
                                      text: 'Nuevo usuario',
                                      height: controlHeight,
                                      onTap: _controller.canCreate
                                          ? () => _openForm()
                                          : null,
                                    ),
                                  ),
                            onEdit: (user) => _openForm(user),
                            onDelete: _confirmDelete,
                          ),
                        ),
                        if (sideBySide && !_controller.isAccessDenied)
                          _detailPane(),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _detailPane() {
    final user = _controller.selectedUser;
    return SizedBox(
      width: 310,
      child: UserDetailsPanel(
        onClose: user == null || _controller.isSaving
            ? null
            : () => _controller.selectUser(user),
        details: user == null
            ? null
            : UserDetails(
                user: user,
                showIdentity: true,
                isOwnAccount: _controller.isOwnAccount(user),
                busy: _controller.isSaving,
                onEdit: () => _openForm(user),
                onDelete: () => _confirmDelete(user),
              ),
      ),
    );
  }

  void _search(String name) {
    if (_controller.isLoading && _controller.query == name) return;
    _controller.load(name: name);
  }

  Future<void> _openForm([ServerUser? user]) async {
    if (_controller.isSaving) return;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => UserFormDialog(controller: _controller, user: user),
    );
    if (!mounted || saved != true || ModalRoute.isCurrentOf(context) != true) {
      return;
    }
    locator<ToastService>().success(
      user == null ? 'Usuario creado.' : 'Usuario actualizado.',
    );
  }

  Future<void> _confirmDelete(ServerUser user) async {
    if (_controller.isSaving || _controller.isOwnAccount(user)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmDialog(
        title: 'Eliminar usuario',
        message:
            '¿Eliminar la cuenta de ${user.displayName} (${user.username})? Esta acción es permanente.',
        icon: Icons.delete_outline,
        confirmText: 'Eliminar',
        destructive: true,
      ),
    );
    if (!mounted ||
        confirmed != true ||
        ModalRoute.isCurrentOf(context) != true) {
      return;
    }
    final result = await _controller.deleteUser(user.uid);
    if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
    switch (result) {
      case AppSuccess<void>():
        locator<ToastService>().success('Usuario eliminado.');
      case AppError<void>(:final failure):
        locator<ToastService>().error(failure.message);
    }
  }
}
