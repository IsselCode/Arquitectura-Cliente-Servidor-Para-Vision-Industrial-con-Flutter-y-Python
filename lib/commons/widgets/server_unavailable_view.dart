import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_core.dart';

import '../../core/services/server_api.dart';
import '../dialogs/vision_dialog.dart';

class ServerUnavailableView extends StatefulWidget {
  const ServerUnavailableView({
    super.key,
    required this.reason,
    required this.onRetry,
    required this.onChangeServer,
  });

  final ServerRecoveryReason reason;
  final Future<void> Function() onRetry;
  final Future<void> Function() onChangeServer;

  @override
  State<ServerUnavailableView> createState() => _ServerUnavailableViewState();
}

class _ServerUnavailableViewState extends State<ServerUnavailableView> {
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on AppException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (title, description, icon) = switch (widget.reason) {
      ServerRecoveryReason.connection => (
        'Servidor no disponible',
        'Se perdió la conexión con la estación.',
        Icons.cloud_off_outlined,
      ),
      ServerRecoveryReason.workspace => (
        'Workspace inactivo',
        'Vuelve a cargar el workspace para continuar.',
        Icons.sync,
      ),
      ServerRecoveryReason.session => (
        'Sesión interrumpida',
        'Vuelve a validar tu sesión con la estación.',
        Icons.lock_outline,
      ),
    };
    return VisionDialog(
      title: title,
      badge: Icon(icon),
      description: _error ?? description,
      actionText: _busy ? 'Reconectando…' : 'Reintentar',
      cancelText: 'Cambiar servidor',
      actionsEnabled: !_busy,
      onAction: () => _run(widget.onRetry),
      onCancel: () => _run(widget.onChangeServer),
    );
  }
}
