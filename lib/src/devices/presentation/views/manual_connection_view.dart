import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:issel_code_widgets/issel_core.dart';
import 'package:provider/provider.dart';

import '../../../../commons/widgets/vision_content.dart';
import '../../../../core/app/vision_platform.dart';
import '../../domain/entities/device_entity.dart';
import '../controllers/device_controller.dart';

class ManualConnectionView extends StatefulWidget {
  const ManualConnectionView({super.key});

  @override
  State<ManualConnectionView> createState() => _ManualConnectionViewState();
}

class _ManualConnectionViewState extends State<ManualConnectionView> {
  static final _hostLabel = RegExp(
    r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$',
    caseSensitive: false,
  );
  static final _ipv4 = RegExp(r'^(?:[0-9]+\.){3}[0-9]+$');

  final _form = GlobalKey<FormState>();
  final _host = TextEditingController();
  final _port = TextEditingController(text: '8000');
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: usesVisionDesktopShell ? null : AppBar(),
      body: VisionContent(
        centerWhenWide: true,
        maxWidth: 460,
        child: VisionSurface(
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'Configura tu servidor',
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 6,
                  children: [
                    const Text('Dirección IP o nombre del servidor'),
                    IsselTextFormField(
                      controller: _host,
                      hintText: '192.168.1.100',
                      prefixIcon: Icons.dns_outlined,
                      fillColor: colors.surfaceContainer,
                      height: 52,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.next,
                      readOnly: _submitting,
                      validator: _validateHost,
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 6,
                  children: [
                    const Text('Puerto'),
                    IsselTextFormField(
                      controller: _port,
                      hintText: '8000',
                      prefixIcon: Icons.settings_ethernet,
                      fillColor: colors.surfaceContainer,
                      height: 52,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      readOnly: _submitting,
                      onSubmitted: (_) => _connect(),
                      validator: _validatePort,
                    ),
                  ],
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
                IsselButton(
                  text: _submitting ? 'Comprobando…' : 'Conectar',
                  height: 54,
                  textColor: _submitting ? colors.onSurface : null,
                  onTap: _submitting ? null : _connect,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? _validateHost(String? value) {
    final host = value?.trim() ?? '';
    if (host.isEmpty) return 'Ingresa la IP o el nombre del servidor.';
    return _isValidHost(host)
        ? null
        : 'Ingresa una IP o un nombre de servidor válido.';
  }

  bool _isValidHost(String host) {
    try {
      if (host.contains(':')) {
        return Uri(scheme: 'http', host: host).host.isNotEmpty;
      }
      final name = host.endsWith('.')
          ? host.substring(0, host.length - 1)
          : host;
      if (_ipv4.hasMatch(name)) {
        Uri.parseIPv4Address(name);
        return true;
      }
      return name.length <= 253 && name.split('.').every(_hostLabel.hasMatch);
    } on FormatException {
      return false;
    }
  }

  String? _validatePort(String? value) {
    final port = int.tryParse(value?.trim() ?? '', radix: 10);
    return port == null || port < 1 || port > 65535
        ? 'El puerto debe estar entre 1 y 65535.'
        : null;
  }

  Future<void> _connect() async {
    if (_submitting || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final result = await context.read<DeviceController>().verifyConnection(
        host: _host.text.trim(),
        port: int.parse(_port.text.trim(), radix: 10),
      );
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;

      switch (result) {
        case AppSuccess<DeviceEntity>(:final value):
          Navigator.of(context).pop(value);
        case AppError<DeviceEntity>(:final failure):
          setState(() => _error = failure.message);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }
}
