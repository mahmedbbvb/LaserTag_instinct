import '../game/detection_settings.dart';
import 'marker_detector.dart';
import 'pose_frame.dart';

/// What the phone decided about one trigger pull.
class ShotAssessment {
  final bool hit;

  /// 'head', 'torso', 'torso-fallback', 'marker' or 'none'.
  final String matched;
  final double confidence;
  final String reason;

  const ShotAssessment({
    required this.hit,
    required this.matched,
    required this.confidence,
    required this.reason,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'hit': hit,
        'matched': matched,
        'conf': double.parse(confidence.toStringAsFixed(3)),
        'reason': reason,
      };

  static ShotAssessment? tryParse(Map<String, dynamic> json) {
    final Object? hit = json['hit'];
    if (hit is! bool) return null;
    return ShotAssessment(
      hit: hit,
      matched: (json['matched'] as String?) ?? 'none',
      confidence: (json['conf'] as num?)?.toDouble() ?? 0,
      reason: (json['reason'] as String?) ?? '',
    );
  }
}

/// The single place that decides hit or miss, so the phone that fires and the
/// host that applies damage always use the same rule.
ShotAssessment assessShot({
  required PoseFrame pose,
  required DetectionResult marker,
  required DetectionSettings settings,
  double aimX = 0.5,
  double aimY = 0.5,
}) {
  if (settings.useMarkerFallback) {
    if (!marker.found) {
      return const ShotAssessment(
        hit: false,
        matched: 'none',
        confidence: 0,
        reason: 'marker not visible',
      );
    }
    if (marker.confidence < settings.minConfidence) {
      return ShotAssessment(
        hit: false,
        matched: 'none',
        confidence: marker.confidence,
        reason: 'marker too weak',
      );
    }
    if (marker.distanceFromCenter > settings.hitTolerance) {
      return ShotAssessment(
        hit: false,
        matched: 'none',
        confidence: marker.confidence,
        reason: 'marker outside crosshair',
      );
    }
    return ShotAssessment(
      hit: true,
      matched: 'marker',
      confidence: marker.confidence,
      reason: 'crosshair on marker',
    );
  }

  if (!pose.poseFound) {
    return const ShotAssessment(
      hit: false,
      matched: 'none',
      confidence: 0,
      reason: 'no body in view',
    );
  }

  final TargetBox? head = pose.head;
  if (head != null && head.contains(aimX, aimY)) {
    return ShotAssessment(
      hit: true,
      matched: 'head',
      confidence: head.confidence,
      reason: 'crosshair inside head box',
    );
  }

  final TargetBox? torso = pose.torso;
  if (torso != null && torso.contains(aimX, aimY)) {
    return ShotAssessment(
      hit: true,
      matched: torso.label,
      confidence: torso.confidence,
      reason: 'crosshair inside torso box',
    );
  }

  return ShotAssessment(
    hit: false,
    matched: 'none',
    confidence: pose.confidence,
    reason: 'crosshair off the body',
  );
}
