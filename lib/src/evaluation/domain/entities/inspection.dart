import 'dart:typed_data';

import '../../../inspection_setup/domain/repositories/machine_io_repository.dart';

enum InferencePhase { stopped, starting, ready, busy, stopping, error }

typedef InferenceSession = ({InferencePhase phase, String? error});

enum InspectionVerdict { ok, ng }

enum ToolOutcome { passed, failed, informational, skipped, error }

typedef InspectionImage = ({Uint8List bytes, int width, int height});
typedef InspectionPoint = ({double x, double y});

sealed class InspectionGeometry {
  const InspectionGeometry();
}

final class InspectionPolygon extends InspectionGeometry {
  const InspectionPolygon(this.points);

  final List<InspectionPoint> points;
}

final class InspectionLine extends InspectionGeometry {
  const InspectionLine(this.start, this.end);

  final InspectionPoint start;
  final InspectionPoint end;
}

final class InspectionCircle extends InspectionGeometry {
  const InspectionCircle(this.center, this.radius);

  final InspectionPoint center;
  final double radius;
}

typedef InspectionMark = ({InspectionGeometry geometry, ToolOutcome outcome});

typedef InspectionToolResult = ({
  String id,
  String type,
  ToolOutcome outcome,
  List<InspectionMark> marks,
  String? error,
});

sealed class EvaluationEvent {
  const EvaluationEvent();
}

final class EvaluationConnected extends EvaluationEvent {
  const EvaluationConnected({required this.hasSessionStatus});

  final bool hasSessionStatus;
}

final class EvaluationSessionChanged extends EvaluationEvent {
  const EvaluationSessionChanged(this.session);

  final InferenceSession session;
}

final class EvaluationPreviewFrame extends EvaluationEvent {
  const EvaluationPreviewFrame(this.image);

  final InspectionImage image;
}

sealed class InspectionUpdate extends EvaluationEvent {
  const InspectionUpdate();
}

final class InspectionResult extends InspectionUpdate {
  const InspectionResult({
    required this.frameId,
    required this.image,
    required this.verdict,
    required this.counters,
    required this.visionElapsedMs,
    required this.tools,
    required this.error,
  });

  final String frameId;
  final InspectionImage image;
  final InspectionVerdict? verdict;
  final PieceCounters? counters;
  final double visionElapsedMs;
  final List<InspectionToolResult> tools;
  final String? error;
}

final class InspectionSent extends EvaluationEvent {
  const InspectionSent(this.frameId, this.triggerToSendMs);

  final String frameId;
  final double triggerToSendMs;
}

final class EvaluationCountersChanged extends EvaluationEvent {
  const EvaluationCountersChanged(this.counters);

  final PieceCounters counters;
}

final class InspectionError extends InspectionUpdate {
  const InspectionError({
    required this.elapsedMs,
    required this.code,
    required this.detail,
  });

  final double? elapsedMs;
  final String code;
  final String detail;
}
