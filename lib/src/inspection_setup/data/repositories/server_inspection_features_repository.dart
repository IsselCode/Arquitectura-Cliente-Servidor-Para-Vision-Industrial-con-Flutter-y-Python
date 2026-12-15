import 'dart:convert';
import 'dart:typed_data';

import 'package:issel_code_widgets/issel_core.dart';

import '../../../../core/errors/repository_result.dart';
import '../../../../core/services/server_api.dart';
import '../../domain/entities/inspection_feature.dart';
import '../../domain/entities/feature_training.dart';
import '../../domain/repositories/inspection_features_repository.dart';

class ServerInspectionFeaturesRepository
    implements InspectionFeaturesRepository {
  const ServerInspectionFeaturesRepository(this._api);

  final ServerApi _api;
  static const _invalidTraining = AppException(
    code: 'invalid_response',
    message: 'El servidor devolvió un estado de entrenamiento no válido.',
  );

  @override
  Future<AppResult<String>> startTraining(String workspace, int id) =>
      repositoryResult(() async {
        final response = await _api.request(
          'POST',
          '${_path(workspace, id)}/training',
          expectedStatus: 202,
        );
        if (response case {
          'training_id': final String trainingId,
          'status': 'running',
        } when trainingId.isNotEmpty) {
          return trainingId;
        }
        throw _invalidTraining;
      });

  @override
  Future<AppResult<FeatureTraining>> loadTraining(
    String workspace,
    int id, {
    String? trainingId,
  }) => repositoryResult(() async {
    final path = '${_path(workspace, id)}/training';
    final response = await _api.request(
      'GET',
      trainingId == null ? path : '$path/${Uri.encodeComponent(trainingId)}',
      expectedStatus: 200,
    );
    if (response
        case {
          'training_id': final String attempt,
          'feature_id': final int featureId,
          'status': final String status,
          'active_model_id': final String? activeModel,
          'result': final Object? result,
          'error': final Object? error,
        }
        when attempt.isNotEmpty &&
            featureId == id &&
            (trainingId == null || attempt == trainingId)) {
      final (state, summary, detail) = switch ((status, result, error)) {
        ('running', null, null) => (TrainingStatus.running, null, null),
        ('succeeded', final Map data, null) => (
          TrainingStatus.succeeded,
          _readTrainingSummary(data),
          null,
        ),
        ('failed', null, {'detail': final String detail}) => (
          TrainingStatus.failed,
          null,
          detail,
        ),
        _ => throw _invalidTraining,
      };
      return (
        id: attempt,
        status: state,
        activeModelId: activeModel,
        summary: summary,
        errorCode: error is Map && error['code'] is String
            ? error['code'] as String
            : null,
        error: detail,
      );
    }
    throw _invalidTraining;
  });

  TrainingSummary _readTrainingSummary(Map data) {
    if (data case {
      'sample_count': final int count,
      'class_counts': final List classes,
      'elapsed_ms': final num elapsed,
    }) {
      final counts = <({String label, int count})>[];
      for (final item in classes) {
        if (item case {
          'label': final Object label,
          'sample_count': final int count,
        } when label is int || label is String) {
          counts.add((label: label.toString(), count: count));
        } else {
          throw _invalidTraining;
        }
      }
      return (
        sampleCount: count,
        classCounts: counts,
        elapsedMs: elapsed.toDouble(),
      );
    }
    throw _invalidTraining;
  }

  static final _toolTypes = {
    for (final type in InspectionToolType.values) type.apiValue: type,
  };

  String _path(String workspace, [int? id]) {
    final resource = '/workspaces/${Uri.encodeComponent(workspace)}/features';
    return id == null ? resource : '$resource/$id';
  }

  @override
  Future<AppResult<List<InspectionFeature>>> list(String workspace) =>
      repositoryResult(() async {
        final response = await _api.request('GET', _path(workspace));
        if (response is! List) {
          throw const AppException(
            message: 'El servidor devolvió un listado de regiones no válido.',
          );
        }
        return response.map(_readFeature).toList(growable: false);
      });

  @override
  Future<AppResult<InspectionFeature>> getById(String workspace, int id) =>
      repositoryResult(() async {
        final response = await _api.request('GET', _path(workspace, id));
        return _readFeature(response, expectedId: id);
      });

  @override
  Future<AppResult<InspectionFeature>> create(
    String workspace, {
    required int id,
    required InspectionToolType type,
    required InspectionRegion region,
    String? tag,
  }) => repositoryResult(() async {
    try {
      final response = await _api.request(
        'POST',
        _path(workspace),
        body: {
          'id': id,
          'type': type.apiValue,
          'tag': ?tag,
          'x': region.x,
          'y': region.y,
          'w': region.w,
          'h': region.h,
        },
      );
      return _readFeature(response, expectedId: id);
    } on AppException catch (error) {
      // A failed response or a duplicate ID can follow a completed write.
      if (const {
        null,
        'connection_error',
        'request_timeout',
        'invalid_response',
        'internal_error',
        'conflict_error',
      }.contains(error.code)) {
        final stored = await getById(workspace, id);
        if (stored case AppSuccess(:final value)
            when value.type == type &&
                value.region == region &&
                value.tag == tag) {
          return value;
        }
      }
      rethrow;
    }
  });

  @override
  Future<AppResult<InspectionFeature>> update(
    String workspace,
    int id, {
    int? x,
    int? y,
    int? w,
    int? h,
    ({String? value})? tag,
  }) => repositoryResult(() async {
    final response = await _api.request(
      'PATCH',
      _path(workspace, id),
      body: {
        'x': ?x,
        'y': ?y,
        'w': ?w,
        'h': ?h,
        if (tag != null) 'tag': tag.value,
      },
    );
    return _readFeature(response, expectedId: id);
  });

  @override
  Future<AppResult<void>> delete(String workspace, int id) =>
      repositoryResult(() async {
        await _api.request('DELETE', _path(workspace, id));
      });

  @override
  Future<AppResult<Map<String, Object?>?>> loadConfig(
    String workspace,
    int id,
  ) => repositoryResult(() async {
    final response = await _api.request(
      'GET',
      '${_path(workspace, id)}/config',
    );
    return response == null ? null : _readConfig(response);
  });

  @override
  Future<AppResult<Map<String, Object?>>> saveConfig(
    String workspace,
    int id,
    Map<String, Object?> config,
  ) => repositoryResult(() async {
    final response = await _api.request(
      'PUT',
      '${_path(workspace, id)}/config',
      body: config,
    );
    return _readConfig(response);
  });

  @override
  Future<AppResult<void>> clearConfig(String workspace, int id) =>
      repositoryResult(() async {
        await _api.request('DELETE', '${_path(workspace, id)}/config');
      });

  @override
  Stream<InspectionPreviewFrame> previewFrames() => _api.cameraPreview();

  @override
  Future<AppResult<List<InspectionSample>>> listSamples(
    String workspace,
    int id, {
    List<String> labels = const [],
  }) => repositoryResult(() async {
    final response = await _api.request(
      'GET',
      '${_path(workspace, id)}/samples',
      queryParameters: labels.isEmpty ? null : {'labels': labels},
    );
    if (response is List) return _readSamples(response);
    throw _invalidSamples;
  });

  @override
  Future<AppResult<void>> deleteSample(
    String workspace,
    int id,
    String sampleId,
  ) => repositoryResult(() async {
    await _api.request(
      'DELETE',
      _samplePath(workspace, id, sampleId),
      expectedStatus: 204,
    );
  });

  String _samplePath(String workspace, int id, String sampleId) =>
      '${_path(workspace, id)}/samples/${Uri.encodeComponent(sampleId)}';

  @override
  Future<AppResult<Uint8List>> loadSampleImage(
    String workspace,
    int id,
    String sampleId,
  ) => repositoryResult(
    () =>
        _api.requestPng('GET', '${_samplePath(workspace, id, sampleId)}/image'),
  );

  static const _invalidSamples = AppException(
    message: 'El servidor devolvió un listado de muestras no válido.',
  );

  static const _unconfirmedCapture = AppException(
    code: 'sample_capture_unconfirmed',
    message: 'La captura quedó sin confirmar. Es posible que se haya guardado.',
  );

  @override
  Future<AppResult<SampleCapture>> captureSamples(
    String workspace,
    int id, {
    SampleLabel? label,
  }) => repositoryResult(() async {
    final Object? response;
    try {
      response = await _api.request(
        'POST',
        '${_path(workspace, id)}/samples',
        body: label == null ? null : {'label': label.apiValue},
        expectedStatus: 201,
      );
    } on AppException catch (error) {
      if (const {
        'connection_error',
        'request_timeout',
        'invalid_response',
      }.contains(error.code)) {
        throw _unconfirmedCapture;
      }
      rethrow;
    }
    if (response case {
      'frame_id': final String frameId,
      'samples': final List batch,
    } when frameId.isNotEmpty && batch.isNotEmpty) {
      try {
        return (frameId: frameId, samples: _readSamples(batch));
      } on AppException {
        throw _unconfirmedCapture;
      }
    }
    throw _unconfirmedCapture;
  });

  List<InspectionSample> _readSamples(List<Object?> items) {
    final samples = <InspectionSample>[];
    for (final item in items) {
      if (item
          case final Map data &&
              {'id': final String id, 'label': final String label}
          when id.isNotEmpty && label.isNotEmpty) {
        samples.add((
          id: id,
          label: label,
          imageBytes: _decodeImage(data['image_base64']),
        ));
      } else {
        throw _invalidSamples;
      }
    }
    return List.unmodifiable(samples);
  }

  Uint8List? _decodeImage(Object? encoded) {
    if (encoded is! String || encoded.isEmpty) return null;
    try {
      final bytes = base64Decode(encoded);
      const pngSignature = [137, 80, 78, 71, 13, 10, 26, 10];
      if (bytes.length <= pngSignature.length) return null;
      for (var index = 0; index < pngSignature.length; index++) {
        if (bytes[index] != pngSignature[index]) return null;
      }
      return bytes;
    } on FormatException {
      return null;
    }
  }

  Map<String, Object?> _readConfig(Object? response) {
    if (response is Map<String, Object?>) return Map.unmodifiable(response);
    throw const AppException(
      message:
          'El servidor devolvió una configuración de herramienta no válida.',
    );
  }

  InspectionFeature _readFeature(Object? response, {int? expectedId}) {
    if (response
        case {
          'id': final int id,
          'type': final String type,
          'tag': final String? tag,
          'x': final int x,
          'y': final int y,
          'w': final int w,
          'h': final int h,
          'config': final Map<String, Object?>? config,
        }
        when (expectedId == null || id == expectedId) &&
            x >= 0 &&
            y >= 0 &&
            w > 0 &&
            h > 0) {
      if (_toolTypes[type] case final toolType?) {
        return (
          id: id,
          type: toolType,
          tag: tag,
          region: (x: x, y: y, w: w, h: h),
          config: config == null ? null : Map.unmodifiable(config),
        );
      }
    }
    throw const AppException(
      message: 'El servidor devolvió una región de inspección no válida.',
    );
  }
}
