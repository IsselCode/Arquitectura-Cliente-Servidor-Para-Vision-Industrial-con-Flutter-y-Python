import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../commons/widgets/vision_content.dart';
import '../../domain/entities/inspection.dart';

class InspectionImagePanel extends StatelessWidget {
  const InspectionImagePanel({
    super.key,
    required this.inspection,
    required this.preview,
    required this.disconnected,
  });

  final InspectionResult? inspection;
  final ValueListenable<InspectionImage?> preview;
  final bool disconnected;

  @override
  Widget build(BuildContext context) {
    final result = inspection;
    final colors = Theme.of(context).colorScheme;
    return VisionSurface(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: ColoredBox(
          color: colors.surfaceContainer,
          child: RepaintBoundary(
            child: result != null
                ? Image.memory(
                    result.image.bytes,
                    fit: BoxFit.contain,
                    semanticLabel: 'Imagen de la última inspección',
                    frameBuilder: (context, image, frame, _) => frame == null
                        ? image
                        : CustomPaint(
                            foregroundPainter: _InspectionOverlay(
                              result,
                              colors.outline,
                            ),
                            child: image,
                          ),
                    errorBuilder: (_, _, _) => const _ImageMessage(
                      'No se pudo mostrar la imagen de la inspección.',
                    ),
                  )
                : ValueListenableBuilder(
                    valueListenable: preview,
                    builder: (context, frame, _) => frame == null
                        ? _ImageMessage(
                            disconnected
                                ? 'Vista previa desconectada.'
                                : 'Esperando imagen de la cámara…',
                          )
                        : _previewImage(frame),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _previewImage(InspectionImage frame) => LayoutBuilder(
    builder: (context, constraints) {
      final source = Size(frame.width.toDouble(), frame.height.toDouble());
      final fitted = applyBoxFit(BoxFit.contain, source, constraints.biggest);
      final width =
          (fitted.destination.width * MediaQuery.devicePixelRatioOf(context))
              .ceil();
      return Image.memory(
        frame.bytes,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        cacheWidth: width > 0 && width < frame.width ? width : null,
        semanticLabel: 'Vista previa de la cámara',
        errorBuilder: (_, _, _) =>
            const _ImageMessage('No se pudo mostrar la imagen de la cámara.'),
      );
    },
  );
}

class _ImageMessage extends StatelessWidget {
  const _ImageMessage(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Text(message, textAlign: TextAlign.center),
    ),
  );
}

class _InspectionOverlay extends CustomPainter {
  const _InspectionOverlay(this.result, this.neutral);

  final InspectionResult result;
  final Color neutral;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final source = Size(
      result.image.width.toDouble(),
      result.image.height.toDouble(),
    );
    final fitted = applyBoxFit(BoxFit.contain, source, size).destination;
    final target = Alignment.center.inscribe(fitted, Offset.zero & size);
    final scale = target.width / source.width;

    canvas.save();
    canvas.clipRect(target);
    canvas.translate(target.left, target.top);
    canvas.scale(scale);

    Paint stroke(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color
      ..strokeWidth = width / scale;
    final halo = stroke(const Color(0xcc000000), 4.5);
    for (final tool in result.tools) {
      for (final mark in tool.marks) {
        final path = _path(mark.geometry);
        final color = switch (mark.outcome) {
          ToolOutcome.passed => const Color(0xff42ed80),
          ToolOutcome.failed || ToolOutcome.error => const Color(0xffff505a),
          _ => neutral,
        };
        canvas.drawPath(path, halo);
        canvas.drawPath(path, stroke(color, 2.5));
      }
    }
    canvas.restore();
  }

  Path _path(InspectionGeometry geometry) {
    final path = Path();
    switch (geometry) {
      case InspectionPolygon(:final points):
        path.addPolygon(
          points.map((point) => Offset(point.x, point.y)).toList(),
          true,
        );
      case InspectionLine(:final start, :final end):
        path
          ..moveTo(start.x, start.y)
          ..lineTo(end.x, end.y);
      case InspectionCircle(:final center, :final radius):
        path.addOval(
          Rect.fromCircle(center: Offset(center.x, center.y), radius: radius),
        );
    }
    return path;
  }

  @override
  bool shouldRepaint(covariant _InspectionOverlay oldDelegate) =>
      oldDelegate.result != result || oldDelegate.neutral != neutral;
}
