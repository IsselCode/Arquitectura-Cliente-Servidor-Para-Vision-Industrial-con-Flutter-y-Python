import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:provider/provider.dart';

import '../../../../commons/widgets/vision_content.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/server_api.dart';
import '../../../../inject_container.dart';
import '../../../inspection_setup/domain/entities/inspection_feature.dart';
import '../../../inspection_setup/domain/repositories/inspection_features_repository.dart';
import '../../../workspace/domain/entities/config_entity.dart';
import '../../../workspace/presentation/widgets/workspace_scaffold.dart';
import '../../domain/entities/inspection.dart';
import '../../domain/repositories/evaluation_repository.dart';
import '../controllers/evaluation_controller.dart';
import '../widgets/inspection_image_panel.dart';

class EvalView extends StatelessWidget {
  const EvalView({
    super.key,
    required this.config,
    required this.repository,
    required this.features,
  });

  factory EvalView.forWorkspace(ConfigEntity config) =>
      EvalView(config: config, repository: locator(), features: locator());

  final ConfigEntity config;
  final EvaluationRepository repository;
  final InspectionFeaturesRepository features;

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    return ChangeNotifierProvider(
      key: ValueKey(config.filename),
      create: (context) => EvaluationController(
        repository: repository,
        features: features,
        workspace: config.filename,
        serverUnavailable: context.read<ServerApi?>()?.unavailable,
        canResume: () => route?.isActive ?? true,
      )..open(),
      child: const _EvaluationScreen(),
    );
  }
}

class _EvaluationScreen extends StatelessWidget {
  const _EvaluationScreen();

  static const _gap = 16.0;
  static const _inset = 20.0;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<EvaluationController>();
    final inlineMenu =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return WorkspaceScaffold(
      destination: VisionDestination.evaluation,
      showAppBar: !inlineMenu,
      body: SafeArea(
        top: inlineMenu,
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(_inset, _inset, _inset, 0),
              child: Stack(
                fit: StackFit.passthrough,
                children: [
                  _SessionControls(controller, inlineMenu: inlineMenu),
                  if (inlineMenu)
                    const PositionedDirectional(
                      top: 0,
                      start: 0,
                      child: DrawerButton(),
                    ),
                ],
              ),
            ),
            Expanded(
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    _inset,
                    _gap,
                    _inset,
                    _inset,
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) =>
                        _buildContent(controller, constraints.maxWidth),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(EvaluationController controller, double width) {
    final wide = width >= 840;
    final image = _EvaluationPreview(controller);
    final summary = _InspectionSummary(controller, wide: wide);
    final features = _FeatureResults(controller, compact: wide);
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: _gap,
        children: [
          Expanded(child: image),
          summary,
          Expanded(child: features),
        ],
      );
    }

    final featureWidth = (width * .19).clamp(184.0, 240.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _gap,
      children: [
        summary,
        Expanded(
          child: Row(
            spacing: _gap,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: image),
              SizedBox(width: featureWidth, child: features),
            ],
          ),
        ),
      ],
    );
  }
}

class _SessionControls extends StatelessWidget {
  const _SessionControls(this.controller, {required this.inlineMenu});

  final EvaluationController controller;
  final bool inlineMenu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final phase = controller.phase;
    final hasSession = phase != null && phase != InferencePhase.stopped;
    return VisionSurface(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        alignment: inlineMenu ? WrapAlignment.spaceBetween : WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 8,
        spacing: 12,
        children: [
          if (inlineMenu)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 40),
              child: Text(
                VisionDestination.evaluation.label,
                style: theme.textTheme.titleMedium,
              ),
            ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (controller.canRetry)
                TextButton(
                  onPressed: controller.retry,
                  child: const Text('Reintentar'),
                ),
              IsselButton(
                text: hasSession ? 'Detener' : 'Comenzar',
                width: 125,
                height: 32,
                onTap: controller.canStart || controller.canStop
                    ? (hasSession ? controller.stop : controller.start)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EvaluationPreview extends StatelessWidget {
  const _EvaluationPreview(this.controller);

  final EvaluationController controller;

  @override
  Widget build(BuildContext context) {
    final connected = controller.connected;
    final disconnected = controller.streamFailure != null;
    final sessionDetail =
        controller.sessionError ?? controller.sessionFailure?.message;
    final latest = controller.latest;
    final inspectionMessages = <String>{
      if (latest case InspectionError(:final detail)) detail.trim(),
      if (latest case InspectionResult(:final error, :final tools)) ...[
        if (error != null) error.trim(),
        for (final tool in tools)
          if (tool.error case final message?
              when tool.type == InspectionToolType.positionAdjustment.apiValue)
            message.trim(),
      ],
    }..remove('');
    final messages = <String>{
      ...inspectionMessages,
      if (latest is InspectionResult &&
          latest.verdict == null &&
          inspectionMessages.isEmpty)
        'La evaluación quedó incompleta.',
      if (sessionDetail != null) sessionDetail.trim(),
      if (controller.commandFailure case final failure?) failure.message.trim(),
      if (controller.streamFailure case final failure?) failure.message.trim(),
      if (controller.countersFailure case final failure?)
        'Contadores: ${failure.message}',
      if (controller.featuresFailure case final failure?)
        'Features: ${failure.message}',
    }..remove('');
    return Stack(
      fit: StackFit.expand,
      children: [
        InspectionImagePanel(
          inspection: controller.visibleInspection,
          preview: controller.preview,
          disconnected: disconnected,
        ),
        PositionedDirectional(
          top: 8,
          end: 8,
          start: 8,
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: _PreviewStatus(
              connected
                  ? 'Transmisión en vivo'
                  : disconnected
                  ? 'Transmisión desconectada'
                  : 'Conectando a la cámara…',
              color: connected
                  ? _outcomeColor(context, ToolOutcome.passed)
                  : null,
            ),
          ),
        ),
        PositionedDirectional(
          bottom: 8,
          end: 8,
          start: 8,
          child: Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final message in messages)
                Tooltip(
                  message: message,
                  excludeFromSemantics: true,
                  child: _PreviewStatus(message, isError: true),
                ),
              _PreviewStatus(switch (controller.phase) {
                InferencePhase.stopped => 'Sesión detenida',
                InferencePhase.starting => 'Iniciando sesión…',
                InferencePhase.ready => 'Esperando pieza',
                InferencePhase.busy => 'Evaluando pieza',
                InferencePhase.stopping => 'Deteniendo sesión…',
                InferencePhase.error => 'Sesión con error',
                null when sessionDetail != null => 'Sesión sin confirmar',
                null => 'Consultando sesión…',
              }),
            ],
          ),
        ),
      ],
    );
  }
}

class _PreviewStatus extends StatelessWidget {
  const _PreviewStatus(this.label, {this.color, this.isError = false});

  final String label;
  final Color? color;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: isError ? colors.errorContainer : colors.surface,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: isError ? colors.onErrorContainer : color,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class _InspectionSummary extends StatelessWidget {
  const _InspectionSummary(this.controller, {required this.wide});

  final EvaluationController controller;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final latest = controller.latest;
    final result = latest is InspectionResult ? latest : null;
    final colors = Theme.of(context).colorScheme;
    final theme = Theme.of(context).textTheme;
    final (label, outcome) = switch (latest) {
      InspectionResult(verdict: InspectionVerdict.ok) => (
        'OK',
        ToolOutcome.passed,
      ),
      InspectionResult(verdict: InspectionVerdict.ng) => (
        'NG',
        ToolOutcome.failed,
      ),
      InspectionResult() => ('Incompleta', ToolOutcome.error),
      InspectionError() => ('Error', ToolOutcome.error),
      null => ('Sin evaluación', null),
    };
    final color = _outcomeColor(context, outcome);
    final verdict = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: Color.alphaBlend(
          color.withValues(alpha: outcome == null ? 0 : .12),
          colors.surfaceContainer,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Última inspección', style: theme.labelMedium),
            Text(
              label,
              style:
                  (result?.verdict != null
                          ? theme.headlineLarge
                          : theme.titleLarge)
                      ?.copyWith(color: color, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
    final counts = [
      _Metric(
        'Piezas OK',
        controller.counters?.ok.toString() ?? '—',
        ToolOutcome.passed,
      ),
      _Metric(
        'Piezas NG',
        controller.counters?.ng.toString() ?? '—',
        ToolOutcome.failed,
      ),
    ];
    final times = [
      if (latest case InspectionError(:final elapsedMs))
        _Metric('Hasta el fallo', _time(elapsedMs))
      else
        _Metric('Disparo a envío', _time(controller.triggerToSendMs)),
      _Metric('Tiempo del motor', _time(result?.visionElapsedMs)),
    ];
    return VisionSurface(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          if (wide)
            _metricsRow([...counts, ...times], leading: verdict)
          else ...[
            verdict,
            _metricsRow(counts),
            _metricsRow(times),
          ],
        ],
      ),
    );
  }

  Widget _metricsRow(List<Widget> metrics, {Widget? leading}) =>
      IntrinsicHeight(
        child: Row(
          spacing: 8,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (leading != null) Expanded(flex: 2, child: leading),
            for (final metric in metrics) Expanded(child: metric),
          ],
        ),
      );

  String _time(double? ms) => ms == null ? '—' : '${ms.toStringAsFixed(1)} ms';
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, [this.outcome]);

  final String label;
  final String value;
  final ToolOutcome? outcome;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return VisionSurface(
      nested: true,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(label, style: text.labelMedium),
          Text(
            value,
            style: text.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: outcome == null ? null : _outcomeColor(context, outcome),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureResults extends StatefulWidget {
  const _FeatureResults(this.controller, {required this.compact});

  final EvaluationController controller;
  final bool compact;

  @override
  State<_FeatureResults> createState() => _FeatureResultsState();
}

class _FeatureResultsState extends State<_FeatureResults> {
  int _firstResult = 0;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final latest = controller.latest;
    final theme = Theme.of(context);
    final results = <Widget>[
      if (latest is InspectionResult && latest.tools.isNotEmpty)
        for (final tool in latest.tools)
          _FeatureRow(
            controller.toolName(tool),
            tool.outcome,
            detail:
                tool.type == InspectionToolType.positionAdjustment.apiValue ||
                    tool.error?.trim() == latest.error?.trim()
                ? null
                : tool.error,
          )
      else if (controller.featureNames.isNotEmpty)
        for (final name in controller.featureNames.values)
          _FeatureRow(name, null, pending: latest == null)
      else
        const Text('Sin resultados de features.'),
    ];
    return VisionSurface(
      padding: EdgeInsets.all(widget.compact ? 12 : 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const headerHeight = 36.0;
          const gap = 8.0;
          final rowHeight = MediaQuery.textScalerOf(context).scale(44) + 20;
          final bodyHeight = constraints.maxHeight - headerHeight - gap;
          final pageSize = ((bodyHeight + gap) / (rowHeight + gap))
              .floor()
              .clamp(1, results.length);
          final lastPage = (results.length - 1) ~/ pageSize;
          final page = (_firstResult ~/ pageSize).clamp(0, lastPage);
          final visible = results.skip(page * pageSize).take(pageSize);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: gap,
            children: [
              SizedBox(
                height: headerHeight.clamp(0.0, constraints.maxHeight),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Features',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    if (lastPage > 0) ...[
                      IconButton(
                        tooltip: 'Features anteriores',
                        onPressed: page > 0
                            ? () => setState(
                                () => _firstResult = (page - 1) * pageSize,
                              )
                            : null,
                        icon: const Icon(Icons.chevron_left),
                      ),
                      IconButton(
                        tooltip: 'Features siguientes',
                        onPressed: page < lastPage
                            ? () => setState(
                                () => _firstResult = (page + 1) * pageSize,
                              )
                            : null,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ],
                ),
              ),
              if (bodyHeight > 0)
                for (final result in visible)
                  SizedBox(
                    height: rowHeight.clamp(0.0, bodyHeight),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: SizedBox(
                        width: constraints.maxWidth,
                        height: rowHeight,
                        child: result,
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow(
    this.name,
    this.outcome, {
    this.detail,
    this.pending = false,
  });

  final String name;
  final ToolOutcome? outcome;
  final String? detail;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _outcomeColor(context, outcome);
    return VisionSurface(
      nested: true,
      padding: const EdgeInsets.all(10),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Tooltip(
                  message: name,
                  excludeFromSemantics: true,
                  child: Text(
                    name,
                    maxLines: detail == null ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(color: color),
                  ),
                ),
                if (detail case final message?)
                  Tooltip(
                    message: message,
                    excludeFromSemantics: true,
                    child: Text(
                      message,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
          IsselPill(
            text: switch (outcome) {
              ToolOutcome.passed => 'OK',
              ToolOutcome.failed => 'NG',
              ToolOutcome.informational => 'Info',
              ToolOutcome.skipped => 'Omitida',
              ToolOutcome.error => 'Error',
              null when pending => 'Pendiente',
              null => 'Sin datos',
            },
            textColor: color,
            color: theme.colorScheme.surface,
            height: null,
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          ),
        ],
      ),
    );
  }
}

Color _outcomeColor(BuildContext context, ToolOutcome? outcome) {
  final theme = Theme.of(context);
  return switch (outcome) {
    ToolOutcome.passed =>
      theme.brightness == Brightness.dark
          ? const Color(0xff7ce0a2)
          : const Color(0xff14693f),
    ToolOutcome.failed || ToolOutcome.error => theme.colorScheme.error,
    _ => theme.colorScheme.outline,
  };
}
