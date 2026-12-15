import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:issel_code_widgets/issel_core.dart';

import '../../../../commons/dialogs/vision_dialog.dart';
import '../../../../commons/widgets/vision_content.dart';
import '../../domain/entities/feature_training.dart';
import '../../domain/entities/inspection_feature.dart';
import '../../domain/repositories/inspection_features_repository.dart';

class FeatureTrainingPanel extends StatefulWidget {
  const FeatureTrainingPanel({
    super.key,
    required this.repository,
    required this.workspace,
    required this.feature,
    required this.labels,
    required this.samplesBusy,
    required this.refreshFeature,
  });

  final InspectionFeaturesRepository repository;
  final String workspace;
  final InspectionFeature feature;
  final Set<String> labels;
  final bool samplesBusy;
  final Future<void> Function() refreshFeature;

  @override
  State<FeatureTrainingPanel> createState() => _FeatureTrainingPanelState();
}

class _FeatureTrainingPanelState extends State<FeatureTrainingPanel> {
  Timer? _poll;
  FeatureTraining? _training;
  String? _trainingId;
  String? _requestError;
  bool _checking = true;
  bool _starting = false;
  bool _needsStatus = true;

  bool get _running =>
      _trainingId != null || _training?.status == TrainingStatus.running;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final feature = widget.feature;
    final binary = feature.type.takesLabeledSamples;
    final required = binary
        ? {'0', '1'}
        : {
            for (final rune in (feature.expectedSampleText ?? '').runes)
              String.fromCharCode(rune),
          };
    final missing = required.difference(widget.labels);
    final enough = missing.isEmpty && widget.labels.length >= 2;
    final canStart =
        !_checking &&
        !_starting &&
        !_running &&
        !_needsStatus &&
        !widget.samplesBusy &&
        feature.samplesConfigured &&
        enough;
    final training = _training;
    final summary = _running ? null : training?.summary;
    final error = _running ? null : training?.error;
    final colors = Theme.of(context).colorScheme;
    return Column(
      spacing: 8,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: math.min(144, MediaQuery.sizeOf(context).height * .26),
          ),
          child: SingleChildScrollView(
            primary: false,
            child: Column(
              spacing: 8,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.samplesBusy && feature.samplesConfigured && !enough)
                  Text(
                    missing.isEmpty
                        ? 'Se necesitan muestras de al menos dos caracteres distintos.'
                        : 'Faltan muestras de ${missing.map(_displayLabel).join(', ')}.',
                  ),
                if (_checking && !_running) const LinearProgressIndicator(),
                if (summary != null)
                  TextButton(
                    onPressed: () => _showSummary(summary),
                    child: const Text('Ver resultados del entrenamiento'),
                  ),
              ],
            ),
          ),
        ),
        IsselButton(
          text: _starting || _running ? 'Entrenando…' : 'Entrenar',
          height: 44,
          onTap: canStart ? _start : null,
        ),
        if (error != null) Text(error, style: TextStyle(color: colors.error)),
        if (training?.activeModelId != null && summary == null)
          const Text('Hay un modelo activo.'),
        if (_requestError case final message?)
          Text(message, style: TextStyle(color: colors.error)),
        if (_needsStatus && !_checking && !_starting)
          TextButton(
            onPressed: () => _refresh(trainingId: _trainingId),
            child: const Text('Consultar entrenamiento'),
          ),
      ],
    );
  }

  Future<void> _showSummary(TrainingSummary summary) => showDialog<void>(
    context: context,
    builder: (context) => VisionDialog(
      title: 'Entrenamiento completado',
      badge: const Icon(Icons.check_circle_outline),
      description: 'Modelo guardado',
      cancelText: 'Cerrar',
      onCancel: () => Navigator.of(context).pop(),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Expanded(
                  child: _metric(
                    context,
                    'Muestras utilizadas',
                    '${summary.sampleCount}',
                  ),
                ),
                Expanded(
                  child: _metric(
                    context,
                    'Duración',
                    '${summary.elapsedMs.toStringAsFixed(1)} ms',
                  ),
                ),
              ],
            ),
          ),
          VisionSurface(
            nested: true,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Text(
                  widget.feature.type.takesLabeledSamples
                      ? 'Muestras por clase'
                      : 'Muestras por carácter',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                for (final entry in summary.classCounts)
                  _classCount(
                    context,
                    _displayLabel(entry.label),
                    entry.count,
                    summary.sampleCount,
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _metric(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    return VisionSurface(
      nested: true,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(value, style: theme.textTheme.titleLarge),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _classCount(BuildContext context, String label, int count, int total) {
    return Column(
      spacing: 4,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 8,
          children: [
            Flexible(child: Text(label)),
            Text('$count', style: Theme.of(context).textTheme.titleSmall),
          ],
        ),
        ExcludeSemantics(
          child: LinearProgressIndicator(
            value: total > 0 ? (count / total).clamp(0.0, 1.0) : 0,
            minHeight: 4,
            borderRadius: BorderRadius.circular(4),
            backgroundColor: Theme.of(context).colorScheme.surface,
          ),
        ),
      ],
    );
  }

  String _displayLabel(String label) => widget.feature.type.takesLabeledSamples
      ? (label == '1' ? 'OK' : 'NG')
      : label;

  Future<void> _start() async {
    if (_starting || _checking || _running || _needsStatus) return;
    setState(() {
      _starting = true;
      _requestError = null;
    });
    final result = await widget.repository.startTraining(
      widget.workspace,
      widget.feature.id,
    );
    if (!mounted) return;
    switch (result) {
      case AppSuccess(:final value):
        setState(() {
          _starting = false;
          _trainingId = value;
        });
        _schedulePoll();
      case AppError(:final failure):
        final recover = const {
          'training_busy',
          'connection_error',
          'request_timeout',
          'invalid_response',
        }.contains(failure.code);
        setState(() {
          _starting = false;
          _needsStatus = recover;
          _requestError = _failureMessage(failure);
        });
        if (recover) await _refresh(keepError: true);
        if (const {
          'not_found',
          'feature_not_configured',
          'training_data_invalid',
        }.contains(failure.code)) {
          await widget.refreshFeature();
        }
    }
  }

  String _failureMessage(AppFailure failure) {
    final meta = failure.cause;
    if (meta case {'missing_labels': final List labels}) {
      final names = labels.whereType<String>().map(_displayLabel).join(', ');
      if (names.isNotEmpty) {
        return '${failure.message}. Faltan muestras de $names.';
      }
    }
    return failure.message;
  }

  void _schedulePoll() {
    _poll = Timer(const Duration(seconds: 1), () {
      unawaited(_refresh(trainingId: _trainingId));
    });
  }

  Future<void> _refresh({String? trainingId, bool keepError = false}) async {
    final previous = _training?.id;
    setState(() => _checking = true);
    var result = await widget.repository.loadTraining(
      widget.workspace,
      widget.feature.id,
      trainingId: trainingId,
    );
    if (!mounted) return;
    if (result case AppError(
      failure: AppFailure(code: 'training_not_found'),
    ) when trainingId != null) {
      result = await widget.repository.loadTraining(
        widget.workspace,
        widget.feature.id,
      );
    }
    if (!mounted) return;
    setState(() {
      _checking = false;
      switch (result) {
        case AppSuccess(:final value):
          _training = value;
          _trainingId = value.status == TrainingStatus.running
              ? value.id
              : null;
          _requestError = null;
          _needsStatus = false;
        case AppError(:final failure) when failure.code == 'training_not_found':
          _training = null;
          _trainingId = null;
          _needsStatus = false;
          if (!keepError) _requestError = null;
        case AppError(:final failure):
          _requestError = failure.message;
          _needsStatus = true;
      }
    });
    if (_running && !_needsStatus) _schedulePoll();
    if (result case AppSuccess(:final value)
        when value.summary != null &&
            (trainingId != null || (keepError && previous != value.id)) &&
            ModalRoute.isCurrentOf(context) == true) {
      unawaited(_showSummary(value.summary!));
    }
    if (result case AppSuccess(:final value)
        when value.errorCode == 'training_context_changed' &&
            trainingId == value.id) {
      await widget.refreshFeature();
    } else if (result case AppError(failure: AppFailure(code: 'not_found'))) {
      await widget.refreshFeature();
    }
  }
}
