import 'package:flutter_test/flutter_test.dart';
import 'package:laser_tag/detect/hit_test.dart';
import 'package:laser_tag/detect/marker_detector.dart';
import 'package:laser_tag/detect/pose_frame.dart';
import 'package:laser_tag/detect/target_boxes.dart';
import 'package:laser_tag/game/detection_settings.dart';

/// A person standing in the middle of the frame, everything confident.
Map<String, Landmark> confidentPerson() {
  return <String, Landmark>{
    'nose': const Landmark(x: 0.50, y: 0.22, likelihood: 0.92),
    'leftEye': const Landmark(x: 0.47, y: 0.20, likelihood: 0.90),
    'rightEye': const Landmark(x: 0.53, y: 0.20, likelihood: 0.90),
    'leftEar': const Landmark(x: 0.44, y: 0.21, likelihood: 0.80),
    'rightEar': const Landmark(x: 0.56, y: 0.21, likelihood: 0.80),
    'leftShoulder': const Landmark(x: 0.38, y: 0.38, likelihood: 0.88),
    'rightShoulder': const Landmark(x: 0.62, y: 0.38, likelihood: 0.88),
    'leftHip': const Landmark(x: 0.42, y: 0.68, likelihood: 0.75),
    'rightHip': const Landmark(x: 0.58, y: 0.68, likelihood: 0.75),
  };
}

void main() {
  const DetectionSettings settings = DetectionSettings();

  group('target boxes', () {
    test('confident landmarks produce a head box and a torso box', () {
      final PoseFrame frame = buildPoseFrame(confidentPerson(), gate: 0.55);

      expect(frame.poseFound, isTrue);
      expect(frame.usedFallbackTorso, isFalse);
      expect(frame.confidence, greaterThan(0.7));

      final TargetBox head = frame.head!;
      expect(head.contains(0.5, 0.22), isTrue, reason: 'nose is in the head box');

      final TargetBox torso = frame.torso!;
      expect(torso.contains(0.5, 0.5), isTrue, reason: 'chest is in the torso box');
      expect(torso.contains(0.5, 0.66), isTrue, reason: 'belly is in the torso box');
      expect(torso.contains(0.05, 0.5), isFalse, reason: 'the wall is not');
    });

    test('weak landmarks fall back to the generous fixed box', () {
      final Map<String, Landmark> weak = confidentPerson().map(
        (String key, Landmark value) => MapEntry<String, Landmark>(
          key,
          Landmark(x: value.x, y: value.y, likelihood: 0.18),
        ),
      );

      final PoseFrame frame = buildPoseFrame(weak, gate: 0.55);

      expect(frame.poseFound, isTrue);
      expect(frame.usedFallbackTorso, isTrue);
      expect(frame.head, isNull);
      final TargetBox torso = frame.torso!;
      expect(torso.label, 'torso-fallback');
      expect(torso.contains(0.5, 0.5), isTrue);
      expect(torso.contains(0.35, 0.85), isTrue);
      expect(torso.contains(0.9, 0.5), isFalse);
    });

    test('no landmarks means no pose', () {
      final PoseFrame frame =
          buildPoseFrame(<String, Landmark>{}, gate: 0.55);
      expect(frame.poseFound, isFalse);
      expect(frame.hasTarget, isFalse);
    });
  });

  group('hit test', () {
    test('crosshair on the torso is a hit', () {
      final PoseFrame frame = buildPoseFrame(confidentPerson(), gate: 0.55);
      final ShotAssessment shot = assessShot(
        pose: frame,
        marker: const DetectionResult.none(),
        settings: settings,
      );

      expect(shot.hit, isTrue);
      expect(shot.matched, 'torso');
    });

    test('crosshair on the head is a hit on the head', () {
      final PoseFrame frame = buildPoseFrame(confidentPerson(), gate: 0.55);
      final ShotAssessment shot = assessShot(
        pose: frame,
        marker: const DetectionResult.none(),
        settings: settings,
        aimY: 0.22,
      );

      expect(shot.hit, isTrue);
      expect(shot.matched, 'head');
    });

    test('crosshair in the corner is a miss', () {
      final PoseFrame frame = buildPoseFrame(confidentPerson(), gate: 0.55);
      final ShotAssessment shot = assessShot(
        pose: frame,
        marker: const DetectionResult.none(),
        settings: settings,
        aimX: 0.05,
        aimY: 0.9,
      );

      expect(shot.hit, isFalse);
      expect(shot.matched, 'none');
    });

    test('weak pose still allows a hit through the fallback box', () {
      final Map<String, Landmark> weak = confidentPerson().map(
        (String key, Landmark value) => MapEntry<String, Landmark>(
          key,
          Landmark(x: value.x, y: value.y, likelihood: 0.1),
        ),
      );
      final PoseFrame frame = buildPoseFrame(weak, gate: 0.55);
      final ShotAssessment shot = assessShot(
        pose: frame,
        marker: const DetectionResult.none(),
        settings: settings,
      );

      expect(shot.hit, isTrue);
      expect(shot.matched, 'torso-fallback');
    });

    test('nothing in view is a miss, not a hit', () {
      final ShotAssessment shot = assessShot(
        pose: const PoseFrame.empty(),
        marker: const DetectionResult.none(),
        settings: settings,
      );

      expect(shot.hit, isFalse);
      expect(shot.reason, 'no body in view');
    });

    test('marker fallback: a centred strong marker is a hit', () {
      final ShotAssessment shot = assessShot(
        pose: const PoseFrame.empty(),
        marker: const DetectionResult(
          found: true,
          centerX: 0.5,
          centerY: 0.5,
          distanceFromCenter: 0.04,
          confidence: 0.8,
        ),
        settings: const DetectionSettings(useMarkerFallback: true),
      );

      expect(shot.hit, isTrue);
      expect(shot.matched, 'marker');
    });

    test('marker fallback: a marker away from the crosshair is a miss', () {
      final ShotAssessment shot = assessShot(
        pose: const PoseFrame.empty(),
        marker: const DetectionResult(
          found: true,
          centerX: 0.9,
          centerY: 0.5,
          distanceFromCenter: 0.4,
          confidence: 0.8,
        ),
        settings: const DetectionSettings(useMarkerFallback: true),
      );

      expect(shot.hit, isFalse);
      expect(shot.reason, 'marker outside crosshair');
    });
  });
}
