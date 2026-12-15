import 'dart:typed_data';

import 'package:issel_code_widgets/issel_core.dart';

import '../entities/inspection_feature.dart';
import '../entities/feature_training.dart';

abstract interface class InspectionFeaturesRepository {
  Future<AppResult<String>> startTraining(String workspace, int id);

  Future<AppResult<FeatureTraining>> loadTraining(
    String workspace,
    int id, {
    String? trainingId,
  });

  Future<AppResult<List<InspectionFeature>>> list(String workspace);

  Future<AppResult<InspectionFeature>> getById(String workspace, int id);

  Future<AppResult<InspectionFeature>> create(
    String workspace, {
    required int id,
    required InspectionToolType type,
    required InspectionRegion region,
    String? tag,
  });

  Future<AppResult<InspectionFeature>> update(
    String workspace,
    int id, {
    int? x,
    int? y,
    int? w,
    int? h,
    ({String? value})? tag,
  });

  Future<AppResult<void>> delete(String workspace, int id);

  Future<AppResult<Map<String, Object?>?>> loadConfig(String workspace, int id);

  Future<AppResult<Map<String, Object?>>> saveConfig(
    String workspace,
    int id,
    Map<String, Object?> config,
  );

  Future<AppResult<void>> clearConfig(String workspace, int id);

  Stream<InspectionPreviewFrame> previewFrames();

  Future<AppResult<List<InspectionSample>>> listSamples(
    String workspace,
    int id, {
    List<String> labels = const [],
  });

  Future<AppResult<void>> deleteSample(
    String workspace,
    int id,
    String sampleId,
  );

  Future<AppResult<Uint8List>> loadSampleImage(
    String workspace,
    int id,
    String sampleId,
  );

  Future<AppResult<SampleCapture>> captureSamples(
    String workspace,
    int id, {
    SampleLabel? label,
  });
}
