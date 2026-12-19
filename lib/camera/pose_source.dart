import 'dart:async';
import 'dart:ui' show Size;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../detect/luma_chroma_frame.dart';
import '../detect/marker_detector.dart';
import '../detect/pose_frame.dart';
import '../detect/target_boxes.dart';
import '../game/detection_settings.dart';

/// Owns the camera stream and runs detection on it.
///
/// Pose detection is the normal path. The colour marker detector is kept for
/// dark rooms and is only used when the fallback toggle is on.
class PoseSource {
  PoseSource({required this.controller, required this.settings});

  final CameraController controller;
  DetectionSettings settings;

  final ValueNotifier<PoseFrame?> pose = ValueNotifier<PoseFrame?>(null);
  final ValueNotifier<DetectionResult?> marker =
      ValueNotifier<DetectionResult?>(null);
  final ValueNotifier<double> framesPerSecond = ValueNotifier<double>(0);
  final ValueNotifier<DateTime?> lastPoseAt = ValueNotifier<DateTime?>(null);
  final ValueNotifier<String?> lastError = ValueNotifier<String?>(null);

  /// Consecutive detection failures. A device where the pose model cannot run
  /// keeps failing here, and the screen switches to the colour fallback.
  final ValueNotifier<int> consecutiveFailures = ValueNotifier<int>(0);

  final MarkerDetector _markerDetector = MarkerDetector();
  PoseDetector? _poseDetector;

  bool _busy = false;
  bool _running = false;
  int _frames = 0;
  int _fpsWindowStart = 0;
  final Stopwatch _clock = Stopwatch()..start();

  /// True when the camera hands us landscape frames that must be swapped to
  /// reach the upright frame the player sees.
  bool get swapsAxes {
    final int orientation = controller.description.sensorOrientation;
    return orientation == 90 || orientation == 270;
  }

  Future<void> start() async {
    if (_running) return;
    _running = true;
    _poseDetector = PoseDetector(
      options: PoseDetectorOptions(
        mode: PoseDetectionMode.stream,
        model: PoseDetectionModel.base,
      ),
    );
    await controller.startImageStream(_onFrame);
  }

  Future<void> stop() async {
    if (!_running) return;
    _running = false;
    try {
      await controller.stopImageStream();
    } catch (_) {
      // The camera may already be closing.
    }
    await _poseDetector?.close();
    _poseDetector = null;
  }

  Future<void> _onFrame(CameraImage image) async {
    if (_busy || !_running) return;
    _busy = true;
    final Stopwatch frameClock = Stopwatch()..start();
    try {
      if (settings.useMarkerFallback) {
        final DetectionResult result = _markerDetector.detect(
          _frameFromCameraImage(image),
          settings,
        );
        marker.value = result;
      } else {
        await _detectPose(image);
        // One good frame clears the streak. The streak is what tells the game
        // screen that the pose model is not running on this phone at all, so it
        // has to survive until a frame actually succeeds; clearing it before
        // every attempt meant it could never climb past one, and the automatic
        // switch to the colour fallback never happened.
        consecutiveFailures.value = 0;
      }
      _frames++;
      if (_fpsWindowStart == 0) _fpsWindowStart = _clock.elapsedMilliseconds;
      final int elapsed = _clock.elapsedMilliseconds - _fpsWindowStart;
      if (elapsed >= 1000) {
        framesPerSecond.value = _frames * 1000 / elapsed;
        _frames = 0;
        _fpsWindowStart = _clock.elapsedMilliseconds;
      }
    } catch (e) {
      lastError.value = '$e';
      consecutiveFailures.value = consecutiveFailures.value + 1;
    } finally {
      frameClock.stop();
      _busy = false;
    }
  }

  Future<void> _detectPose(CameraImage image) async {
    final PoseDetector? detector = _poseDetector;
    if (detector == null) return;

    final InputImage input = InputImage.fromBytes(
      bytes: _toNv21(image),
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: _rotationFor(controller.description.sensorOrientation),
        format: InputImageFormat.nv21,
        bytesPerRow: image.width,
      ),
    );

    final Stopwatch modelClock = Stopwatch()..start();
    final List<Pose> poses = await detector.processImage(input);
    modelClock.stop();

    if (poses.isEmpty) {
      pose.value = PoseFrame.empty(inferenceMs: modelClock.elapsedMilliseconds);
      return;
    }

    final Pose best = _largestPose(poses);
    final Map<String, Landmark> landmarks = _normalise(best, image);
    pose.value = buildPoseFrame(
      landmarks,
      gate: settings.poseGate,
      inferenceMs: modelClock.elapsedMilliseconds,
    );
    lastPoseAt.value = DateTime.now();
  }

  Pose _largestPose(List<Pose> poses) {
    Pose best = poses.first;
    double bestSpan = -1;
    for (final Pose candidate in poses) {
      double minX = 1, maxX = 0, minY = 1, maxY = 0;
      for (final PoseLandmark landmark in candidate.landmarks.values) {
        if (landmark.likelihood < 0.3) continue;
        if (landmark.x < minX) minX = landmark.x;
        if (landmark.x > maxX) maxX = landmark.x;
        if (landmark.y < minY) minY = landmark.y;
        if (landmark.y > maxY) maxY = landmark.y;
      }
      final double span = (maxX - minX) * (maxY - minY);
      if (span > bestSpan) {
        bestSpan = span;
        best = candidate;
      }
    }
    return best;
  }

  Map<String, Landmark> _normalise(Pose pose, CameraImage image) {
    final bool rotated = settings.poseCoordsRotated && swapsAxes;
    final double width = rotated ? image.height.toDouble() : image.width.toDouble();
    final double height = rotated ? image.width.toDouble() : image.height.toDouble();
    final Map<String, Landmark> result = <String, Landmark>{};

    void put(String key, PoseLandmarkType type) {
      final PoseLandmark? landmark = pose.landmarks[type];
      if (landmark == null) return;
      result[key] = Landmark(
        x: (landmark.x / width).clamp(0.0, 1.0),
        y: (landmark.y / height).clamp(0.0, 1.0),
        likelihood: landmark.likelihood,
      );
    }

    put('nose', PoseLandmarkType.nose);
    put('leftEye', PoseLandmarkType.leftEye);
    put('rightEye', PoseLandmarkType.rightEye);
    put('leftEar', PoseLandmarkType.leftEar);
    put('rightEar', PoseLandmarkType.rightEar);
    put('leftShoulder', PoseLandmarkType.leftShoulder);
    put('rightShoulder', PoseLandmarkType.rightShoulder);
    put('leftElbow', PoseLandmarkType.leftElbow);
    put('rightElbow', PoseLandmarkType.rightElbow);
    put('leftWrist', PoseLandmarkType.leftWrist);
    put('rightWrist', PoseLandmarkType.rightWrist);
    put('leftHip', PoseLandmarkType.leftHip);
    put('rightHip', PoseLandmarkType.rightHip);
    put('leftKnee', PoseLandmarkType.leftKnee);
    put('rightKnee', PoseLandmarkType.rightKnee);
    return result;
  }

  InputImageRotation _rotationFor(int sensorOrientation) {
    switch (sensorOrientation) {
      case 90:
        return InputImageRotation.rotation90deg;
      case 180:
        return InputImageRotation.rotation180deg;
      case 270:
        return InputImageRotation.rotation270deg;
      default:
        return InputImageRotation.rotation0deg;
    }
  }

  /// ML Kit on Android wants one NV21 buffer: the luma plane followed by
  /// interleaved VU chroma.
  Uint8List _toNv21(CameraImage image) {
    final int width = image.width;
    final int height = image.height;
    final int frameSize = width * height;
    final Uint8List out = Uint8List(frameSize + frameSize ~/ 2);

    final Plane lumaPlane = image.planes[0];
    final int lumaRowStride = lumaPlane.bytesPerRow;
    int position = 0;
    if (lumaRowStride == width) {
      out.setRange(0, frameSize, lumaPlane.bytes);
      position = frameSize;
    } else {
      for (int row = 0; row < height; row++) {
        final int start = row * lumaRowStride;
        out.setRange(position, position + width, lumaPlane.bytes, start);
        position += width;
      }
    }

    if (image.planes.length < 3) {
      final Plane packed = image.planes[1];
      final int copyLength = (frameSize ~/ 2).clamp(0, packed.bytes.length);
      out.setRange(position, position + copyLength, packed.bytes);
      return out;
    }

    final Plane uPlane = image.planes[1];
    final Plane vPlane = image.planes[2];
    final int uvRowStride = uPlane.bytesPerRow;
    final int uvPixelStride = uPlane.bytesPerPixel ?? 1;

    for (int row = 0; row < height ~/ 2; row++) {
      for (int col = 0; col < width ~/ 2; col++) {
        final int uvIndex = row * uvRowStride + col * uvPixelStride;
        if (uvIndex >= vPlane.bytes.length || uvIndex >= uPlane.bytes.length) {
          continue;
        }
        out[position++] = vPlane.bytes[uvIndex];
        out[position++] = uPlane.bytes[uvIndex];
      }
    }
    return out;
  }

  LumaChromaFrame _frameFromCameraImage(CameraImage image) {
    final Plane lumaPlane = image.planes[0];
    if (image.planes.length >= 3) {
      return LumaChromaFrame.separate(
        width: image.width,
        height: image.height,
        luma: lumaPlane.bytes,
        lumaRowStride: lumaPlane.bytesPerRow,
        cb: image.planes[1].bytes,
        cr: image.planes[2].bytes,
        chromaRowStride: image.planes[1].bytesPerRow,
        chromaPixelStride: image.planes[1].bytesPerPixel ?? 1,
      );
    }
    return LumaChromaFrame.interleaved(
      width: image.width,
      height: image.height,
      luma: lumaPlane.bytes,
      lumaRowStride: lumaPlane.bytesPerRow,
      chroma: image.planes[1].bytes,
      chromaRowStride: image.planes[1].bytesPerRow,
    );
  }

  void dispose() {
    consecutiveFailures.dispose();
    pose.dispose();
    marker.dispose();
    framesPerSecond.dispose();
    lastPoseAt.dispose();
    lastError.dispose();
  }
}
