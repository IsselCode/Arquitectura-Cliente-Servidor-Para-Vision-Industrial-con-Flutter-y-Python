import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:issel_code_widgets/issel_core.dart';
import 'package:provider/provider.dart';

import '../../../../core/app/consts.dart';
import '../../../../core/app/vision_platform.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/toast_service.dart';
import '../../../../inject_container.dart';
import '../../../devices/domain/entities/device_entity.dart';
import '../../../devices/presentation/views/scan_devices_view.dart';
import '../../../evaluation/presentation/views/eval_view.dart';
import '../../../../commons/widgets/access_form_layout.dart';
import '../../../../commons/widgets/vision_content.dart';
import '../controllers/auth_controller.dart';
import '../../../workspace/presentation/controllers/config_controller.dart';
import '../../../workspace/presentation/views/database_selection_view.dart';

class LoginView extends StatefulWidget {
  const LoginView({
    super.key,
    required this.server,
    this.canChangeServer = false,
  });

  final DeviceEntity server;
  final bool canChangeServer;

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: !usesVisionDesktopShell && Navigator.canPop(context)
          ? AppBar()
          : null,
      body: VisionContent(
        centerWhenWide: true,
        maxWidth: 400,
        child: _loginCard(context),
      ),
    );
  }

  Widget _loginCard(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: colors.surface,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
            child: Form(
              key: _form,
              child: Column(
                spacing: 16,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      'Iniciar sesión',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  Text(
                    widget.server.name.isEmpty
                        ? widget.server.host
                        : widget.server.name,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.outline,
                    ),
                  ),
                  IsselTextFormField(
                    controller: _username,
                    hintText: 'Nombre de usuario',
                    prefixIcon: Icons.person_outline,
                    fillColor: colors.surfaceContainer,
                    height: 52,
                    readOnly: _submitting,
                    textInputAction: TextInputAction.next,
                    validator: requiredField,
                  ),
                  IsselTextFormField(
                    controller: _password,
                    hintText: 'Contraseña',
                    prefixIcon: Icons.lock_outline,
                    fillColor: colors.surfaceContainer,
                    height: 52,
                    obscureText: true,
                    readOnly: _submitting,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    validator: (value) => value == null || value.isEmpty
                        ? 'Campo requerido'
                        : null,
                  ),
                  IsselButton(
                    text: _submitting ? 'Ingresando…' : 'Ingresar',
                    height: 54,
                    onTap: _submitting ? null : _submit,
                  ),
                  if (widget.canChangeServer)
                    TextButton(
                      onPressed: _submitting
                          ? null
                          : () => locator<NavigationService>().pushReplacement(
                              const ScanDevicesView(),
                              VisionDestination.devices,
                            ),
                      child: const Text('Cambiar servidor'),
                    ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: -32,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              width: 64,
              height: 64,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: colors.surface,
                shape: BoxShape.circle,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceContainer,
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Image.asset(
                    AppAssets.logo,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    if (_submitting || !_form.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final result = await context.read<AuthController>().authenticate(
        _username.text,
        _password.text,
      );
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      switch (result) {
        case AppSuccess<void>():
          final configs = context.read<ConfigController>()..clearSelection();
          final active = await configs.recoverActiveWorkspace();
          if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
          switch (active) {
            case AppSuccess(:final value):
              locator<NavigationService>().pushReplacement(
                value == null
                    ? const DatabaseSelectionView()
                    : EvalView.forWorkspace(value),
                value == null
                    ? VisionDestination.initialConfiguration
                    : VisionDestination.evaluation,
              );
            case AppError(:final failure):
              locator<ToastService>().error(failure.message);
          }
        case AppError<void>(:final failure):
          locator<ToastService>().error(failure.message);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }
}
