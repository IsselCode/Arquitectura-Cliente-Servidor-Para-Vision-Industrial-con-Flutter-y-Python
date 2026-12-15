import 'dart:async';

import 'package:issel_code_widgets/issel_core.dart';

import '../../../../core/errors/repository_result.dart';
import '../../../../core/services/camera_stream.dart';
import '../../../../core/services/server_api.dart';
import '../../../inspection_setup/domain/repositories/machine_io_repository.dart';
import '../../domain/entities/inspection.dart';
import '../../domain/repositories/evaluation_repository.dart';

class ServerEvaluationRepository implements EvaluationRepository {
  const ServerEvaluationRepository(this._api);

  final ServerApi _api;

  String _path(String workspace) =>
      '/workspaces/${Uri.encodeComponent(workspace)}';

  @override
  Future<AppResult<InferenceSession>> loadSession(String workspace) =>
      repositoryResult(() async {
        final data = await _api.request('GET', '${_path(workspace)}/inference');
        return _session(data, workspace);
      });

  @override
  Future<AppResult<InferenceSession>> start(String workspace) =>
      repositoryResult(() async {
        final data = await _api.request(
          'POST',
          '${_path(workspace)}/inference/start',
        );
        return _session(data, workspace);
      });

  @override
  Future<AppResult<InferenceSession>> stop(String workspace) =>
      repositoryResult(() async {
        await _api.request(
          'POST',
          '${_path(workspace)}/inference/stop',
          expectedStatus: 204,
        );
        return (phase: InferencePhase.stopped, error: null);
      });

  @override
  Future<AppResult<PieceCounters>> loadCounters(String workspace) =>
      repositoryResult(() async {
        return _counters(
          await _api.request('GET', '${_path(workspace)}/counters'),
        );
      });

  @override
  Stream<EvaluationEvent> watchInspections(String workspace) {
    var connected = false;
    return _api
        .cameraStream(workspace: workspace)
        .transform(
          StreamTransformer<CameraPacket, EvaluationEvent>.fromHandlers(
            handleData: (packet, output) {
              final event = _event(packet, workspace);
              if (!connected) {
                connected = true;
                output.add(
                  EvaluationConnected(
                    hasSessionStatus: event is EvaluationSessionChanged,
                  ),
                );
              }
              if (event != null) output.add(event);
            },
          ),
        );
  }

  EvaluationEvent? _event(CameraPacket packet, String workspace) {
    switch (packet) {
      case CameraPreviewPacket(:final frame):
        return EvaluationPreviewFrame(frame);
      case CameraInferenceStatusPacket(:final data)
          when data['workspace_key'] == workspace:
        return EvaluationSessionChanged(_session(data, workspace));
      case CameraInspectionPacket(:final frame, :final data)
          when data['workspace_key'] == workspace:
        return _inspection(frame, data);
      case CameraInspectionSentPacket(:final data)
          when data['workspace_key'] == workspace:
        if ((data['frame_id'], _duration(data['trigger_to_send_ms'])) case (
          final String id,
          final elapsed?,
        ) when id.isNotEmpty) {
          return InspectionSent(id, elapsed);
        }
        throw _invalidResponse;
      case CameraInspectionCompletedPacket(:final data)
          when data['workspace_key'] == workspace:
        final counters = data['counters'];
        return counters == null
            ? null
            : EvaluationCountersChanged(_counters(counters));
      case CameraInspectionErrorPacket(:final data)
          when data['workspace_key'] == workspace:
        if (data case {
          'code': final String code,
          'detail': final String detail,
        }) {
          return InspectionError(
            elapsedMs: _duration(data['inspection_elapsed_ms']),
            code: code,
            detail: detail,
          );
        }
        throw _invalidResponse;
      default:
        return null;
    }
  }

  InferenceSession _session(Object? data, String workspace) {
    if (data case {
      'workspace_key': final String key,
      'status': final String status,
      'error': final Object? error,
    } when key == workspace) {
      if (InferencePhase.values.asNameMap()[status] case final phase?) {
        return (
          phase: phase,
          error: switch (error) {
            {'detail': final String detail} => detail,
            _ => null,
          },
        );
      }
    }
    throw _invalidResponse;
  }

  PieceCounters _counters(Object? data) {
    if (data case {'ok_piece': final int ok, 'ng_piece': final int ng}) {
      return (ok: ok, ng: ng);
    }
    throw _invalidResponse;
  }

  InspectionResult _inspection(CameraFrame image, Map<String, Object?> data) {
    if (data case {
      'frame_id': final String id,
      'verdict': final Object? verdict,
      'result': {
        'tool_results': final List<Object?> tools,
        'elapsed_ms': final num visionElapsed,
        'error': final Object? error,
      },
    } when _duration(visionElapsed) != null) {
      final counters = data['counters'];
      return InspectionResult(
        frameId: id,
        image: image,
        verdict: switch (verdict) {
          'OK' => InspectionVerdict.ok,
          'NG' => InspectionVerdict.ng,
          null => null,
          _ => throw _invalidResponse,
        },
        counters: counters == null ? null : _counters(counters),
        visionElapsedMs: visionElapsed.toDouble(),
        tools: tools.map(_tool).toList(growable: false),
        error: _errorMessage(error),
      );
    }
    throw _invalidResponse;
  }

  InspectionToolResult _tool(Object? data) {
    if (data
        case final Map<String, Object?> tool &&
            {
              'tool_id': final String id,
              'tool_type': final String type,
              'status': final String status,
            }) {
      final outcome = switch (status) {
        'passed' => ToolOutcome.passed,
        'failed' => ToolOutcome.failed,
        'skipped' => ToolOutcome.skipped,
        'error' => ToolOutcome.error,
        _ => _approval(tool['approved']) ?? ToolOutcome.informational,
      };
      return (
        id: id,
        type: type,
        outcome: outcome,
        marks: _marks(tool, outcome).toList(growable: false),
        error: _errorMessage(tool['error']),
      );
    }
    throw _invalidResponse;
  }

  Iterable<InspectionMark> _marks(
    Map<String, Object?> tool,
    ToolOutcome outcome,
  ) sync* {
    if (_geometry(tool['roi']) case final roi?) {
      yield (geometry: roi, outcome: outcome);
    }
    if (tool['geometries'] case final List<Object?> geometries) {
      for (final shape in geometries) {
        if (_geometry(shape) case final geometry?) {
          yield (geometry: geometry, outcome: outcome);
        }
      }
    }
    if (tool['detections'] case final List<Object?> detections) {
      for (final detection in detections) {
        if (detection case {
          'geometry': final shape,
          'approved': final approved,
        }) {
          if (_geometry(shape) case final geometry?) {
            yield (geometry: geometry, outcome: _approval(approved) ?? outcome);
          }
        }
      }
    }
  }

  InspectionGeometry? _geometry(Object? data) {
    switch (data) {
      case {'kind': 'polygon', 'points': final List<Object?> points}
          when points.length >= 3:
        final parsed = points.map(_point).whereType<InspectionPoint>().toList();
        if (parsed.length == points.length) return InspectionPolygon(parsed);
      case {'kind': 'line', 'start': final start, 'end': final end}:
        if ((_point(start), _point(end)) case (final from?, final to?)) {
          return InspectionLine(from, to);
        }
      case {
            'kind': 'circle',
            'center': final center,
            'radius': final num radius,
          }
          when radius.isFinite && radius >= 0:
        if (_point(center) case final point?) {
          return InspectionCircle(point, radius.toDouble());
        }
    }
    return null;
  }

  InspectionPoint? _point(Object? data) => switch (data) {
    {'x': final num x, 'y': final num y} when x.isFinite && y.isFinite => (
      x: x.toDouble(),
      y: y.toDouble(),
    ),
    _ => null,
  };

  double? _duration(Object? value) =>
      value is num && value.isFinite && value >= 0 ? value.toDouble() : null;

  ToolOutcome? _approval(Object? value) => switch (value) {
    true => ToolOutcome.passed,
    false => ToolOutcome.failed,
    _ => null,
  };

  String? _errorMessage(Object? data) => switch (data) {
    {'message': final String message} => message,
    _ => null,
  };

  static const _invalidResponse = AppException(
    message: 'El servidor devolvió datos de evaluación no válidos.',
    code: 'invalid_response',
  );
}
