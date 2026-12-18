import 'dart:math' as math;

import 'pose_frame.dart';

/// Turns body landmarks into the two boxes a shot can land in.
///
/// This is deliberately pure: the same function is used on the phone and in
/// the unit tests, so the hit geometry can be checked without a camera.
PoseFrame buildPoseFrame(
  Map<String, Landmark> landmarks, {
  required double gate,
  int inferenceMs = 0,
}) {
  if (landmarks.isEmpty) {
    return PoseFrame.empty(inferenceMs: inferenceMs);
  }

  final Landmark? nose = landmarks['nose'];
  final Landmark? leftEye = landmarks['leftEye'];
  final Landmark? rightEye = landmarks['rightEye'];
  final Landmark? leftEar = landmarks['leftEar'];
  final Landmark? rightEar = landmarks['rightEar'];
  final Landmark? leftShoulder = landmarks['leftShoulder'];
  final Landmark? rightShoulder = landmarks['rightShoulder'];
  final Landmark? leftHip = landmarks['leftHip'];
  final Landmark? rightHip = landmarks['rightHip'];

  final List<Landmark> headPoints = <Landmark>[
    if (nose != null && nose.likelihood > 0.3) nose,
    if (leftEye != null && leftEye.likelihood > 0.3) leftEye,
    if (rightEye != null && rightEye.likelihood > 0.3) rightEye,
    if (leftEar != null && leftEar.likelihood > 0.3) leftEar,
    if (rightEar != null && rightEar.likelihood > 0.3) rightEar,
  ];

  TargetBox? head;
  if (headPoints.length >= 2) {
    double minX = headPoints.first.x;
    double maxX = headPoints.first.x;
    double minY = headPoints.first.y;
    double maxY = headPoints.first.y;
    double likelihoodSum = 0;
    for (final Landmark p in headPoints) {
      minX = math.min(minX, p.x);
      maxX = math.max(maxX, p.x);
      minY = math.min(minY, p.y);
      maxY = math.max(maxY, p.y);
      likelihoodSum += p.likelihood;
    }
    // Ears and eyes are not the whole head: grow the box outwards.
    final double w = math.max(maxX - minX, 0.04);
    final double h = math.max(maxY - minY, 0.04);
    head = _clamped(
      left: minX - w * 0.35,
      top: minY - h * 0.55,
      right: maxX + w * 0.35,
      bottom: maxY + h * 0.45,
      confidence: likelihoodSum / headPoints.length,
      label: 'head',
    );
  }

  final List<Landmark> used = <Landmark>[];
  TargetBox? torso;
  final bool shouldersVisible = leftShoulder != null &&
      rightShoulder != null &&
      leftShoulder.likelihood > 0.2 &&
      rightShoulder.likelihood > 0.2;

  if (shouldersVisible) {
    final double shoulderWidth =
        (rightShoulder.x - leftShoulder.x).abs();
    if (shoulderWidth > 0.02) {
      final double shoulderY = math.min(leftShoulder.y, rightShoulder.y);
      final double left = math.min(leftShoulder.x, rightShoulder.x) -
          shoulderWidth * 0.18;
      final double right = math.max(leftShoulder.x, rightShoulder.x) +
          shoulderWidth * 0.18;

      double bottom;
      if (leftHip != null &&
          rightHip != null &&
          leftHip.likelihood > 0.2 &&
          rightHip.likelihood > 0.2) {
        final double hipY = math.max(leftHip.y, rightHip.y);
        bottom = hipY + (hipY - shoulderY).abs() * 0.08;
        used.addAll(<Landmark>[leftHip, rightHip]);
      } else {
        // No hips in frame: a torso is roughly 1.5 shoulder widths long.
        bottom = shoulderY + shoulderWidth * 1.5;
      }

      used.addAll(<Landmark>[leftShoulder, rightShoulder]);
      if (head != null) used.addAll(headPoints);

      final double confidence =
          used.isEmpty ? 0 : used.map((Landmark p) => p.likelihood).reduce((a, b) => a + b) / used.length;

      torso = _clamped(
        left: left,
        top: shoulderY - 0.02,
        right: right,
        bottom: bottom,
        confidence: confidence,
        label: 'torso',
      );
    }
  }

  double confidence = 0;
  if (used.isNotEmpty) {
    confidence =
        used.map((Landmark p) => p.likelihood).reduce((a, b) => a + b) /
            used.length;
  } else if (headPoints.isNotEmpty) {
    confidence =
        headPoints.map((Landmark p) => p.likelihood).reduce((a, b) => a + b) /
            headPoints.length;
  }

  // Weak landmarks: do not call the shot a miss, use a generous fixed box.
  if (confidence < gate || torso == null) {
    return PoseFrame(
      poseFound: true,
      head: null,
      torso: _clamped(
        left: 0.28,
        top: 0.20,
        right: 0.72,
        bottom: 0.90,
        confidence: confidence,
        label: 'torso-fallback',
      ),
      confidence: confidence,
      usedFallbackTorso: true,
      inferenceMs: inferenceMs,
      landmarks: landmarks,
    );
  }

  return PoseFrame(
    poseFound: true,
    head: head,
    torso: torso,
    confidence: confidence,
    usedFallbackTorso: false,
    inferenceMs: inferenceMs,
    landmarks: landmarks,
  );
}

TargetBox _clamped({
  required double left,
  required double top,
  required double right,
  required double bottom,
  required double confidence,
  required String label,
}) {
  return TargetBox(
    left: left.clamp(0.0, 1.0),
    top: top.clamp(0.0, 1.0),
    right: right.clamp(0.0, 1.0),
    bottom: bottom.clamp(0.0, 1.0),
    confidence: confidence,
    label: label,
  );
}
