import 'dart:math' as math;

import '../game/detection_settings.dart';
import 'luma_chroma_frame.dart';

/// What the colour detector saw in one frame.
class DetectionResult {
  final bool found;

  /// Blob centre, 0..1 across the frame.
  final double centerX;
  final double centerY;

  /// Distance of the blob centre from the middle of the frame, as a fraction
  /// of the frame's short side. 0 means perfectly centred.
  final double distanceFromCenter;

  /// 0..1. Combines how solid the blob is with how big it is.
  final double confidence;

  final int sampleCount;
  final double coverage;

  /// Blob size, 0..1 of the frame.
  final double boxWidth;
  final double boxHeight;

  final int elapsedMicros;

  const DetectionResult({
    required this.found,
    this.centerX = 0.5,
    this.centerY = 0.5,
    this.distanceFromCenter = 1,
    this.confidence = 0,
    this.sampleCount = 0,
    this.coverage = 0,
    this.boxWidth = 0,
    this.boxHeight = 0,
    this.elapsedMicros = 0,
  });

  const DetectionResult.none({this.elapsedMicros = 0})
      : found = false,
        centerX = 0.5,
        centerY = 0.5,
        distanceFromCenter = 1,
        confidence = 0,
        sampleCount = 0,
        coverage = 0,
        boxWidth = 0,
        boxHeight = 0;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'found': found,
        'x': double.parse(centerX.toStringAsFixed(3)),
        'y': double.parse(centerY.toStringAsFixed(3)),
        'dist': double.parse(distanceFromCenter.toStringAsFixed(3)),
        'conf': double.parse(confidence.toStringAsFixed(3)),
      };
}

/// Finds the solid magenta target band in a camera frame.
///
/// Magenta is easy to isolate in YUV: it is the only common colour with both
/// Cr and Cb far above neutral, so no RGB conversion is needed and the scan is
/// a few integer comparisons per sampled pixel.
class MarkerDetector {
  DetectionResult detect(LumaChromaFrame frame, DetectionSettings settings) {
    final stopwatch = Stopwatch()..start();
    final int step = settings.sampleStep < 1 ? 1 : settings.sampleStep;

    int count = 0;
    double sumX = 0;
    double sumY = 0;
    int minX = frame.width;
    int maxX = -1;
    int minY = frame.height;
    int maxY = -1;

    for (int y = 0; y < frame.height; y += step) {
      for (int x = 0; x < frame.width; x += step) {
        if (frame.lumaAt(x, y) < settings.minLuma) continue;
        if (frame.crAt(x, y) < settings.minCr) continue;
        if (frame.cbAt(x, y) < settings.minCb) continue;
        count++;
        sumX += x;
        sumY += y;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }

    stopwatch.stop();
    final int elapsed = stopwatch.elapsedMicroseconds;

    if (count < settings.minBlobSamples || maxX < 0) {
      return DetectionResult.none(elapsedMicros: elapsed);
    }

    final double boxWidthPx = (maxX - minX) + step.toDouble();
    final double boxHeightPx = (maxY - minY) + step.toDouble();
    final double sampledInBox = (boxWidthPx / step) * (boxHeightPx / step);
    final double coverage =
        sampledInBox <= 0 ? 0 : (count / sampledInBox).clamp(0.0, 1.0);

    // A blob that fills its own bounding box is a real target; a scattering of
    // magenta-ish pixels (a pink shirt, a poster) is not.
    final double sizeScore =
        math.min(1.0, count / (settings.minBlobSamples * 2));
    final double confidence = (coverage * sizeScore).clamp(0.0, 1.0);

    final double cx = sumX / count;
    final double cy = sumY / count;
    final double dx = cx - frame.width / 2;
    final double dy = cy - frame.height / 2;
    final double shortSide = math.min(frame.width, frame.height).toDouble();
    final double distance =
        shortSide <= 0 ? 1 : math.sqrt(dx * dx + dy * dy) / shortSide;

    return DetectionResult(
      found: true,
      centerX: (cx / frame.width).clamp(0.0, 1.0),
      centerY: (cy / frame.height).clamp(0.0, 1.0),
      distanceFromCenter: distance,
      confidence: confidence,
      sampleCount: count,
      coverage: coverage,
      boxWidth: (boxWidthPx / frame.width).clamp(0.0, 1.0),
      boxHeight: (boxHeightPx / frame.height).clamp(0.0, 1.0),
      elapsedMicros: elapsed,
    );
  }
}
