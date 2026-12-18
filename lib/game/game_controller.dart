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

  /// The player this phone says its shots are aimed at, picked on the game
  /// screen. Null means nothing picked yet.
  String? selectedTargetId;

  /// The camera can see that somebody is there, but with three or four players
  /// it cannot tell which body it saw. So the player picks the target on the
  /// screen (the colour chips on the right edge) and every shot this phone
  /// sends carries that player's id. With two players there is only one
  /// choice and the chips are hidden.
  void selectTarget(String id) {
    final MatchState? match = state;
    if (match == null || id == myId) return;
    if (!match.players.containsKey(id)) return;
    selectedTargetId = id;
    notifyListeners();
  }

  /// Who a shot is aimed at.
  ///
  /// The picked player if they are still standing, otherwise the first other
  /// player still alive, so a shot never silently lands on nobody. The debug
  /// readout shows which one it is and whether it was picked or fell back.
  String? resolveTargetId() {
    final MatchState? match = state;
    if (match == null) return null;
    final List<String> alive = match
        .othersOf(myId)
        .where((String id) => match.players[id]!.alive)
        .toList();
    if (alive.isEmpty) return null;
    final String? picked = selectedTargetId;
    if (picked != null && alive.contains(picked)) return picked;
    return alive.first;
  }

  /// True when [resolveTargetId] returned a player the player picked himself,
  /// not the fallback. Drives the readout, so the fallback is never silent.
  bool get targetWasPicked {
    final String? picked = selectedTargetId;
    final String? target = resolveTargetId();
    return picked != null && target == picked;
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
