import 'package:flutter/foundation.dart';

import '../detect/hit_test.dart';
import '../detect/marker_detector.dart';
import '../detect/pose_frame.dart';
import 'detection_settings.dart';
import 'match_state.dart';

enum LinkState { idle, waitingForGuest, connecting, connected, failed }

/// What the screen should play or flash after a shot was decided.
class ShotFeedback {
  final bool hit;
  final String matched;
  final bool byMe;
  final String reason;
  final int seq;

  const ShotFeedback({
    required this.hit,
    required this.matched,
    required this.byMe,
    required this.reason,
    required this.seq,
  });
}

/// Shared behaviour for the host and the guest.
///
/// The host owns [state] and is the only side that changes it; the guest
/// replaces its copy with whatever the host sends, so both phones always agree.
abstract class GameController extends ChangeNotifier {
  GameController({required this.settings});

  DetectionSettings settings;

  MatchState? state;
  String myId = 'p1';
  LinkState link = LinkState.idle;
  String? statusLine;
  String? errorMessage;
  int pingMs = -1;

  PoseFrame? pose;
  DetectionResult marker = const DetectionResult.none();
  DateTime? lastPoseAt;
  ShotAssessment? lastShot;
  int shotSeq = 0;

  void Function(ShotFeedback feedback)? onFeedback;
  void Function()? onTrigger;

  bool _disposed = false;

  bool get connected => link == LinkState.connected;
  bool get isHost => myId == 'p1';

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void updateTracking({PoseFrame? poseFrame, DetectionResult? markerResult}) {
    if (poseFrame != null) {
      pose = poseFrame;
      lastPoseAt = DateTime.now();
    }
    if (markerResult != null) marker = markerResult;
  }

  ShotAssessment assessNow() => assessShot(
        pose: pose ?? const PoseFrame.empty(),
        marker: marker,
        settings: settings,
      );

  Future<void> fire();
  Future<void> requestStart();
  Future<void> requestRematch();
  Future<void> shutdown();
}
