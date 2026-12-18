import 'dart:async';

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
  final int damage;
  final String targetId;

  const ShotFeedback({
    required this.hit,
    required this.matched,
    required this.byMe,
    required this.reason,
    required this.seq,
    this.damage = 0,
    this.targetId = '',
  });
}

/// Shared behaviour for the host and the guests.
///
/// The host owns [state] and is the only side that changes it; guests replace
/// their copy with whatever the host sends, so every phone always agrees.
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

  /// Ammo and grenades live on the phone that owns them; they are not part of
  /// the shared match, because only this player spends them.
  int ammo = 0;
  int grenades = 0;
  bool reloading = false;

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

  /// Who a shot is aimed at.
  ///
  /// With two players this is unambiguous: the other one. With three or four,
  /// this phone cannot yet tell which body its camera saw, so it takes the
  /// first other player still alive and the debug readout says so. This is the
  /// single place to change once the per-player colour band is decided.
  String? resolveTargetId() {
    final MatchState? match = state;
    if (match == null) return null;
    final List<String> alive = match
        .othersOf(myId)
        .where((String id) => match.players[id]!.alive)
        .toList();
    if (alive.isEmpty) return null;
    return alive.first;
  }

  Future<void> fire();
  Future<void> throwGrenade();
  Future<void> requestHeal(int amount);
  Future<void> setReady(bool ready);
  Future<void> chooseWeapon(String weaponId);
  Future<void> requestStart();
  Future<void> requestNextRound();
  Future<void> requestRematch();
  Future<void> shutdown();
}
