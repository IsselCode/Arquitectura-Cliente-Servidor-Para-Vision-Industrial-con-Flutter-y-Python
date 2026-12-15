import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:issel_code_widgets/issel_core.dart';
import 'package:lottie/lottie.dart';

import '../../../../commons/dialogs/confirm_dialog.dart';
import '../../../../commons/widgets/vision_content.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/toast_service.dart';
import '../../../../inject_container.dart';
import '../../../workspace/domain/entities/config_entity.dart';
import '../../../workspace/presentation/widgets/workspace_scaffold.dart';
import '../../domain/repositories/machine_io_repository.dart';
import '../controllers/machine_io_controller.dart';

class MachineIoView extends StatefulWidget {
  const MachineIoView({
    super.key,
    required this.config,
    required this.repository,
  });

  final ConfigEntity config;
  final MachineIoRepository repository;

  @override
  State<MachineIoView> createState() => _MachineIoViewState();
}

class _MachineIoViewState extends State<MachineIoView> {
  static const _contentPadding = EdgeInsets.all(20);
  static const _compactAnimationHeight = 132.0;
  static const _compactGap = 12.0;

  final _form = GlobalKey<FormState>();
  final _ip = TextEditingController();
  late final MachineIoController _controller;
  bool _externalScanner = false;

  @override
  void initState() {
    super.initState();
    _controller = MachineIoController(
      widget.repository,
      widget.config.filename,
    );
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    _ip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inlineMenu =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return WorkspaceScaffold(
      destination: VisionDestination.machine,
      showAppBar: !inlineMenu,
      body: SafeArea(
        top: inlineMenu,
        left: false,
        right: false,
        child: Stack(
          fit: StackFit.expand,
          children: [
            LayoutBuilder(
              builder: (context, viewport) => VisionContent(
                padding: _contentPadding,
                child: ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) {
                    if (_controller.settings == null) {
                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 360),
                          child: VisionSurface(
                            child: Column(
                              spacing: _compactGap,
                              children: [
                                if (_controller.loadFailure
                                    case final failure?) ...[
                                  Text(
                                    failure.message,
                                    textAlign: TextAlign.center,
                                  ),
                                  IsselButton(
                                    text: 'Reintentar',
                                    onTap: _controller.busy ? null : _load,
                                  ),
                                ] else ...[
                                  IsselCircularProgressIndicator(),
                                  const Text('Cargando configuración I/O…'),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    }
                    return Form(
                      key: _form,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final stacked =
                              MediaQuery.orientationOf(context) ==
                                  Orientation.portrait ||
                              constraints.maxWidth < 740;
                          final controls = VisionSurface(
                            padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                            child: Column(
                              spacing: 16,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _plcPanel(context),
                                _workspacePanel(context),
                                Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: IsselButton(
                                    text: 'Guardar cambios',
                                    width: stacked ? double.infinity : 216,
                                    height: 48,
                                    onTap: _controller.busy ? null : _save,
                                  ),
                                ),
                                if (_controller.busy)
                                  const LinearProgressIndicator(minHeight: 2),
                              ],
                            ),
                          );
                          final animation = _MachineIoAnimation(
                            height: stacked ? _compactAnimationHeight : 320,
                          );
                          if (stacked) {
                            return Column(
                              spacing: _compactGap,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                animation,
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight:
                                        (viewport.maxHeight -
                                                _contentPadding.vertical -
                                                _compactAnimationHeight -
                                                _compactGap)
                                            .clamp(0.0, double.infinity),
                                  ),
                                  child: controls,
                                ),
                              ],
                            );
                          }
                          return ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight:
                                  (viewport.maxHeight -
                                          _contentPadding.vertical)
                                      .clamp(0.0, double.infinity),
                            ),
                            child: IntrinsicHeight(
                              child: Row(
                                spacing: 16,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(child: Center(child: animation)),
                                  Expanded(child: controls),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ),
            if (inlineMenu)
              const PositionedDirectional(
                top: 16,
                start: 0,
                end: 0,
                child: SafeArea(
                  top: false,
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(start: 20),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: DrawerButton(),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _plcPanel(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = _controller.status;
    final connected = status?.connected == true;
    final connectionLabel = switch (status?.connected) {
      true => status?.connectedIp ?? 'Conectado',
      false => 'Sin conexión',
      null => 'Sin estado',
    };

    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 8,
          children: [
            Text('PLC', style: theme.textTheme.titleMedium),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                spacing: 4,
                children: [
                  Flexible(
                    child: IntrinsicWidth(
                      child: Semantics(
                        label: connected ? 'PLC conectado' : null,
                        child: IsselPill(
                          height: null,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          color: colors.surfaceContainer,
                          widget: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 5,
                            children: [
                              Icon(
                                Icons.circle,
                                size: 6,
                                color: connected
                                    ? colors.primary
                                    : colors.outline,
                              ),
                              Flexible(
                                child: Text(
                                  connectionLabel,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: connected
                                        ? colors.primary
                                        : colors.outline,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Consultar estado del PLC',
                    onPressed: _controller.busy ? null : _refreshStatus,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
          ],
        ),
        _field(
          context,
          label: 'Dirección IP',
          controller: _ip,
          validator: (value) => (value ?? '').trim().isEmpty
              ? 'Escribe la dirección del PLC.'
              : null,
        ),
        VisionSurface(
          nested: true,
          padding: const EdgeInsets.all(6),
          child: ExcludeFocus(
            excluding: !connected || _controller.busy,
            child: IgnorePointer(
              ignoring: !connected || _controller.busy,
              child: Opacity(
                opacity: connected && !_controller.busy ? 1 : 0.55,
                child: IsselHeaderActionTile(
                  height: 64,
                  title: 'Iluminación',
                  subTitle: 'Salida Q1',
                  textButton: _controller.lastLightCommand == true
                      ? 'Apagar'
                      : 'Encender',
                  onPressed: _toggleLight,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _workspacePanel(BuildContext context) {
    final counters = _controller.settings!.counters;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Contadores', style: theme.textTheme.titleMedium),
        for (final (label, value) in [
          ('Piezas OK', counters.ok),
          ('Piezas NG', counters.ng),
        ])
          IsselInfoField(
            title: label,
            value: value.toString(),
            backColor: colors.surfaceContainer,
            valueBackColor: colors.surface,
          ),
        IsselButton(
          text: 'Reiniciar contadores',
          height: 48,
          color: colors.surfaceContainer,
          textColor: colors.primary,
          onTap: _controller.busy ? null : _resetCounters,
        ),
        SwitchListTile(
          title: const Text('Escáner externo'),
          value: _externalScanner,
          onChanged: _controller.busy
              ? null
              : (value) => setState(() => _externalScanner = value),
          tileColor: colors.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ],
    );
  }

  Widget _field(
    BuildContext context, {
    required String label,
    required TextEditingController controller,
    required FormFieldValidator<String> validator,
  }) {
    final theme = Theme.of(context);
    return Column(
      spacing: 6,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: theme.textTheme.labelLarge),
        Semantics(
          label: label,
          child: IsselTextFormField(
            hintText: '',
            controller: controller,
            height: 52,
            fillColor: theme.colorScheme.surfaceContainer,
            readOnly: _controller.busy,
            keyboardType: TextInputType.url,
            validator: validator,
          ),
        ),
      ],
    );
  }

  Future<void> _load() async {
    final result = await _controller.load();
    if (!mounted) return;
    if (result case AppSuccess(:final value)) {
      _applySettings(value);
      await _refreshStatus();
    }
  }

  void _applySettings(MachineSettings settings) {
    _ip.text = settings.ip;
    setState(() => _externalScanner = settings.externalScanner);
  }

  Future<void> _save() async {
    if (_controller.busy || !_form.currentState!.validate()) return;
    final saved = _controller.settings!;
    final ip = _ip.text.trim();
    if (ip == saved.ip && _externalScanner == saved.externalScanner) {
      return;
    }
    FocusScope.of(context).unfocus();
    final result = await _controller.save(
      ip: ip == saved.ip ? null : ip,
      externalScanner: _externalScanner == saved.externalScanner
          ? null
          : _externalScanner,
    );
    if (!mounted) return;
    if (result case AppSuccess(:final value)) _applySettings(value);
    _feedback(result, 'Configuración guardada.');
  }

  Future<void> _refreshStatus() async {
    final result = await _controller.refreshStatus();
    if (result case AppError<PlcStatus>(:final failure) when mounted) {
      locator<ToastService>().error(failure.message);
    }
  }

  Future<void> _resetCounters() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const ConfirmDialog(
        title: 'Reiniciar contadores',
        message: 'Los contadores de piezas OK y NG quedarán en cero.',
        icon: Icons.restart_alt,
        confirmText: 'Reiniciar',
        destructive: true,
      ),
    );
    if (!mounted || confirmed != true || _controller.busy) return;
    final result = await _controller.resetCounters();
    if (!mounted) return;
    _feedback(result, 'Contadores reiniciados.');
  }

  Future<void> _toggleLight() async {
    if (_controller.busy || _controller.status?.connected != true) {
      return;
    }
    final result = await _controller.setLight(
      _controller.lastLightCommand != true,
    );
    if (!mounted) return;
    _feedback(
      result,
      _controller.lastLightCommand == true
          ? 'Orden de encendido confirmada.'
          : 'Orden de apagado confirmada.',
    );
  }

  void _feedback<T>(AppResult<T> result, String success) {
    final toast = locator<ToastService>();
    switch (result) {
      case AppSuccess():
        toast.success(success);
      case AppError(:final failure):
        toast.error(failure.message);
    }
  }
}

class _MachineIoAnimation extends StatelessWidget {
  const _MachineIoAnimation({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: ExcludeSemantics(
      child: Lottie.asset(
        'assets/animations/estacion_io.lottie',
        fit: BoxFit.contain,
        animate: !MediaQuery.disableAnimationsOf(context),
        repeat: true,
      ),
    ),
  );
}
