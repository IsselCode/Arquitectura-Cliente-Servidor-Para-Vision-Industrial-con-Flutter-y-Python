import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_core.dart';
import 'package:provider/provider.dart';

import '../../../../commons/dialogs/name_dialog.dart';
import '../../../../core/services/toast_service.dart';
import '../../../../inject_container.dart';
import '../../domain/entities/inspection_feature.dart';
import '../controllers/config_machine_ctrl.dart';
import '../dialogs/feature_config_dialog.dart';
import '../dialogs/feature_config_fields.dart';

enum _RegionAction { samples, configure, editTag, delete }

class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key, required this.onDelete});

  final ValueChanged<InspectionFeature> onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ctrl = context.watch<ConfigMachineCtrl>();
    return ValueListenableBuilder(
      valueListenable: ctrl.bBoxEditorController.selectedBoxListenable,
      builder: (context, selectedBox, _) => Column(
        spacing: 12,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Regiones de inspección', style: theme.textTheme.titleMedium),
          if (ctrl.loadingFeatures || ctrl.savingFeature)
            const LinearProgressIndicator(),
          if (ctrl.featuresFailure case final failure?) ...[
            Text(
              failure.message,
              style: TextStyle(color: theme.colorScheme.error),
            ),
            TextButton(
              onPressed: ctrl.loadFeatures,
              child: const Text('Reintentar cargar regiones'),
            ),
          ] else if (!ctrl.loadingFeatures && ctrl.features.isEmpty)
            Text(
              ctrl.imageReady
                  ? 'Dibuja una región sobre la imagen.'
                  : 'Carga la imagen maestra para agregar regiones.',
            ),
          for (final feature in ctrl.features)
            _regionTile(
              context,
              ctrl,
              feature,
              selected: selectedBox?.id == feature.id,
            ),
        ],
      ),
    );
  }

  Widget _regionTile(
    BuildContext context,
    ConfigMachineCtrl ctrl,
    InspectionFeature feature, {
    required bool selected,
  }) {
    final colors = Theme.of(context).colorScheme;
    final editor = ctrl.bBoxEditorController;
    final tag = feature.tag;
    final hasTag = tag != null && tag.isNotEmpty;
    final canConfigure = fieldsForTool(feature.type).isNotEmpty;
    final needsConfiguration = canConfigure && feature.config == null;
    final referenceDiameter = feature.type == InspectionToolType.diameter
        ? readDiameterReference(feature.config)
        : null;
    final typeLabel = referenceDiameter == null
        ? feature.type.label
        : '${feature.type.label} · ${formatPixels(referenceDiameter)}';
    final canSelect =
        ctrl.canEditFeatures &&
        editor.boxes.value.any((box) => box.id == feature.id);
    return ListTile(
      key: ValueKey(feature.id),
      contentPadding: const EdgeInsetsDirectional.only(start: 12, end: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: needsConfiguration
            ? BorderSide(color: colors.error, width: 2)
            : BorderSide.none,
      ),
      tileColor: colors.surfaceContainer,
      selected: selected,
      selectedTileColor: colors.primary,
      selectedColor: colors.onPrimary,
      title: Semantics(
        hint: needsConfiguration ? 'Pendiente de configurar' : null,
        child: Text(hasTag ? tag : typeLabel),
      ),
      subtitle: hasTag ? Text(typeLabel) : null,
      onTap: canSelect ? () => editor.setSelectedBox(feature.id) : null,
      trailing: PopupMenuButton<_RegionAction>(
        tooltip: 'Acciones de la región',
        enabled: ctrl.canManageFeatures,
        itemBuilder: (_) => [
          if (feature.samplesConfigured)
            const PopupMenuItem(
              value: _RegionAction.samples,
              child: Text('Configurar muestras'),
            ),
          if (canConfigure)
            const PopupMenuItem(
              value: _RegionAction.configure,
              child: Text('Configurar herramienta'),
            ),
          PopupMenuItem(
            value: _RegionAction.editTag,
            enabled: ctrl.canEditFeatures,
            child: const Text('Editar etiqueta'),
          ),
          const PopupMenuItem(
            value: _RegionAction.delete,
            child: Text('Eliminar región'),
          ),
        ],
        onSelected: (action) async {
          switch (action) {
            case _RegionAction.samples:
              final result = await ctrl.openSamples(feature.id);
              if (result case AppError(:final failure) when context.mounted) {
                locator<ToastService>().error(failure.message);
              }
            case _RegionAction.configure:
              showDialog<bool>(
                context: context,
                builder: (_) =>
                    FeatureConfigDialog(feature: feature, controller: ctrl),
              );
            case _RegionAction.editTag:
              _editTag(context, ctrl, feature);
            case _RegionAction.delete:
              onDelete(feature);
          }
        },
      ),
    );
  }

  Future<void> _editTag(
    BuildContext context,
    ConfigMachineCtrl ctrl,
    InspectionFeature feature,
  ) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => NameDialog(
        title: 'Editar etiqueta',
        field: 'Nombre (opcional)',
        action: 'Guardar etiqueta',
        icon: Icons.label_outline,
        initialValue: feature.tag ?? '',
        validator: (_) => null,
      ),
    );
    if (!context.mounted || name == null) return;
    final result = await ctrl.updateTag(feature.id, name.isEmpty ? null : name);
    if (result case AppError(:final failure) when context.mounted) {
      locator<ToastService>().error(failure.message);
    }
  }
}
