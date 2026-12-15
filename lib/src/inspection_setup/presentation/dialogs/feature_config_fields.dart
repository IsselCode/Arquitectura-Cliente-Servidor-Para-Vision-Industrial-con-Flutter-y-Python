import '../../domain/entities/inspection_feature.dart';

num? readDiameterReference(Map<String, Object?>? config) =>
    switch (config?['expected']) {
      final num value when value.isFinite && value > 0 => value,
      _ => null,
    };

double? legacyDiameterTolerancePx(Map<String, Object?>? config) {
  final expected = readDiameterReference(config);
  if (config?['tolerance_percent'] case final num percent
      when expected != null && percent >= 0 && percent <= 100) {
    return expected * percent / 100;
  }
  return null;
}

String formatPixels(num value) =>
    '${value.toString().replaceFirst(RegExp(r'\.0$'), '')} px';

class FeatureConfigField {
  const FeatureConfigField(
    this.key,
    this.label, {
    required this.guideDescription,
    this.defaultValue,
    this.minimum,
    this.maximum,
    this.integer = false,
    this.options = const {},
  });

  final String key;
  final String label;
  final String guideDescription;
  final Object? defaultValue;
  final num? minimum;
  final num? maximum;
  final bool integer;
  final Map<String, String> options;

  bool get isNumeric => minimum != null;
  bool get usesTextInput => defaultValue is! bool && options.isEmpty;

  Object? parse(String text) {
    if (!isNumeric) return text.trim().isEmpty ? null : text;
    final normalized = text.trim().replaceAll(',', '.');
    return integer
        ? int.tryParse(normalized, radix: 10)
        : double.tryParse(normalized);
  }

  String? validate(String text, {required bool participatesInGlobal}) {
    final value = parse(text);
    if (isNumeric) {
      if (value is! num || !value.isFinite) {
        return integer ? 'Escribe un número entero.' : 'Escribe un número.';
      }
      final min = minimum!;
      final max = maximum;
      if (max != null && (value < min || value > max)) {
        return 'Escribe un valor entre $min y $max.';
      }
      if (value < min) return 'El valor mínimo es $min.';
    } else if (key == 'expected_text') {
      if (value == null && (defaultValue == '' || participatesInGlobal)) {
        return 'Escribe el texto esperado.';
      }
      if (defaultValue == '' && RegExp(r'\s', unicode: true).hasMatch(text)) {
        return 'Escribe el texto sin espacios ni saltos de línea.';
      }
    }
    return null;
  }
}

const _global = FeatureConfigField(
  'participates_in_global',
  'Evaluar en la inspección',
  guideDescription:
      'Actívalo para evaluar la lectura en el resultado de la pieza. '
      'Desactívalo para mostrar solo el contenido leído.',
  defaultValue: true,
);
const _tolerance = FeatureConfigField(
  'tolerance_percent',
  'Tolerancia (%)',
  guideDescription:
      'Diferencia máxima respecto a la medida esperada. Con 80 px y 10 %, se aceptan '
      'medidas de 72 a 88 px.',
  defaultValue: 10.0,
  minimum: 0,
  maximum: 100,
);

List<FeatureConfigField> fieldsForTool(
  InspectionToolType type,
) => switch (type) {
  InspectionToolType.color ||
  InspectionToolType.texture ||
  InspectionToolType.intelligent => const [],
  InspectionToolType.widthHeight => const [
    FeatureConfigField(
      'measure_height',
      'Dimensión a medir',
      guideDescription: 'Elige si la herramienta mide el ancho o el alto.',
      defaultValue: false,
    ),
    FeatureConfigField(
      'expected',
      'Medida esperada del bounding box',
      guideDescription:
          'Se toma el ancho o alto de la región en la imagen maestra.',
    ),
    _tolerance,
  ],
  InspectionToolType.diameter => const [
    FeatureConfigField(
      'expected',
      'Diámetro de referencia',
      guideDescription:
          'Al guardar, el servidor mide el círculo dentro del recuadro de '
          'la imagen maestra. Aquí se muestra la última medida guardada.',
    ),
    FeatureConfigField(
      'tolerance_px',
      'Tolerancia (px)',
      guideDescription:
          'Diferencia máxima en píxeles. Con un diámetro de 80 px y una '
          'tolerancia de 10 px, se aceptan medidas de 70 a 90 px.',
      defaultValue: 10.0,
      minimum: 0,
    ),
    FeatureConfigField(
      'selection',
      'Círculo a medir',
      guideDescription:
          'Exterior mide el círculo mayor. Interior mide el segundo si existe. '
          'Interno-Interno busca el borde más fuerte cerca del radio menor.',
      defaultValue: 'strongest_edge',
      options: {
        'strongest_edge': 'Interno-Interno',
        'outer': 'Exterior',
        'inner': 'Interior',
      },
    ),
  ],
  InspectionToolType.ocr => const [
    FeatureConfigField(
      'expected_text',
      'Texto esperado',
      guideDescription:
          'Escribe los caracteres esperados sin espacios ni saltos de línea.',
      defaultValue: '',
    ),
    FeatureConfigField(
      'invert',
      'Invertir segmentación',
      guideDescription:
          'Cambia la polaridad de la segmentación si el texto y el fondo '
          'se ven invertidos en la vista previa.',
      defaultValue: false,
    ),
  ],
  InspectionToolType.barcode => const [
    FeatureConfigField(
      'code_type',
      'Formato',
      guideDescription:
          'Elige entre código de barras, QR y Data Matrix según el formato '
          'impreso en la pieza.',
      defaultValue: 'Barcode',
      options: {
        'Barcode': 'Código de barras',
        'QR': 'QR',
        'DataMatrix': 'Data Matrix',
      },
    ),
    _global,
    FeatureConfigField(
      'expected_text',
      'Texto esperado',
      guideDescription:
          'Indica el contenido que debe leerse para aprobar la comprobación.',
    ),
  ],
  InspectionToolType.positionAdjustment => const [
    FeatureConfigField(
      'algorithm',
      'Algoritmo',
      guideDescription:
          'Borde busca contornos y es la opción predeterminada. '
          'Plantilla compara los tonos de gris.',
      defaultValue: 'edge',
      options: {'edge': 'Borde', 'gray': 'Plantilla'},
    ),
    FeatureConfigField(
      'use_rotation',
      'Usar rotación',
      guideDescription:
          'Actívalo si la pieza puede girar. Desactívalo si solo se desplaza.',
      defaultValue: true,
    ),
    FeatureConfigField(
      'coarse_divisor',
      'Velocidad de búsqueda',
      guideDescription:
          'Un valor alto acelera la búsqueda inicial, con menos detalle. '
          'Valor predeterminado de 12.',
      defaultValue: 12,
      minimum: 5,
      maximum: 24,
      integer: true,
    ),
    FeatureConfigField(
      'min_refine_score',
      'Puntaje mínimo',
      guideDescription:
          'Similitud exigida al refinar la coincidencia. Un valor alto exige '
          'mayor parecido con la referencia. Valor predeterminado de 0,9.',
      defaultValue: 0.9,
      minimum: 0,
      maximum: 1,
    ),
  ],
};
