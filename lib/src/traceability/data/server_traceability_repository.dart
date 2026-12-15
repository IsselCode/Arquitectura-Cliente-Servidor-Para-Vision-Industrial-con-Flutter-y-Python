import 'dart:typed_data';

import 'package:issel_code_widgets/issel_core.dart';

import '../../../core/errors/repository_result.dart';
import '../../../core/services/server_api.dart';
import '../domain/traceability_repository.dart';

class ServerTraceabilityRepository implements TraceabilityRepository {
  const ServerTraceabilityRepository(this._api);

  final ServerApi _api;
  static const _path = '/trazability';
  static const _inspections = '$_path/inspections';
  static const _limit = 25;

  @override
  Future<AppResult<void>> selectDay(TraceDay day) => repositoryResult(() async {
    try {
      await _api.request(
        'POST',
        '$_path/${Uri.encodeComponent(day.date)}/select',
        expectedStatus: 204,
      );
    } on AppException catch (error) {
      switch (error.code) {
        case 'not_found':
          throw const AppException(
            message: 'No hay una base de trazabilidad para esta fecha.',
            code: 'trace_day_not_found',
          );
        case 'application_error':
          throw const AppException(
            message:
                'Verifica el workspace activo y vuelve a seleccionar la fecha.',
            code: 'trace_day_unavailable',
          );
        default:
          rethrow;
      }
    }
  });

  @override
  Future<AppResult<TracePage>> loadPage(
    TraceDay day, {
    required int offset,
    required TraceFilters filters,
  }) => repositoryResult(() async {
    final response = await _api.request(
      'GET',
      _inspections,
      expectedStatus: 200,
      queryParameters: {
        'limit': _limit.toString(),
        'offset': offset.toString(),
        'resultado': ?filters.verdict?.apiValue,
        'escaneo': ?filters.scan,
      },
    );
    if (response
        case {
          'workspace_key': final String workspace,
          'db_date': final String date,
          'limit': final int actualLimit,
          'offset': final int actualOffset,
          'total': final int total,
          'items': final List<Object?> items,
        }
        when actualLimit == _limit &&
            actualOffset == offset &&
            total >= 0 &&
            items.length <= _limit) {
      _verifyContext(day, workspace, date);
      return (
        limit: actualLimit,
        offset: actualOffset,
        total: total,
        items: List<TraceInspection>.unmodifiable(items.map(_readInspection)),
      );
    }
    throw _invalidResponse;
  });

  @override
  Future<AppResult<TraceDetail>> loadInspection(TraceDay day, int id) =>
      repositoryResult(() async {
        final response = await _api.request(
          'GET',
          '$_inspections/$id',
          expectedStatus: 200,
        );
        if (response case {
          'workspace_key': final String workspace,
          'db_date': final String date,
          'datos': final Object? data,
        }) {
          _verifyContext(day, workspace, date);
          final inspection = _readInspection(response);
          if (inspection.id == id) {
            return (
              inspection: inspection,
              tools: _readTools(data),
              elapsedMs: switch (data) {
                {'inspection_elapsed_ms': final num elapsed} => elapsed,
                _ => null,
              },
            );
          }
        }
        throw _invalidResponse;
      });

  List<TraceToolResult> _readTools(Object? data) {
    if (data case {
      'inspection_result': {'tool_results': final List<Object?> tools},
    }) {
      return List.unmodifiable([
        for (final tool in tools)
          if (tool
              case final Map fields &&
                  {
                    'tool_type': final String type,
                    'status': final String status,
                  })
            (
              type: type,
              status: status,
              percentage: switch ((type, fields['scalar'])) {
                ('width_height' || 'diameter', final num scalar) => scalar,
                _ => null,
              },
            ),
      ]);
    }
    return const [];
  }

  @override
  Future<AppResult<Uint8List>> loadImage(TraceDay day, int id) =>
      repositoryResult(() async {
        final image = await _api.getBytes(
          '$_inspections/$id/image',
          contentType: 'image/jpeg',
        );
        _verifyContext(
          day,
          image.headers['x-workspace-key'],
          image.headers['x-traceability-date'],
        );
        return image.bytes;
      });

  void _verifyContext(TraceDay day, String? workspace, String? date) {
    if (workspace != day.workspaceKey || date != day.date) {
      throw const AppException(
        message:
            'La selección de trazabilidad de la estación cambió. '
            'Vuelve a seleccionar el día.',
        code: 'trace_context_changed',
      );
    }
  }

  TraceInspection _readInspection(Object? response) {
    if (response case {
      'id': final int id,
      'escaneo': final String? scan,
      'fecha': final String date,
      'hora': final String time,
      'resultado': final int? result,
      'tiene_imagen': final bool image,
    } when id > 0) {
      final verdict = switch (result) {
        1 => TraceVerdict.ok,
        0 => TraceVerdict.ng,
        null => TraceVerdict.error,
        _ => throw _invalidResponse,
      };
      return (
        id: id,
        scan: scan,
        date: date,
        time: time,
        verdict: verdict,
        hasImage: image,
      );
    }
    throw _invalidResponse;
  }

  static const _invalidResponse = AppException(
    message: 'El servidor devolvió datos de trazabilidad no válidos.',
    code: 'invalid_response',
  );
}
