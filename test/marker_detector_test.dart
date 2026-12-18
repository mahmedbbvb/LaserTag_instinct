import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:laser_tag/detect/luma_chroma_frame.dart';
import 'package:laser_tag/detect/marker_detector.dart';
import 'package:laser_tag/game/detection_settings.dart';

/// Builds a plain YUV420 frame: a dark grey room, then optional magenta.
LumaChromaFrame buildFrame({
  int width = 320,
  int height = 180,
  int luma = 40,
  int cb = 128,
  int cr = 128,
  void Function(Uint8List y, Uint8List u, Uint8List v)? paint,
}) {
  final Uint8List yPlane = Uint8List(width * height)..fillRange(0, width * height, luma);
  final Uint8List uPlane = Uint8List((width ~/ 2) * (height ~/ 2))
    ..fillRange(0, (width ~/ 2) * (height ~/ 2), cb);
  final Uint8List vPlane = Uint8List((width ~/ 2) * (height ~/ 2))
    ..fillRange(0, (width ~/ 2) * (height ~/ 2), cr);
  paint?.call(yPlane, uPlane, vPlane);
  return LumaChromaFrame.separate(
    width: width,
    height: height,
    luma: yPlane,
    lumaRowStride: width,
    cb: uPlane,
    cr: vPlane,
    chromaRowStride: width ~/ 2,
  );
}

/// Paints the values a real magenta screen produces in YUV.
void paintMagenta(
  Uint8List y,
  Uint8List u,
  Uint8List v, {
  required int frameWidth,
  required int frameHeight,
  required int left,
  required int top,
  required int right,
  required int bottom,
}) {
  for (int row = top; row < bottom; row++) {
    for (int col = left; col < right; col++) {
      y[row * frameWidth + col] = 105; // magenta luma
    }
  }
  for (int row = top ~/ 2; row < bottom ~/ 2; row++) {
    for (int col = left ~/ 2; col < right ~/ 2; col++) {
      final int index = row * (frameWidth ~/ 2) + col;
      u[index] = 212; // Cb
      v[index] = 235; // Cr
    }
  }
}

void main() {
  final MarkerDetector detector = MarkerDetector();
  const DetectionSettings settings = DetectionSettings();

  test('a room with no magenta finds nothing', () {
    final DetectionResult result = detector.detect(buildFrame(), settings);
    expect(result.found, isFalse);
    expect(result.confidence, 0);
  });

  test('a centred magenta band is found and reported as centred', () {
    final LumaChromaFrame frame = buildFrame(
      paint: (Uint8List y, Uint8List u, Uint8List v) => paintMagenta(
        y,
        u,
        v,
        frameWidth: 320,
        frameHeight: 180,
        left: 100,
        top: 60,
        right: 220,
        bottom: 120,
      ),
    );
    final DetectionResult result = detector.detect(frame, settings);

    expect(result.found, isTrue);
    expect(result.centerX, closeTo(0.5, 0.05));
    expect(result.centerY, closeTo(0.5, 0.06));
    expect(result.distanceFromCenter, lessThan(0.08));
    expect(result.confidence, greaterThan(0.7));
    expect(result.sampleCount, greaterThan(settings.minBlobSamples));
  });

  test('a band on the right is reported on the right', () {
    final LumaChromaFrame frame = buildFrame(
      paint: (Uint8List y, Uint8List u, Uint8List v) => paintMagenta(
        y,
        u,
        v,
        frameWidth: 320,
        frameHeight: 180,
        left: 240,
        top: 70,
        right: 300,
        bottom: 110,
      ),
    );
    final DetectionResult result = detector.detect(frame, settings);

    expect(result.found, isTrue);
    expect(result.centerX, greaterThan(0.7));
    expect(result.distanceFromCenter, greaterThan(0.2));
  });

  test('scattered magenta-ish pixels are not a target', () {
    final LumaChromaFrame frame = buildFrame(
      paint: (Uint8List y, Uint8List u, Uint8List v) {
        // A pink shirt: sparse specks spread over a large area.
        for (int row = 20; row < 160; row += 6) {
          for (int col = 20; col < 300; col += 6) {
            y[row * 320 + col] = 105;
            final int index = (row ~/ 2) * 160 + (col ~/ 2);
            u[index] = 212;
            v[index] = 235;
          }
        }
      },
    );
    final DetectionResult result = detector.detect(frame, settings);

    expect(result.found, isTrue, reason: 'the pixels are found');
    expect(result.confidence, lessThan(settings.minConfidence),
        reason: 'but the blob is not solid enough to trust');
  });

  test('a dark frame is ignored even when the colour is right', () {
    final LumaChromaFrame frame = buildFrame(
      luma: 12,
      paint: (Uint8List y, Uint8List u, Uint8List v) {
        // The right colour, but almost no light reaching the sensor.
        for (int row = 30; row < 60; row++) {
          for (int col = 50; col < 110; col++) {
            final int index = row * 160 + col;
            u[index] = 212;
            v[index] = 235;
          }
        }
      },
    );
    final DetectionResult result = detector.detect(frame, settings);

    expect(result.found, isFalse);
  });

  test('an interleaved NV21 frame reads the same as a split frame', () {
    const int width = 160;
    const int height = 90;
    final Uint8List y = Uint8List(width * height)..fillRange(0, width * height, 40);
    final Uint8List vu = Uint8List(width * height ~/ 2);
    for (int i = 0; i < vu.length; i += 2) {
      vu[i] = 128; // V
      vu[i + 1] = 128; // U
    }
    // Magenta block: V then U for each chroma sample.
    for (int row = 30; row < 60; row++) {
      for (int col = 60; col < 100; col++) {
        y[row * width + col] = 105;
      }
    }
    for (int row = 15; row < 30; row++) {
      for (int col = 30; col < 50; col++) {
        final int index = row * width + col * 2;
        vu[index] = 235; // V = Cr
        vu[index + 1] = 212; // U = Cb
      }
    }

    final DetectionResult result = detector.detect(
      LumaChromaFrame.interleaved(
        width: width,
        height: height,
        luma: y,
        lumaRowStride: width,
        chroma: vu,
        chromaRowStride: width,
      ),
      settings,
    );

    expect(result.found, isTrue);
    expect(result.centerX, closeTo(0.5, 0.1));
  });
}
