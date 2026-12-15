import 'dart:typed_data';

enum InspectionToolType {
  widthHeight('width_height', 'Ancho o alto'),
  diameter('diameter', 'Diámetro'),
  barcode('barcode', 'Lector de códigos'),
  ocr('ocr', 'OCR'),
  color('color', 'Color'),
  texture('texture', 'Textura'),
  intelligent('intelligent', 'Inteligente'),
  positionAdjustment('position_adjustment', 'Ajuste de posición');

  const InspectionToolType(this.apiValue, this.label);

  final String apiValue;
  final String label;

  bool get takesLabeledSamples => switch (this) {
    color || texture || intelligent => true,
    _ => false,
  };
}

typedef InspectionRegion = ({int x, int y, int w, int h});

extension InspectionRegionMeasurement on InspectionRegion {
  int measurement({required bool measureHeight}) => measureHeight ? h : w;
}

typedef InspectionFeature = ({
  int id,
  InspectionToolType type,
  String? tag,
  InspectionRegion region,
  Map<String, Object?>? config,
});

extension InspectionFeatureSamples on InspectionFeature {
  String? get expectedSampleText => switch (config?['expected_text']) {
    final String text when text.isNotEmpty => text,
    _ => null,
  };

  bool get samplesConfigured =>
      config != null &&
      (type.takesLabeledSamples ||
          (type == InspectionToolType.ocr && expectedSampleText != null));
}

enum SampleLabel {
  ok(1),
  ng(0);

  const SampleLabel(this.apiValue);

  final int apiValue;
}

typedef InspectionSample = ({String id, String label, Uint8List? imageBytes});
typedef SampleCapture = ({String frameId, List<InspectionSample> samples});
typedef InspectionPreviewFrame = ({Uint8List bytes, int width, int height});
