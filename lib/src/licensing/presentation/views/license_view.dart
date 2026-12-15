import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:issel_code_widgets/issel_core.dart';
import 'package:provider/provider.dart';

import '../../../../commons/dialogs/vision_dialog.dart';
import '../../../../commons/widgets/access_form_layout.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/toast_service.dart';
import '../../../../inject_container.dart';
import '../../../devices/presentation/views/scan_devices_view.dart';
import '../../domain/entities/license_entity.dart';
import '../controllers/license_controller.dart';

class LicenseView extends StatefulWidget {
  const LicenseView({super.key});

  @override
  State<LicenseView> createState() => _LicenseViewState();
}

class _LicenseViewState extends State<LicenseView> {
  final _form = GlobalKey<FormState>();
  final _key = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    // VisionDialog handles the keyboard inset.
    resizeToAvoidBottomInset: false,
    body: SafeArea(
      child: Form(
        key: _form,
        child: VisionDialog(
          title: 'Activar licencia',
          badge: const Icon(Icons.key_outlined),
          description: 'Ingresa la clave de 16 caracteres.',
          actionText: _submitting ? 'Activando…' : 'Activar licencia',
          actionsEnabled: !_submitting,
          onAction: _submit,
          content: IsselTextFormField(
            controller: _key,
            hintText: 'Clave de licencia',
            height: 52,
            fillColor: Theme.of(context).colorScheme.surfaceContainer,
            readOnly: _submitting,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            validator: (value) =>
                requiredField(value) ??
                (value!.trim().length == 16
                    ? null
                    : 'La clave debe tener 16 caracteres'),
          ),
        ),
      ),
    ),
  );

  Future<void> _submit() async {
    if (_submitting || !_form.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final result = await context.read<LicenseController>().activateLicense(
        _key.text.trim(),
      );
      if (!mounted) return;
      switch (result) {
        case AppSuccess<LicenseEntity>():
          locator<ToastService>().success('Licencia activada');
          locator<NavigationService>().pushAndRemoveUntil(
            const ScanDevicesView(),
            VisionDestination.devices,
          );
        case AppError<LicenseEntity>(:final failure):
          locator<ToastService>().error(failure.message);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }
}
