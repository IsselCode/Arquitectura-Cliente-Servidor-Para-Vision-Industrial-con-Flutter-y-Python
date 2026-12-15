import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../domain/entities/inspection_feature.dart';

Future<({double outer, double inner, double strongest})?> measureDiameter(
  Uint8List bytes,
  InspectionRegion region,
) async {
  final scale = math.min(1.0, 256 / math.max(region.w, region.h));
  final width = (region.w * scale).floor();
  final height = (region.h * scale).floor();
  if (math.min(width, height) < 12) return null;

  final codec = await ui.instantiateImageCodec(bytes);
  final ui.Image image;
  try {
    image = (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawImageRect(
    image,
    ui.Rect.fromLTWH(
      region.x.toDouble(),
      region.y.toDouble(),
      width / scale,
      height / scale,
    ),
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    ui.Paint()..filterQuality = ui.FilterQuality.medium,
  );
  final picture = recorder.endRecording();
  try {
    final crop = await picture.toImage(width, height);
    try {
      final rgba = await crop.toByteData();
      if (rgba == null) return null;
      return compute(_detectDiameter, (
        pixels: rgba.buffer.asUint8List(),
        width: width,
        height: height,
        scale: scale,
      ));
    } finally {
      crop.dispose();
    }
  } finally {
    picture.dispose();
    image.dispose();
  }
}

typedef _Edge = ({int x, int y, double dx, double dy, double strength});
typedef _Ring = ({int radius, double score});

({double outer, double inner, double strongest})? _detectDiameter(
  ({Uint8List pixels, int width, int height, double scale}) crop,
) {
  final (:pixels, :width, :height, :scale) = crop;
  final gray = Float32List(width * height);
  for (var index = 0; index < gray.length; index++) {
    final offset = index * 4;
    gray[index] =
        .299 * pixels[offset] +
        .587 * pixels[offset + 1] +
        .114 * pixels[offset + 2];
  }
  final gradients = <_Edge>[];
  final magnitudes = Float32List(gray.length);
  var peak = 0.0;
  for (var y = 1; y < height - 1; y++) {
    for (var x = 1; x < width - 1; x++) {
      final i = y * width + x;
      final dx = gray[i + 1] - gray[i - 1];
      final dy = gray[i + width] - gray[i - width];
      final strength = math.sqrt(dx * dx + dy * dy);
      if (strength < 8) continue;
      magnitudes[i] = strength;
      peak = math.max(peak, strength);
      gradients.add((
        x: x,
        y: y,
        dx: dx / strength,
        dy: dy / strength,
        strength: strength,
      ));
    }
  }
  final edges = gradients.where((edge) {
    if (edge.strength < peak * .12) return false;
    final step = edge.dy.round() * width + edge.dx.round();
    final i = edge.y * width + edge.x;
    return edge.strength >= magnitudes[i + step] &&
        edge.strength >= magnitudes[i - step];
  }).toList();

  const minRadius = 4;
  final maxRadius = math.min(width, height) ~/ 2;
  final votes = Int32List(width * height);
  // Each edge votes for centers along its normal, for either contrast polarity.
  for (final edge in edges) {
    for (final direction in const [-1, 1]) {
      for (var radius = minRadius; radius <= maxRadius; radius++) {
        final x = (edge.x + direction * radius * edge.dx).round();
        final y = (edge.y + direction * radius * edge.dy).round();
        if (x < 0 || y < 0 || x >= width || y >= height) break;
        votes[y * width + x]++;
      }
    }
  }
  List<_Ring> best = [];
  var bestScore = 0.0;
  for (var attempt = 0; attempt < 48; attempt++) {
    var center = 0;
    for (var i = 1; i < votes.length; i++) {
      if (votes[i] > votes[center]) center = i;
    }
    if (votes[center] < 6) break;
    votes[center] = 0;
    final rings = _ringsAt(edges, center % width, center ~/ width, maxRadius);
    for (final ring in rings) {
      if (ring.score > bestScore) {
        bestScore = ring.score;
        best = rings;
      }
    }
  }
  if (best.isEmpty) return null;
  final outer = best.last;
  final inner = best.length > 1 ? best[best.length - 2] : outer;
  final innerRings = best.where((ring) => ring.radius <= inner.radius);
  final strongest = innerRings.reduce((a, b) => a.score >= b.score ? a : b);
  double diameter(_Ring ring) => (2 * ring.radius / scale * 100).round() / 100;
  return (
    outer: diameter(outer),
    inner: diameter(inner),
    strongest: diameter(strongest),
  );
}

List<_Ring> _ringsAt(List<_Edge> edges, int x, int y, int maxRadius) {
  const sectors = 16;
  final evidence = List.generate(maxRadius + 1, (_) => Float32List(sectors));
  for (final edge in edges) {
    final dx = edge.x - x;
    final dy = edge.y - y;
    final distance = math.sqrt(dx * dx + dy * dy);
    final radius = distance.round();
    if (radius < 3 || radius > maxRadius + 1) continue;
    if ((dx * edge.dx + dy * edge.dy).abs() < distance * .85) continue;
    final angle = math.atan2(dy, dx);
    final sector =
        ((angle + math.pi) * sectors / (2 * math.pi)).floor() % sectors;
    for (
      var bin = math.max(4, radius - 1);
      bin <= math.min(maxRadius, radius + 1);
      bin++
    ) {
      final weight = 1 - .3 * (bin - distance).abs();
      evidence[bin][sector] = math.max(
        evidence[bin][sector],
        edge.strength * weight,
      );
    }
  }
  final rings = <_Ring>[];
  for (var radius = 4; radius <= maxRadius; radius++) {
    final strengths = evidence[radius];
    if (strengths.where((strength) => strength > 0).length < 13) continue;
    final score = strengths.fold(0.0, (sum, value) => sum + value);
    if (rings.isEmpty || radius - rings.last.radius > 3) {
      rings.add((radius: radius, score: score));
    } else if (score >= rings.last.score) {
      rings[rings.length - 1] = (radius: radius, score: score);
    }
  }
  return rings;
}
