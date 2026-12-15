import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:issel_code_widgets/issel_core.dart';

import '../../../../commons/dialogs/confirm_dialog.dart';
import '../../../../commons/dialogs/vision_dialog.dart';
import '../../domain/entities/inspection_feature.dart';
import '../controllers/config_machine_ctrl.dart';
import 'feature_config_fields.dart';
import 'feature_config_guide.dart';

class FeatureConfigDialog extends StatefulWidget {
  const FeatureConfigDialog({
    super.key,
    required this.feature,
    required this.controller,
  });

  final InspectionFeature feature;
  final ConfigMachineCtrl controller;

  @override
  State<FeatureConfigDialog> createState() => _FeatureConfigDialogState();
}

class _FeatureConfigDialogState extends State<FeatureConfigDialog> {
  late final _fields = fieldsForTool(widget.feature.type);
  late final _fieldTargets = {
    for (final field in _fields) field.key: GlobalKey(),
  };
  final _actionTarget = GlobalKey();
  bool _showGuide = false;
  final _form = GlobalKey<FormState>();
  final _inputs = <String, TextEditingController>{};
  final _values = <String, Object?>{};
  bool _loading = true;
  bool _loaded = false;
  bool _hasConfig = false;
  bool _writing = false;
  String? _error;
  num? _referenceDiameter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final input in _inputs.values) {
      input.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textScaler = MediaQuery.textScalerOf(context);
    final buttonHeight = math.max(48.0, textScaler.scale(48));
    return PopScope(
      canPop: !_writing,
      child: FeatureConfigGuide(
        steps: _showGuide ? _guideSteps : const [],
        onClose: () => setState(() => _showGuide = false),
        child: VisionDialog(
          title: 'Configurar herramienta',
          badge: const Icon(Icons.tune),
          description: widget.feature.type.label,
          actionText: 'Guardar configuración',
          actionKey: _actionTarget,
          onAction: _loaded ? _save : null,
          onCancel: () => Navigator.of(context).pop(false),
          actionsEnabled: !_writing,
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (_loading || _writing)
                Center(
                  child: Semantics(
                    liveRegion: true,
                    label: _loading
                        ? 'Cargando configuración'
                        : 'Actualizando configuración',
                    child: MediaQuery.disableAnimationsOf(context)
                        ? Icon(Icons.sync_rounded, color: colors.primary)
                        : IsselCircularProgressIndicator(),
                  ),
                ),
              if (_loaded) ...[
                _buildTutorialAction(context),
                AbsorbPointer(
                  absorbing: _writing,
                  child: ExcludeFocus(
                    excluding: _writing,
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 12,
                        children: [
                          for (final field in _fields) _buildField(field),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              if (_error case final error?)
                Semantics(
                  liveRegion: true,
                  child: Text(error, style: TextStyle(color: colors.error)),
                ),
              if (!_loaded && !_loading)
                IsselButton(
                  text: 'Reintentar',
                  height: buttonHeight,
                  onTap: _load,
                ),
              if (_hasConfig)
                IsselButton(
                  text: 'Borrar configuración',
                  height: buttonHeight,
                  color: Colors.transparent,
                  textColor: _writing ? colors.outline : colors.error,
                  onTap: _writing ? null : _clear,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTutorialAction(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = _writing ? colors.outline : colors.primary;
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: Semantics(
        button: true,
        enabled: !_writing,
        child: IntrinsicWidth(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: IsselPill(
              height: null,
              color: Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              onTap: _writing ? null : _openGuide,
              widget: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Icon(Icons.help_outline_rounded, size: 18, color: foreground),
                  Flexible(
                    child: Text(
                      'Ver tutorial',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildField(FeatureConfigField field) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (_isWidthHeight && field.key == 'measure_height') {
      final selected = _values[field.key] == true;
      final height = math.max(48.0, MediaQuery.textScalerOf(context).scale(48));
      return Column(
        key: _fieldTargets[field.key],
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Text(field.label, style: theme.textTheme.labelLarge),
          Row(
            spacing: 8,
            children: [
              for (final (value, label) in const [
                (false, 'Ancho'),
                (true, 'Alto'),
              ])
                Expanded(
                  child: Semantics(
                    selected: value == selected,
                    inMutuallyExclusiveGroup: true,
                    child: IsselRadioTile<bool>(
                      value: value,
                      groupValue: selected,
                      label: label,
                      alignment: Alignment.center,
                      height: height,
                      surfaceColor: colors.surfaceContainer,
                      onChanged: _writing
                          ? null
                          : (value) =>
                                setState(() => _values[field.key] = value),
                    ),
                  ),
                ),
            ],
          ),
        ],
      );
    }
    if (_isReadOnlyMeasurement(field)) {
      final expected = _isDiameter
          ? _referenceDiameter
          : widget.feature.region.measurement(
              measureHeight: _values['measure_height'] == true,
            );
      return Column(
        key: _fieldTargets[field.key],
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Text(field.label, style: theme.textTheme.labelLarge),
          IsselPill(
            text: expected == null
                ? 'Pendiente de calcular'
                : formatPixels(expected),
            color: colors.surfaceContainer,
            textColor: colors.primary,
            alignment: AlignmentDirectional.centerStart,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            height: null,
          ),
        ],
      );
    }
    if (field.defaultValue is bool) {
      return IsselToggleField(
        key: _fieldTargets[field.key],
        title: field.label,
        value: _values[field.key] as bool,
        backColor: colors.surfaceContainer,
        valueBackColor: colors.surface,
        onChanged: (value) {
          if (!_writing) setState(() => _values[field.key] = value);
        },
      );
    }

    final optionalBarcodeText =
        widget.feature.type == InspectionToolType.barcode &&
        field.key == 'expected_text' &&
        !_participatesInGlobal;
    final label = optionalBarcodeText
        ? '${field.label} (opcional)'
        : field.label;
    return Column(
      key: _fieldTargets[field.key],
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(label, style: theme.textTheme.labelLarge),
        if (field.options.isNotEmpty)
          IsselDropdown2<String>(
            color: colors.surfaceContainer,
            hintText: label,
            value: _values[field.key] as String,
            items: [
              for (final option in field.options.entries)
                DropdownMenuItem(value: option.key, child: Text(option.value)),
            ],
            onChanged: (value) {
              if (!_writing && value != null) {
                setState(() => _values[field.key] = value);
              }
            },
          )
        else
          Semantics(
            label: label,
            child: IsselTextFormField(
              controller: _inputs[field.key],
              hintText: '',
              height: 48,
              fillColor: colors.surfaceContainer,
              readOnly: _writing,
              keyboardType: field.isNumeric
                  ? TextInputType.numberWithOptions(decimal: !field.integer)
                  : TextInputType.text,
              validator: (value) => field.validate(
                value ?? '',
                participatesInGlobal: _participatesInGlobal,
              ),
            ),
          ),
      ],
    );
  }

  void _openGuide() {
    FocusScope.of(context).unfocus();
    setState(() => _showGuide = true);
  }

  List<FeatureConfigGuideStep> get _guideSteps => [
    for (final field in _fields)
      (
        target: _fieldTargets[field.key]!,
        title: field.label,
        description: field.guideDescription,
      ),
    (
      target: _actionTarget,
      title: 'Guardar configuración',
      description: 'Guarda los ajustes cuando termines de revisar los campos.',
    ),
  ];

  bool get _participatesInGlobal => _values['participates_in_global'] == true;

  bool get _isWidthHeight =>
      widget.feature.type == InspectionToolType.widthHeight;

  bool get _isDiameter => widget.feature.type == InspectionToolType.diameter;

  bool _isReadOnlyMeasurement(FeatureConfigField field) =>
      (_isWidthHeight || _isDiameter) && field.key == 'expected';

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await widget.controller.loadFeatureConfig(widget.feature.id);
    if (!mounted) return;
    setState(() {
      _loading = false;
      switch (result) {
        case AppSuccess(:final value):
          _hasConfig = value != null;
          if (_isDiameter) _referenceDiameter = readDiameterReference(value);
          for (final field in _fields) {
            if (_isReadOnlyMeasurement(field)) continue;
            final current =
                value?[field.key] ??
                (field.key == 'tolerance_px'
                    ? legacyDiameterTolerancePx(value)
                    : null) ??
                field.defaultValue;
            if (field.usesTextInput) {
              _inputs[field.key] = TextEditingController(
                text: current?.toString(),
              );
            } else {
              _values[field.key] = current;
            }
          }
          _loaded = true;
        case AppError(:final failure):
          _error = failure.message;
      }
    });
  }

  Future<void> _save() async {
    if (_writing || !_form.currentState!.validate()) return;
    final config = <String, Object?>{
      for (final field in _fields)
        if (!_isReadOnlyMeasurement(field))
          field.key: field.usesTextInput
              ? field.parse(_inputs[field.key]!.text)
              : _values[field.key],
    };
    await _write(
      () => widget.controller.saveFeatureConfig(widget.feature.id, config),
    );
  }

  Future<void> _clear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const ConfirmDialog(
        title: 'Borrar configuración',
        message: 'La herramienta quedará pendiente de configurar.',
        icon: Icons.delete_outline,
        confirmText: 'Borrar',
        destructive: true,
      ),
    );
    if (!mounted || confirmed != true || _writing) return;
    await _write(() => widget.controller.clearFeatureConfig(widget.feature.id));
  }

  Future<void> _write<T>(Future<AppResult<T>> Function() operation) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _writing = true;
      _error = null;
    });
    try {
      final result = await operation();
      if (!mounted) return;
      switch (result) {
        case AppSuccess():
          Navigator.of(context).pop(true);
        case AppError(:final failure):
          setState(() => _error = failure.message);
      }
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }
}
