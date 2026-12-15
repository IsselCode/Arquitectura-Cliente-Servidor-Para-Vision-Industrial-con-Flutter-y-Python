import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';
import 'package:issel_code_widgets/issel_core.dart';
import 'package:provider/provider.dart';

import '../../../../commons/dialogs/confirm_dialog.dart';
import '../../../../commons/dialogs/vision_dialog.dart';
import '../../../../commons/widgets/vision_content.dart';
import '../../../../core/services/server_api.dart';
import '../../../../core/services/toast_service.dart';
import '../../../../inject_container.dart';
import '../../domain/entities/inspection_feature.dart';
import '../controllers/config_machine_ctrl.dart';
import 'feature_training_panel.dart';

class FeatureSamplesView extends StatefulWidget {
  const FeatureSamplesView({
    super.key,
    required this.featureId,
    required this.controller,
    required this.sidebarWidth,
    required this.columnGap,
  });

  final int featureId;
  final ConfigMachineCtrl controller;
  final double sidebarWidth;
  final double columnGap;

  @override
  State<FeatureSamplesView> createState() => _FeatureSamplesViewState();
}

class _FeatureSamplesViewState extends State<FeatureSamplesView> {
  late var _preview = widget.controller.previewFrames();
  List<InspectionSample> _samples = const [];
  final _images = <String, Uint8List>{};
  final _labels = <String>{};
  final _sampleLabels = <String, String>{};
  String? _selectedLabel;
  bool _deleting = false;
  bool _loading = true;
  int _sampleListRequest = 0;
  String? _listError;
  ValueListenable<bool>? _serverUnavailable;

  @override
  void initState() {
    super.initState();
    _serverUnavailable = context.read<ServerApi?>()?.unavailable;
    _serverUnavailable?.addListener(_connectionChanged);
    _loadSamples();
  }

  void _connectionChanged() {
    if (_serverUnavailable?.value == false &&
        ModalRoute.of(context)?.isActive != false) {
      setState(() => _preview = widget.controller.previewFrames());
      unawaited(_loadSamples());
    }
  }

  @override
  void dispose() {
    _serverUnavailable?.removeListener(_connectionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final feature = ctrl.featureById(widget.featureId);
    final busy = ctrl.capturingSamples || _deleting;
    return StreamBuilder<InspectionPreviewFrame>(
      stream: _preview,
      builder: (context, snapshot) {
        final connecting = snapshot.connectionState == ConnectionState.waiting;
        final frame = connecting ? null : snapshot.data;
        final roi = feature?.region;
        final fits =
            frame != null &&
            roi != null &&
            roi.x + roi.w <= frame.width &&
            roi.y + roi.h <= frame.height;
        final canCapture =
            fits &&
            !_loading &&
            !busy &&
            ctrl.canCaptureSamples(widget.featureId);
        return Row(
          spacing: widget.columnGap,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Center(
                child: switch (connecting ? null : snapshot.error) {
                  final Object error => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        error is AppException
                            ? error.message
                            : 'No se pudo mostrar la cámara.',
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => setState(
                                () => _preview = ctrl.previewFrames(),
                              ),
                        child: const Text('Reconectar cámara'),
                      ),
                    ],
                  ),
                  _ when frame != null => _SamplePreview(
                    frame: frame,
                    region: fits ? roi : null,
                  ),
                  _ => IsselCircularProgressIndicator(),
                },
              ),
            ),
            SizedBox(
              width: widget.sidebarWidth,
              child: VisionSurface(
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: CustomScrollView(
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.all(16),
                            sliver: SliverToBoxAdapter(
                              child: _controls(
                                feature,
                                busy: busy,
                                canCapture: canCapture,
                                roiOutsideFrame:
                                    frame != null && roi != null && !fits,
                              ),
                            ),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            sliver: SliverGrid.builder(
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    mainAxisSpacing: 8,
                                    crossAxisSpacing: 8,
                                    mainAxisExtent: 100,
                                  ),
                              itemCount: _samples.length,
                              findChildIndexCallback: (key) {
                                final index = _samples.indexWhere(
                                  (sample) =>
                                      sample.id ==
                                      (key as ValueKey<String>).value,
                                );
                                return index < 0 ? null : index;
                              },
                              itemBuilder: (context, index) {
                                final sample = _samples[index];
                                final label = _displayLabel(
                                  feature,
                                  sample.label,
                                );
                                return _SampleTile(
                                  key: ValueKey(sample.id),
                                  label: label,
                                  imageBytes: sample.imageBytes,
                                  onOpen: busy || _loading
                                      ? null
                                      : (bytes) =>
                                            _showSample(sample, label, bytes),
                                  loadImage: () => ctrl.loadSampleImage(
                                    widget.featureId,
                                    sample.id,
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (feature != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        child: FeatureTrainingPanel(
                          repository: ctrl.featureRepository,
                          workspace: ctrl.database.filename,
                          feature: feature,
                          labels: _sampleLabels.values.toSet(),
                          samplesBusy:
                              busy ||
                              ctrl.loadingFeatures ||
                              _loading ||
                              _listError != null,
                          refreshFeature: _refreshTrainingData,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _controls(
    InspectionFeature? feature, {
    required bool busy,
    required bool canCapture,
    required bool roiOutsideFrame,
  }) {
    final ctrl = widget.controller;
    final theme = Theme.of(context);
    final tag = feature?.tag?.trim();
    final labels = feature?.type.takesLabeledSamples == true
        ? const ['1', '0']
        : (_labels.toList()..sort());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 8,
          children: [
            IconButton(
              tooltip: 'Volver a regiones',
              onPressed: busy ? null : _closeSamples,
              icon: const Icon(Icons.arrow_back),
            ),
            if (feature != null)
              Flexible(
                child: Text(
                  tag == null || tag.isEmpty ? feature.type.label : tag,
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.end,
                ),
              ),
          ],
        ),
        if (feature?.type.takesLabeledSamples ?? false)
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: IsselButton(
                  text: 'OK',
                  height: 44,
                  onTap: canCapture ? () => _capture(SampleLabel.ok) : null,
                ),
              ),
              Expanded(
                child: IsselButton(
                  text: 'NG',
                  height: 44,
                  onTap: canCapture ? () => _capture(SampleLabel.ng) : null,
                ),
              ),
            ],
          )
        else if (feature?.expectedSampleText case final text?)
          Row(
            children: [
              Expanded(child: Text('Texto esperado: $text')),
              IconButton.filled(
                tooltip: 'Capturar caracteres',
                onPressed: canCapture ? () => _capture() : null,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        if (ctrl.capturingSamples)
          Semantics(
            liveRegion: true,
            child: const Text('Mantén la pieza estable mientras se captura.'),
          ),
        if (roiOutsideFrame)
          const Text('La región queda fuera de la vista previa.'),
        if (ctrl.featuresFailure case final failure?) ...[
          Text(failure.message),
          TextButton(
            onPressed: ctrl.loadFeatures,
            child: const Text('Actualizar regiones'),
          ),
        ] else if (!ctrl.loadingFeatures && feature == null)
          const Text('La región ya no está disponible.')
        else if (!ctrl.loadingFeatures &&
            !(feature?.samplesConfigured ?? false))
          const Text('Guarda la configuración de la región para capturar.'),
        if (labels.isNotEmpty)
          Wrap(
            spacing: 8,
            children: [
              for (final label in [null, ...labels])
                ChoiceChip(
                  label: Text(
                    label == null ? 'Todas' : _displayLabel(feature, label),
                  ),
                  selected: _selectedLabel == label,
                  onSelected: busy || _loading
                      ? null
                      : (selected) {
                          if (!selected) return;
                          _selectedLabel = label;
                          _samples = const [];
                          _loadSamples();
                        },
                ),
            ],
          ),
        if (_loading)
          const LinearProgressIndicator()
        else if (_listError case final error?) ...[
          Text(error, style: TextStyle(color: theme.colorScheme.error)),
          TextButton(
            onPressed: busy ? null : _loadSamples,
            child: const Text('Reintentar cargar muestras'),
          ),
        ] else if (_samples.isEmpty)
          Text(
            _selectedLabel == null
                ? 'Aún no hay muestras guardadas.'
                : 'No hay muestras con la etiqueta seleccionada.',
          ),
      ],
    );
  }

  String _displayLabel(InspectionFeature? feature, String label) =>
      feature?.type.takesLabeledSamples == true
      ? (label == '1' ? 'OK' : 'NG')
      : label;

  Future<void> _loadSamples({bool refreshAll = false}) async {
    final request = ++_sampleListRequest;
    setState(() {
      _loading = true;
      _listError = null;
    });
    final result = await widget.controller.listSamples(
      widget.featureId,
      labels: refreshAll ? const [] : [?_selectedLabel],
    );
    if (!mounted || request != _sampleListRequest) return;
    setState(() {
      _loading = false;
      switch (result) {
        case AppSuccess(:final value):
          _sampleLabels.removeWhere(
            (_, label) =>
                refreshAll || _selectedLabel == null || label == _selectedLabel,
          );
          _labels.addAll(value.map((sample) => sample.label));
          for (final sample in value) {
            _sampleLabels[sample.id] = sample.label;
          }
          _samples = [
            for (final sample in value)
              if (_selectedLabel == null || sample.label == _selectedLabel)
                (
                  id: sample.id,
                  label: sample.label,
                  imageBytes: sample.imageBytes ?? _images[sample.id],
                ),
          ];
        case AppError(:final failure):
          _listError = failure.message;
      }
    });
  }

  Future<void> _refreshTrainingData() async {
    await widget.controller.loadFeatures();
    if (!mounted || widget.controller.featureById(widget.featureId) == null) {
      return;
    }
    await _loadSamples(refreshAll: true);
  }

  Future<void> _closeSamples() async {
    final ctrl = widget.controller;
    final result = await ctrl.closeSamples();
    if (result case AppError(:final failure) when !ctrl.isDisposed) {
      locator<ToastService>().error(failure.message);
    }
  }

  Future<void> _capture([SampleLabel? label]) async {
    final result = await widget.controller.captureSamples(
      widget.featureId,
      label: label,
    );
    if (!mounted) return;
    final toast = locator<ToastService>();
    switch (result) {
      case AppSuccess(:final value):
        setState(() {
          for (final sample in value.samples) {
            _sampleLabels[sample.id] = sample.label;
            _labels.add(sample.label);
            if (sample.imageBytes case final bytes?) _images[sample.id] = bytes;
          }
          final ids = value.samples.map((sample) => sample.id).toSet();
          _samples = [
            for (final sample in value.samples.reversed)
              if (_selectedLabel == null || _selectedLabel == sample.label)
                sample,
            ..._samples.where((sample) => !ids.contains(sample.id)),
          ];
        });
        final count = value.samples.length;
        toast.success(
          count == 1 ? '1 muestra guardada.' : '$count muestras guardadas.',
        );
      case AppError(:final failure):
        toast.error(failure.message);
        if (failure.code == 'sample_capture_unconfirmed') {
          await _loadSamples(refreshAll: true);
        }
    }
  }

  Future<void> _showSample(
    InspectionSample sample,
    String label,
    Uint8List bytes,
  ) async {
    final ctrl = widget.controller;
    final confirmed = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar muestra',
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      transitionBuilder: (context, animation, _, child) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween(
            begin: 0.86,
            end: 1.0,
          ).animate(animation.drive(CurveTween(curve: Curves.easeOutCubic))),
          child: child,
        ),
      ),
      pageBuilder: (dialogContext, _, _) => _SampleDetail(
        label: label,
        bytes: bytes,
        onDelete: () async {
          final shouldDelete = await showDialog<bool>(
            context: dialogContext,
            builder: (_) => ConfirmDialog(
              title: 'Eliminar muestra',
              message: 'Se eliminará la muestra «$label» y su imagen.',
              icon: Icons.delete_outline,
              confirmText: 'Eliminar',
              destructive: true,
            ),
          );
          if (dialogContext.mounted && shouldDelete == true) {
            Navigator.of(dialogContext).pop(true);
          }
        },
      ),
    );
    if (!mounted ||
        confirmed != true ||
        _deleting ||
        _loading ||
        ctrl.capturingSamples) {
      return;
    }
    setState(() => _deleting = true);
    final result = await ctrl.deleteSample(widget.featureId, sample.id);
    if (!mounted) return;
    final toast = locator<ToastService>();
    switch (result) {
      case AppSuccess():
        setState(() {
          _deleting = false;
          _samples = _samples.where((item) => item.id != sample.id).toList();
          _images.remove(sample.id);
          _sampleLabels.remove(sample.id);
        });
        toast.success('Muestra eliminada.');
      case AppError(:final failure):
        setState(() {
          _deleting = false;
          if (failure.code == 'not_found') {
            _images.remove(sample.id);
            _sampleLabels.remove(sample.id);
          }
        });
        toast.error(failure.message);
        if (const {
          'not_found',
          'connection_error',
          'request_timeout',
          'invalid_response',
        }.contains(failure.code)) {
          await _loadSamples();
        }
    }
  }
}

class _SampleTile extends StatefulWidget {
  const _SampleTile({
    super.key,
    required this.label,
    required this.imageBytes,
    required this.loadImage,
    required this.onOpen,
  });

  final String label;
  final Uint8List? imageBytes;
  final Future<AppResult<Uint8List>> Function() loadImage;
  final ValueChanged<Uint8List>? onOpen;

  @override
  State<_SampleTile> createState() => _SampleTileState();
}

class _SampleTileState extends State<_SampleTile> {
  late var _image = widget.loadImage();

  @override
  Widget build(BuildContext context) {
    final bytes = widget.imageBytes;
    if (bytes != null) return _thumbnail(bytes);
    return FutureBuilder<AppResult<Uint8List>>(
      future: _image,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _tile(Center(child: IsselCircularProgressIndicator()));
        }
        return switch (snapshot.data) {
          AppSuccess(:final value) => _thumbnail(value),
          AppError(:final failure) => _tile(
            Center(
              child: IconButton(
                tooltip: '${failure.message} Reintentar imagen',
                onPressed: () => setState(() => _image = widget.loadImage()),
                icon: const Icon(Icons.refresh),
              ),
            ),
          ),
          _ => _tile(const Icon(Icons.broken_image_outlined)),
        };
      },
    );
  }

  Widget _tile(Widget image, {VoidCallback? onTap}) => Material(
    color: Theme.of(context).colorScheme.surfaceContainer,
    borderRadius: BorderRadius.circular(10),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: image),
          Padding(
            padding: const EdgeInsets.all(4),
            child: Text(widget.label, textAlign: TextAlign.center),
          ),
        ],
      ),
    ),
  );

  Widget _thumbnail(Uint8List bytes) => _tile(
    Image.memory(
      bytes,
      fit: BoxFit.contain,
      cacheWidth: 240,
      semanticLabel: 'Muestra ${widget.label}',
      errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
    ),
    onTap: widget.onOpen == null ? null : () => widget.onOpen!(bytes),
  );
}

class _SampleDetail extends StatelessWidget {
  const _SampleDetail({
    required this.label,
    required this.bytes,
    required this.onDelete,
  });

  final String label;
  final Uint8List bytes;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final imageHeight = (MediaQuery.sizeOf(context).height * 0.42)
        .clamp(0.0, 320.0)
        .toDouble();
    return SafeArea(
      child: VisionDialog(
        title: 'Muestra $label',
        badge: const Icon(Icons.image_outlined),
        actionText: 'Eliminar',
        cancelText: 'Cerrar',
        destructive: true,
        onAction: onDelete,
        onCancel: () => Navigator.of(context).pop(),
        content: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: ColoredBox(
            color: colors.surfaceContainer,
            child: SizedBox(
              height: imageHeight,
              child: Image.memory(
                bytes,
                fit: BoxFit.contain,
                semanticLabel: 'Muestra ampliada $label',
                errorBuilder: (_, _, _) =>
                    const Center(child: Icon(Icons.broken_image_outlined)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SamplePreview extends StatelessWidget {
  const _SamplePreview({required this.frame, required this.region});

  final InspectionPreviewFrame frame;
  final InspectionRegion? region;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: AspectRatio(
        aspectRatio: frame.width / frame.height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final scale = constraints.maxWidth / frame.width;
            return Stack(
              fit: StackFit.expand,
              children: [
                Image.memory(
                  frame.bytes,
                  semanticLabel: 'Vista previa de la cámara',
                  cacheWidth:
                      (constraints.maxWidth *
                              MediaQuery.devicePixelRatioOf(context))
                          .ceil(),
                  fit: BoxFit.fill,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) =>
                      const Center(child: Text('Imagen de cámara no válida.')),
                ),
                if (region case final roi?)
                  Positioned(
                    left: roi.x * scale,
                    top: roi.y * scale,
                    width: roi.w * scale,
                    height: roi.h * scale,
                    child: Semantics(
                      label: 'Región de captura',
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(color: colors.primary, width: 2),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
