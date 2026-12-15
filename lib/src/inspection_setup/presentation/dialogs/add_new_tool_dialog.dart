import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:issel_code_widgets/issel_core.dart';

import '../../../../commons/dialogs/vision_dialog.dart';
import '../../domain/entities/inspection_feature.dart';

class AddNewToolDialog extends StatefulWidget {
  const AddNewToolDialog({
    super.key,
    required this.onSave,
    required this.hasPositionAdjustment,
  });

  final bool hasPositionAdjustment;

  final Future<AppResult<InspectionFeature>> Function(
    InspectionToolType type,
    String? tag,
  )
  onSave;

  @override
  State<AddNewToolDialog> createState() => _AddNewToolDialogState();
}

class _AddNewToolDialogState extends State<AddNewToolDialog> {
  final _name = TextEditingController();
  InspectionToolType? _type;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return PopScope(
      canPop: !_saving,
      child: VisionDialog(
        title: 'Nueva región de inspección',
        badge: const Icon(Icons.crop_free_rounded),
        actionText: _saving ? 'Guardando…' : 'Guardar región',
        actionsEnabled: !_saving,
        onAction: _submit,
        onCancel: () => Navigator.of(context).pop(),
        content: Column(
          spacing: 10,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Tipo de herramienta', style: theme.textTheme.labelLarge),
            LayoutBuilder(
              builder: (context, constraints) {
                const spacing = 8.0;
                final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
                final width = constraints.maxWidth;
                final tileWidth = width >= 330 * scale
                    ? (width - spacing) / 2
                    : width;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    for (final type in InspectionToolType.values)
                      if (type != InspectionToolType.positionAdjustment ||
                          !widget.hasPositionAdjustment)
                        SizedBox(
                          width: tileWidth,
                          child: Semantics(
                            selected: type == _type,
                            inMutuallyExclusiveGroup: true,
                            child: IsselRadioTile<InspectionToolType>(
                              value: type,
                              groupValue: _type,
                              label: type.label,
                              alignment: AlignmentDirectional.centerStart,
                              height: 48,
                              surfaceColor: colors.surfaceContainer,
                              onChanged: _saving
                                  ? null
                                  : (value) => setState(() {
                                      _type = value;
                                      _error = null;
                                    }),
                            ),
                          ),
                        ),
                  ],
                );
              },
            ),
            Text('Nombre (opcional)', style: theme.textTheme.labelLarge),
            Semantics(
              label: 'Nombre (opcional)',
              child: IsselTextFormField(
                controller: _name,
                hintText: '',
                height: 48,
                fillColor: colors.surfaceContainer,
                readOnly: _saving,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
              ),
            ),
            if (_error case final error?)
              Semantics(
                liveRegion: true,
                child: Text(error, style: TextStyle(color: colors.error)),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (_saving) return;
    final type = _type;
    if (type == null) {
      setState(() => _error = 'Selecciona el tipo de herramienta.');
      return;
    }
    final name = _name.text.trim();
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await widget.onSave(type, name.isEmpty ? null : name);
      if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
      switch (result) {
        case AppSuccess():
          Navigator.of(context).pop(true);
        case AppError(:final failure):
          setState(() => _error = failure.message);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
