import 'dart:async';

import 'package:bbox_editor/bbox_editor.dart';
import 'package:bbox_editor/exports.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:issel_code_widgets/issel_core.dart';
import 'package:provider/provider.dart';

import '../../../../commons/dialogs/confirm_dialog.dart';
import '../../../../commons/widgets/vision_content.dart';
import '../../../../core/app/vision_desktop_shell.dart';
import '../../../../core/app/vision_platform.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/server_api.dart';
import '../../../../core/services/toast_service.dart';
import '../../../../inject_container.dart';
import '../../../workspace/domain/entities/config_entity.dart';
import '../../../workspace/presentation/widgets/workspace_scaffold.dart';
import '../../domain/entities/inspection_feature.dart';
import '../../domain/repositories/master_image_repository.dart';
import '../controllers/config_machine_ctrl.dart';
import '../dialogs/add_new_tool_dialog.dart';
import '../pages/tools_page.dart';
import 'feature_samples_view.dart';

class InspectionToolsView extends StatefulWidget {
  const InspectionToolsView._();

  static Widget init(ConfigEntity config) => ChangeNotifierProvider(
    create: (_) =>
        ConfigMachineCtrl(
            database: config,
            masterImages: locator(),
            featureRepository: locator(),
            machineIo: locator(),
          )
          ..loadMasterImage()
          ..loadFeatures(),
    child: const InspectionToolsView._(),
  );

  @override
  State<InspectionToolsView> createState() => _InspectionToolsViewState();
}

class _InspectionToolsViewState extends State<InspectionToolsView> {
  static const _viewInset = 20.0;
  static const _captureButtonHeight = 48.0;
  static const _columnGap = 16.0;

  final _lockOrientation =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  VoidCallback? _unregisterCaptionAction;
  late final StreamSubscription<BBoxEvent> _boxEvents;
  late final ValueListenable<bool>? _serverUnavailable;
  bool _preparingCapture = false;
  Offset? _editorPointerUp;

  @override
  void initState() {
    super.initState();
    final ctrl = context.read<ConfigMachineCtrl>();
    _serverUnavailable = context.read<ServerApi?>()?.unavailable;
    _serverUnavailable?.addListener(_reloadFailedReads);
    _boxEvents = ctrl.bBoxEditorController.events.listen((event) {
      if (mounted) _handleBoxCommit(ctrl, event);
    });
    if (_lockOrientation) {
      unawaited(
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]),
      );
    }
  }

  void _reloadFailedReads() {
    if (_serverUnavailable?.value != false ||
        ModalRoute.of(context)?.isActive == false) {
      return;
    }
    final ctrl = context.read<ConfigMachineCtrl>();
    if (ctrl.loadFailure != null) unawaited(ctrl.loadMasterImage());
    if (ctrl.featuresFailure != null) unawaited(ctrl.loadFeatures());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!usesVisionDesktopShell || _unregisterCaptionAction != null) return;
    final ctrl = context.read<ConfigMachineCtrl>();
    _unregisterCaptionAction = VisionDesktopShell.registerCaptionAction(
      context,
      (captionContext, enabled) {
        if (MediaQuery.orientationOf(captionContext) != Orientation.landscape) {
          return null;
        }
        return ListenableBuilder(
          listenable: ctrl,
          builder: (context, _) {
            if (ctrl.sampleFeatureId != null) return const SizedBox.shrink();
            if (MediaQuery.sizeOf(context).width < 480) {
              return IsselCaptionButton(
                tooltip: _captureLabel(ctrl),
                icon: const Icon(Icons.photo_camera_outlined),
                onPressed: enabled && ctrl.canCapture
                    ? () => _capture(ctrl)
                    : null,
              );
            }
            return Padding(
              padding: const EdgeInsetsDirectional.only(end: _viewInset),
              child: _captureButton(ctrl, height: 28, enabled: enabled),
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _serverUnavailable?.removeListener(_reloadFailedReads);
    unawaited(_boxEvents.cancel());
    _unregisterCaptionAction?.call();
    if (_lockOrientation) {
      unawaited(SystemChrome.setPreferredOrientations([]));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<ConfigMachineCtrl>();
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final showDrawer = !usesVisionDesktopShell;
    final sampleFeatureId = ctrl.sampleFeatureId;
    final captureInView =
        landscape &&
        sampleFeatureId == null &&
        _unregisterCaptionAction == null;
    return WorkspaceScaffold(
      destination: VisionDestination.inspectionTools,
      showAppBar: false,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final contentWidth = constraints.maxWidth - 2 * _viewInset;
            final sidebarWidth = (contentWidth * .30).clamp(180.0, 320.0);
            return Stack(
              fit: StackFit.expand,
              children: [
                Padding(
                  padding: const EdgeInsets.all(_viewInset),
                  child: !landscape
                      ? const Center(
                          child: Text(
                            'Gira la pantalla para usar las herramientas de inspección.',
                            textAlign: TextAlign.center,
                          ),
                        )
                      : sampleFeatureId != null
                      ? FeatureSamplesView(
                          key: ValueKey(sampleFeatureId),
                          featureId: sampleFeatureId,
                          controller: ctrl,
                          sidebarWidth: sidebarWidth,
                          columnGap: _columnGap,
                        )
                      : Row(
                          spacing: _columnGap,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: Center(
                                child: AspectRatio(
                                  aspectRatio: 16 / 9,
                                  child: _imagePanel(ctrl),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: sidebarWidth,
                              child: VisionSurface(
                                padding: EdgeInsets.zero,
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.all(16),
                                  child: _controls(ctrl),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
                if (showDrawer || captureInView)
                  PositionedDirectional(
                    top: _viewInset,
                    start: _viewInset,
                    end: captureInView
                        ? _viewInset + sidebarWidth + _columnGap
                        : _viewInset,
                    child: Row(
                      children: [
                        if (showDrawer) const DrawerButton(),
                        if (captureInView)
                          Expanded(
                            child: Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: _captureButton(
                                ctrl,
                                height: _captureButtonHeight,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _imagePanel(ConfigMachineCtrl ctrl) {
    final image = ctrl.image;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surface,
        child: switch (image) {
          final frame? when _preparingCapture => Image.memory(
            frame.bytes,
            fit: BoxFit.contain,
          ),
          final frame? => _masterImage(ctrl, frame),
          _ when ctrl.loading || ctrl.capturing => Center(
            child: IsselCircularProgressIndicator(),
          ),
          _ => Center(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                ctrl.loadFailure?.message ??
                    'Captura una imagen para definir las regiones de inspección.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        },
      ),
    );
  }

  Widget _masterImage(ConfigMachineCtrl ctrl, MasterImage image) => Center(
    child: AspectRatio(
      aspectRatio: image.width / image.height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          if (ctrl.editorSize != size) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && identical(ctrl.image?.bytes, image.bytes)) {
                ctrl.setEditorSize(size);
              }
            });
          }
          return CustomPaint(
            foregroundPainter: _RoiRepaint(ctrl.bBoxEditorController.boxes),
            // Keep the overlay attached while the editor updates its image source.
            child: Listener(
              onPointerDown: (_) => _editorPointerUp = null,
              onPointerUp: (event) => _editorPointerUp = event.position,
              onPointerCancel: (_) => _editorPointerUp = null,
              child: BBoxEditor(
                controller: ctrl.bBoxEditorController,
                logs: false,
                image: MemoryImage(image.bytes),
                sourceResolution: Size(
                  image.width.toDouble(),
                  image.height.toDouble(),
                ),
                controlsConfig: const BBoxEditorControlsConfig(
                  showRotateControl: false,
                  interactionMode: BBoxInteractionMode.selectBeforeEdit,
                ),
                onCommitBox: (event) {
                  if (event case BoxSelected(
                    origin: CommitOrigin.overlay,
                    box: final box?,
                  )) {
                    // The overlay handles the tap before this Listener sees
                    // the pointer-up event.
                    scheduleMicrotask(() {
                      final position = _editorPointerUp;
                      _editorPointerUp = null;
                      if (context.mounted && position != null) {
                        _selectNestedBox(
                          context,
                          ctrl.bBoxEditorController,
                          box,
                          position,
                        );
                      }
                    });
                  }
                },
              ),
            ),
          );
        },
      ),
    ),
  );

  void _selectNestedBox(
    BuildContext context,
    BBoxEditorController editor,
    BBoxEntity selected,
    Offset globalPosition,
  ) {
    if (editor.selectedBox?.id != selected.id ||
        editor.boxes.value.length < 2) {
      return;
    }
    // The overlay's render box converts through the editor's pan and zoom.
    RenderBox? overlay;
    void findOverlay(Element element) {
      if (overlay != null) return;
      if (element.widget is BBoxOverlay) {
        if (element.findRenderObject() case final RenderBox box) overlay = box;
      } else {
        element.visitChildren(findOverlay);
      }
    }

    context.visitChildElements(findOverlay);
    final position = overlay?.globalToLocal(globalPosition);
    if (position == null || !selected.contains(position)) return;

    BBoxEntity? inner;
    var area = selected.w * selected.h;
    for (final box in editor.boxes.value) {
      final boxArea = box.w * box.h;
      if (boxArea < area &&
          box.contains(position) &&
          box.corners.every(selected.contains)) {
        inner = box;
        area = boxArea;
      }
    }
    if (inner != null) unawaited(editor.setSelectedBox(inner.id));
  }

  Widget _captureButton(
    ConfigMachineCtrl ctrl, {
    required double height,
    bool enabled = true,
  }) => IsselButton(
    text: _captureLabel(ctrl),
    width: 192,
    height: height,
    onTap: enabled && ctrl.canCapture ? () => _capture(ctrl) : null,
  );

  String _captureLabel(ConfigMachineCtrl ctrl) => ctrl.capturing
      ? 'Capturando…'
      : ctrl.image == null
      ? 'Capturar imagen'
      : 'Capturar de nuevo';

  Widget _controls(ConfigMachineCtrl ctrl) => Column(
    spacing: 12,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (ctrl.loadFailure != null)
        TextButton(
          onPressed: ctrl.canCapture ? ctrl.loadMasterImage : null,
          child: const Text('Volver a consultar la imagen'),
        ),
      ToolsPage(onDelete: (feature) => _deleteFeature(ctrl, feature)),
    ],
  );

  void _handleBoxCommit(ConfigMachineCtrl ctrl, BBoxEvent event) {
    if (event.origin != CommitOrigin.overlay) return;
    switch (event) {
      case BoxCreated(:final box):
        unawaited(_createFeature(ctrl, box));
      case BoxUpdated(:final box):
        unawaited(_reportFailure(ctrl.updateRegion(box)));
      case BoxDeleted(:final id):
        ctrl.restoreEditor(selectedId: id);
        if (ctrl.featureById(id) case final feature?
            when ctrl.canEditFeatures) {
          unawaited(_deleteFeature(ctrl, feature));
        }
      case BoxSelected() || BoxesCleared():
        break;
    }
  }

  Future<void> _createFeature(ConfigMachineCtrl ctrl, BBoxEntity box) async {
    final toast = locator<ToastService>();
    if (ctrl.startDraft(box) case AppError(:final failure)) {
      toast.error(failure.message);
      return;
    }
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) => AddNewToolDialog(
          onSave: ctrl.saveDraft,
          hasPositionAdjustment: ctrl.hasPositionAdjustment,
        ),
      );
      if (mounted && saved == true) toast.success('Región guardada');
    } finally {
      ctrl.discardDraft();
    }
  }

  Future<void> _deleteFeature(
    ConfigMachineCtrl ctrl,
    InspectionFeature feature,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const ConfirmDialog(
        title: 'Eliminar región',
        message: 'Se eliminarán la región y sus muestras asociadas.',
        icon: Icons.delete_outline,
        confirmText: 'Eliminar',
        destructive: true,
      ),
    );
    if (confirmed != true || !mounted) return;
    await _reportFailure(ctrl.deleteFeature(feature.id));
  }

  Future<void> _reportFailure<T>(Future<AppResult<T>> operation) async {
    final result = await operation;
    if (result case AppError(:final failure) when mounted) {
      locator<ToastService>().error(failure.message);
    }
  }

  Future<void> _capture(ConfigMachineCtrl ctrl) async {
    if (_preparingCapture) return;
    if (ctrl.image != null) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => const ConfirmDialog(
          title: 'Capturar de nuevo',
          message: '¿Quieres reemplazar la imagen maestra actual?',
          icon: Icons.photo_camera_outlined,
        ),
      );
      if (confirmed != true || !mounted) return;
      // The overlay detaches its callbacks on dispose. Finish that frame before
      // attaching a new overlay to the same controller.
      setState(() => _preparingCapture = true);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    final AppResult<MasterImage> result;
    try {
      result = await ctrl.captureMasterImage();
    } finally {
      if (mounted && _preparingCapture) {
        setState(() => _preparingCapture = false);
      }
    }
    if (!mounted) return;
    final toast = locator<ToastService>();
    result.fold(
      onSuccess: (_) => toast.success('Imagen capturada'),
      onError: (failure) => toast.error(failure.message),
    );
  }
}

// The editor's painter compares its mutable box list by identity. Listen to
// committed changes here so the canvas is repainted even when that list is reused.
class _RoiRepaint extends CustomPainter {
  _RoiRepaint(this.boxes) : super(repaint: boxes);

  final Listenable boxes;

  @override
  void paint(Canvas canvas, Size size) {}

  @override
  bool shouldRepaint(covariant _RoiRepaint oldDelegate) =>
      oldDelegate.boxes != boxes;
}
