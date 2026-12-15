import 'dart:convert';
import 'dart:typed_data';

import '../errors/exceptions.dart';

typedef CameraFrame = ({Uint8List bytes, int width, int height});

sealed class CameraPacket {
  const CameraPacket();
}

final class CameraPreviewPacket extends CameraPacket {
  const CameraPreviewPacket(this.frame);

  final CameraFrame frame;
}

final class CameraInspectionPacket extends CameraPacket {
  const CameraInspectionPacket(this.frame, this.data);

  final CameraFrame frame;
  final Map<String, Object?> data;
}

final class CameraInspectionSentPacket extends CameraPacket {
  const CameraInspectionSentPacket(this.data);

  final Map<String, Object?> data;
}

final class CameraInspectionCompletedPacket extends CameraPacket {
  const CameraInspectionCompletedPacket(this.data);

  final Map<String, Object?> data;
}

final class CameraInspectionErrorPacket extends CameraPacket {
  const CameraInspectionErrorPacket(this.data);

  final Map<String, Object?> data;
}

final class CameraInferenceStatusPacket extends CameraPacket {
  const CameraInferenceStatusPacket(this.data);

  final Map<String, Object?> data;
}

class CameraStreamDecoder {
  ({int width, int height, String? inspectionId})? _metadata;
  ({String id, CameraFrame frame})? _inspection;

  CameraPacket? read(Object? message) {
    try {
      return _read(message);
    } on FormatException {
      throw const AppException(
        message: 'La cámara envió un mensaje no válido.',
        code: 'invalid_camera_message',
      );
    }
  }

  CameraPacket? _read(Object? message) {
    if (_metadata case final pending?) {
      if (message is! List<int> ||
          message.length < 4 ||
          message[0] != 0xff ||
          message[1] != 0xd8) {
        throw const FormatException();
      }
      final frame = (
        bytes: message is Uint8List ? message : Uint8List.fromList(message),
        width: pending.width,
        height: pending.height,
      );
      _metadata = null;
      if (pending.inspectionId case final id?) {
        _inspection = (id: id, frame: frame);
        return null;
      }
      return CameraPreviewPacket(frame);
    }

    if (message is! String) throw const FormatException();
    final data = jsonDecode(message);
    if (_inspection case final pending?) {
      if (data is Map<String, Object?> &&
          data['type'] == 'inspection_result' &&
          data['frame_id'] == pending.id) {
        _inspection = null;
        return CameraInspectionPacket(pending.frame, data);
      }
      throw const FormatException();
    }

    switch (data) {
      case final Map<String, Object?> frame &&
              {
                'type': 'frame',
                'encoding': 'jpeg',
                'width': final int width,
                'height': final int height,
              }
          when width > 0 && height > 0:
        // Older servers only sent preview frames and omitted purpose.
        final inspectionId = switch ((frame['purpose'], frame['frame_id'])) {
          ('preview' || null, _) => null,
          ('inspection', final String id) when id.isNotEmpty => id,
          _ => throw const FormatException(),
        };
        _metadata = (width: width, height: height, inspectionId: inspectionId);
        return null;
      case final Map<String, Object?> payload:
        return switch (payload['type']) {
          'inspection_sent' => CameraInspectionSentPacket(payload),
          'inspection_completed' => CameraInspectionCompletedPacket(payload),
          'inspection_error' => CameraInspectionErrorPacket(payload),
          'inference_status' => CameraInferenceStatusPacket(payload),
          _ => throw const FormatException(),
        };
      default:
        throw const FormatException();
    }
  }
}
