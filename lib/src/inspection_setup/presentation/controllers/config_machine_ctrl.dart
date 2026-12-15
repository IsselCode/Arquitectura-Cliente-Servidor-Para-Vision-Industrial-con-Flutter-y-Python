import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';
import 'dart:ui';

import 'package:bbox_editor/exports.dart';
import 'package:issel_code_widgets/issel_app.dart';
import 'package:issel_code_widgets/issel_core.dart';

import '../../../workspace/domain/entities/config_entity.dart';
import '../../domain/entities/inspection_feature.dart';
import '../../domain/repositories/inspection_features_repository.dart';
import '../../domain/repositories/machine_io_repository.dart';
import '../../domain/repositories/master_image_repository.dart';

class ConfigMachineCtrl extends IsselController {
  ConfigMachineCtrl({
    required this.masterImages,
    required this.featureRepository,
    required this.machineIo,
    required this.database,
  });

  static const _editorUnavailable = AppFailure(
    message: 'Las regiones aún no están disponibles para editar.',
  );
  static const _invalidRegion = AppFailure(
    message: 'La región debe quedar dentro de la imagen maestra.',
  );

  final MasterImageRepository masterImages;
  final InspectionFeaturesRepository featureRepository;
  final MachineIoRepository machineIo;
  final ConfigEntity database;
  final bBoxEditorController = BBoxEditorController();
  final _features = SplayTreeMap<int, InspectionFeature>();
  bool _capturing = false;
  bool _loading = false;
  bool _loadingFeatures = false;
  bool _featuresLoaded = false;
  bool _savingFeature = false;
  bool _capturingSamples = false;
  bool _openingSamples = false;
  bool _closingSamples = false;
  int? _sampleFeatureId;
  MasterImage? _image;
  Size? _editorSize;
  ({int id, InspectionRegion region})? _draft;
  AppFailure? _loadFailure;
  AppFailure? _featuresFailure;

  bool get capturing => _capturing;
  bool get imageReady => _editorSize != null;
  bool get loading => _loading;
  bool get loadingFeatures => _loadingFeatures;
  bool get savingFeature => _savingFeature;
  bool get capturingSamples => _capturingSamples;
  int? get sampleFeatureId => _sampleFeatureId;
  MasterImage? get image => _image;
  Size? get editorSize => _editorSize;
  Iterable<InspectionFeature> get features => _features.values;
  bool get hasPositionAdjustment => features.any(
    (feature) => feature.type == InspectionToolType.positionAdjustment,
  );
  AppFailure? get loadFailure => _loadFailure;
  AppFailure? get featuresFailure => _featuresFailure;

  bool get canCapture =>
      !isDisposed &&
      !_loading &&
      !_capturing &&
      !_savingFeature &&
      !_capturingSamples &&
      !_openingSamples &&
      !_closingSamples &&
      _draft == null;
  bool get canManageFeatures =>
      canCapture &&
      _featuresLoaded &&
      !_loadingFeatures &&
      _featuresFailure == null;
  bool get canEditFeatures => canManageFeatures && imageReady;

  String get _workspace => database.filename;

  @override
  void notifyIfActive() {
    if (isDisposed) return;
    bBoxEditorController.setTool(
      canEditFeatures ? BBoxTool.auto : BBoxTool.zoom,
    );
    super.notifyIfActive();
  }

  Future<void> loadMasterImage() async {
    if (!canCapture) return;
    _loading = true;
    _loadFailure = null;
    notifyIfActive();
    try {
      final result = await masterImages.load(_workspace);
      if (isDisposed) return;
      switch (result) {
        case AppSuccess(:final value):
          _replaceImage(value);
        case AppError(:final failure):
          _loadFailure = failure;
      }
    } finally {
      if (!isDisposed) {
        _loading = false;
        notifyIfActive();
      }
    }
  }

  Future<AppResult<MasterImage>> captureMasterImage() async {
    if (!canCapture) {
      return const AppResult.error(
        AppFailure(message: 'Espera a que termine la operación en curso.'),
      );
    }
    _capturing = true;
    notifyIfActive();
    try {
      final result = await masterImages.capture(_workspace);
      if (result case AppSuccess<MasterImage>(:final value) when !isDisposed) {
        _replaceImage(value);
        _loadFailure = null;
      }
      return result;
    } finally {
      if (!isDisposed) {
        _capturing = false;
        notifyIfActive();
      }
    }
  }

  Future<void> loadFeatures() async {
    if (isDisposed ||
        _loadingFeatures ||
        _savingFeature ||
        _capturingSamples ||
        _draft != null) {
      return;
    }
    _loadingFeatures = true;
    _featuresFailure = null;
    notifyIfActive();
    try {
      final result = await featureRepository.list(_workspace);
      if (isDisposed) return;
      switch (result) {
        case AppSuccess(:final value):
          _features
            ..clear()
            ..addEntries(value.map((feature) => MapEntry(feature.id, feature)));
          _featuresLoaded = true;
          restoreEditor();
        case AppError(:final failure):
          _featuresFailure = failure;
      }
    } finally {
      if (!isDisposed) {
        _loadingFeatures = false;
        notifyIfActive();
      }
    }
  }

  void setEditorSize(Size size) {
    if (isDisposed || _image == null || size.isEmpty || _editorSize == size) {
      return;
    }
    _editorSize = size;
    restoreEditor();
    notifyIfActive();
  }

  InspectionFeature? featureById(int id) => _features[id];

  AppResult<void> startDraft(BBoxEntity box) {
    if (!canEditFeatures) {
      restoreEditor();
      return const AppResult.error(_editorUnavailable);
    }
    final region = _regionFromBox(box);
    if (region == null || _features.containsKey(box.id)) {
      restoreEditor();
      return AppResult.error(
        region == null
            ? _invalidRegion
            : const AppFailure(message: 'Ya existe una región con ese ID.'),
      );
    }
    _draft = (id: box.id, region: region);
    restoreEditor(selectedId: box.id);
    notifyIfActive();
    return const AppResult.success(null);
  }

  Future<AppResult<InspectionFeature>> saveDraft(
    InspectionToolType type,
    String? tag,
  ) async {
    final draft = _draft;
    if (isDisposed || draft == null || _savingFeature) {
      return const AppResult.error(_editorUnavailable);
    }
    if (type == InspectionToolType.positionAdjustment &&
        hasPositionAdjustment) {
      return const AppResult.error(
        AppFailure(message: 'Este workspace ya tiene un ajuste de posición.'),
      );
    }
    return _writeFeature(
      () => featureRepository.create(
        _workspace,
        id: draft.id,
        type: type,
        region: draft.region,
        tag: tag,
      ),
      (feature) {
        _features[feature.id] = feature;
        _draft = null;
      },
    );
  }

  void discardDraft() {
    if (isDisposed || _draft == null || _savingFeature) return;
    _draft = null;
    restoreEditor();
    notifyIfActive();
  }

  Future<AppResult<InspectionFeature>> updateRegion(BBoxEntity box) async {
    final saved = _features[box.id];
    if (!canEditFeatures || saved == null) {
      restoreEditor();
      return const AppResult.error(_editorUnavailable);
    }
    final region = _regionFromBox(box);
    if (region == null) {
      restoreEditor();
      return const AppResult.error(_invalidRegion);
    }
    final previous = saved.region;
    if (region == previous) {
      restoreEditor(selectedId: box.id);
      return AppResult.success(saved);
    }
    return _writeFeature(
      () => featureRepository.update(
        _workspace,
        saved.id,
        x: region.x == previous.x ? null : region.x,
        y: region.y == previous.y ? null : region.y,
        w: region.w == previous.w ? null : region.w,
        h: region.h == previous.h ? null : region.h,
      ),
      (feature) => _features[feature.id] = feature,
    );
  }

  Future<AppResult<InspectionFeature>> updateTag(int id, String? tag) async {
    final saved = _features[id];
    if (!canEditFeatures || saved == null) {
      return const AppResult.error(_editorUnavailable);
    }
    if (saved.tag == tag) return AppResult.success(saved);
    return _writeFeature(
      () => featureRepository.update(_workspace, id, tag: (value: tag)),
      (feature) => _features[feature.id] = feature,
    );
  }

  Future<AppResult<Map<String, Object?>?>> loadFeatureConfig(int id) async {
    if (!canManageFeatures || !_features.containsKey(id)) {
      return const AppResult.error(_editorUnavailable);
    }
    return featureRepository.loadConfig(_workspace, id);
  }

  Future<AppResult<Map<String, Object?>>> saveFeatureConfig(
    int id,
    Map<String, Object?> config,
  ) async {
    final feature = _features[id];
    if (!canManageFeatures || feature == null) {
      return const AppResult.error(_editorUnavailable);
    }
    final payload = switch (feature.type) {
      InspectionToolType.widthHeight => {
        ...config,
        'expected': feature.region.measurement(
          measureHeight: config['measure_height'] == true,
        ),
      },
      InspectionToolType.diameter => {
        'selection': ?config['selection'],
        'tolerance_px': ?config['tolerance_px'],
      },
      _ => config,
    };
    return _writeFeature(
      () => featureRepository.saveConfig(_workspace, id, payload),
      (stored) => _setFeatureConfig(feature, stored),
    );
  }

  Future<AppResult<void>> clearFeatureConfig(int id) async {
    final feature = _features[id];
    if (!canManageFeatures || feature == null) {
      return const AppResult.error(_editorUnavailable);
    }
    return _writeFeature(
      () => featureRepository.clearConfig(_workspace, id),
      (_) => _setFeatureConfig(feature, null),
    );
  }

  void _setFeatureConfig(
    InspectionFeature feature,
    Map<String, Object?>? config,
  ) {
    _features[feature.id] = (
      id: feature.id,
      type: feature.type,
      tag: feature.tag,
      region: feature.region,
      config: config,
    );
  }

  Future<AppResult<void>> deleteFeature(int id) async {
    if (!canManageFeatures || !_features.containsKey(id)) {
      return const AppResult.error(_editorUnavailable);
    }
    final result = await _writeFeature(
      () => featureRepository.delete(_workspace, id),
      (_) => _features.remove(id),
    );
    if (result case AppError(failure: AppFailure(code: 'not_found'))) {
      await loadFeatures();
    }
    return result;
  }

  Stream<InspectionPreviewFrame> previewFrames() =>
      featureRepository.previewFrames();

  Future<AppResult<bool>> openSamples(int id) async {
    if (!canCaptureSamples(id)) {
      return const AppResult.error(_editorUnavailable);
    }
    _openingSamples = true;
    notifyIfActive();
    try {
      final result = await machineIo.setLight(_workspace, true);
      if (isDisposed) {
        await _turnOffSampleLight();
      } else {
        _sampleFeatureId = id;
      }
      if (result case AppSuccess(value: false)) {
        return const AppResult.error(
          AppFailure(message: 'El PLC no confirmó el encendido de la luz.'),
        );
      }
      return result;
    } finally {
      _openingSamples = false;
      notifyIfActive();
    }
  }

  Future<AppResult<void>> closeSamples() async {
    if (isDisposed || _sampleFeatureId == null || _capturingSamples) {
      return const AppResult.error(_editorUnavailable);
    }
    _sampleFeatureId = null;
    _closingSamples = true;
    notifyIfActive();
    try {
      return await _turnOffSampleLight();
    } finally {
      _closingSamples = false;
      notifyIfActive();
    }
  }

  Future<AppResult<void>> _turnOffSampleLight() async {
    return switch (await machineIo.setLight(_workspace, false)) {
      AppSuccess(value: false) => const AppResult.success(null),
      AppSuccess() => const AppResult.error(
        AppFailure(message: 'El PLC no confirmó el apagado de la luz.'),
      ),
      AppError(:final failure) => AppResult.error(failure),
    };
  }

  Future<AppResult<List<InspectionSample>>> listSamples(
    int id, {
    List<String> labels = const [],
  }) => featureRepository.listSamples(_workspace, id, labels: labels);

  Future<AppResult<void>> deleteSample(int id, String sampleId) =>
      featureRepository.deleteSample(_workspace, id, sampleId);

  Future<AppResult<Uint8List>> loadSampleImage(int id, String sampleId) =>
      featureRepository.loadSampleImage(_workspace, id, sampleId);

  bool canCaptureSamples(int id) =>
      canManageFeatures && (_features[id]?.samplesConfigured ?? false);

  Future<AppResult<SampleCapture>> captureSamples(
    int id, {
    SampleLabel? label,
  }) async {
    final feature = _features[id];
    if (feature == null || !canCaptureSamples(id)) {
      return const AppResult.error(
        AppFailure(
          message: 'La región aún no está lista para capturar muestras.',
        ),
      );
    }
    if (feature.type.takesLabeledSamples != (label != null)) {
      return const AppResult.error(
        AppFailure(message: 'Selecciona una etiqueta válida para la muestra.'),
      );
    }
    _capturingSamples = true;
    notifyIfActive();
    final AppResult<SampleCapture> result;
    try {
      result = await featureRepository.captureSamples(
        _workspace,
        id,
        label: label,
      );
    } finally {
      _capturingSamples = false;
      if (!isDisposed) notifyIfActive();
    }
    if (result case AppError(:final failure)
        when const {
          'feature_not_configured',
          'conflict_error',
          'not_found',
        }.contains(failure.code)) {
      await loadFeatures();
    }
    return result;
  }

  Future<AppResult<T>> _writeFeature<T>(
    Future<AppResult<T>> Function() request,
    void Function(T) apply,
  ) async {
    _savingFeature = true;
    notifyIfActive();
    try {
      final result = await request();
      if (result case AppSuccess<T>(:final value) when !isDisposed) {
        apply(value);
      }
      return result;
    } finally {
      if (!isDisposed) {
        _savingFeature = false;
        restoreEditor();
        notifyIfActive();
      }
    }
  }

  void restoreEditor({int? selectedId}) {
    if (isDisposed || !imageReady) return;
    final mapper = _mapper;
    final selection = selectedId ?? bBoxEditorController.selectedBox?.id;
    bBoxEditorController.setInitialBoxes([
      for (final feature in features)
        if (_fitsImage(feature.region))
          _boxFromRegion(
            feature.id,
            feature.region,
            mapper,
            tag: switch (feature.tag?.trim()) {
              final tag? when tag.isNotEmpty => tag,
              _ => feature.type.label,
            },
          ),
      if (_draft case final draft?)
        _boxFromRegion(draft.id, draft.region, mapper),
    ]);
    if (selection != null) {
      unawaited(bBoxEditorController.setSelectedBox(selection));
    }
  }

  void _replaceImage(MasterImage? image) {
    _image = image;
    _editorSize = null;
    bBoxEditorController.setInitialBoxes(const []);
  }

  FitCoverMapper get _mapper => FitCoverMapper(
    _editorSize!,
    Size(_image!.width.toDouble(), _image!.height.toDouble()),
  );

  bool _fitsImage(InspectionRegion region) =>
      region.x >= 0 &&
      region.y >= 0 &&
      region.w > 0 &&
      region.h > 0 &&
      region.x <= _image!.width - region.w &&
      region.y <= _image!.height - region.h;

  InspectionRegion? _regionFromBox(BBoxEntity box) {
    box.setFrameCoords(_mapper);
    final left = box.frame.absoluteX!;
    final top = box.frame.absoluteY!;
    final x = left.round();
    final y = top.round();
    final region = (
      x: x,
      y: y,
      w: (left + box.wF).round() - x,
      h: (top + box.hF).round() - y,
    );
    return _fitsImage(region) ? region : null;
  }

  BBoxEntity _boxFromRegion(
    int id,
    InspectionRegion region,
    FitCoverMapper mapper, {
    String? tag,
  }) {
    final center = Offset(region.x + region.w / 2, region.y + region.h / 2);
    return BBoxEntity(
      id: id,
      center: mapper.pFrameToView(center),
      w: mapper.lenFrameToView(region.w.toDouble()),
      h: mapper.lenFrameToView(region.h.toDouble()),
      tag: tag,
    )..setFrameCoords(mapper);
  }

  @override
  void dispose() {
    if (_sampleFeatureId != null) {
      unawaited(_turnOffSampleLight());
    }
    bBoxEditorController.dispose();
    super.dispose();
  }
}
