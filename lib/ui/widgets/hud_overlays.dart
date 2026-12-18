import 'package:flutter/material.dart';

import '../../detect/hit_test.dart';
import '../../detect/pose_frame.dart';
import '../../game/game_controller.dart';
import '../../game/match_state.dart';
import '../strings.dart';
import '../theme.dart';

/// The two small pieces of the game screen that tell a player what the phone is
/// actually judging: the numbers behind a hit, and who the shots land on.
///
/// Both are drawn from the same [GameController] the shot itself reads, so what
/// is on the screen is what the game decided.

/// The numbers behind a hit, in English and monospace, on the screen while you
/// play.
class DetectionReadout extends StatelessWidget {
  const DetectionReadout({super.key, required this.controller});

  final GameController controller;

  /// The same pose boxes, the same aim test and the same target the shot
  /// itself uses, so nothing here can drift away from what the game decided.
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) => _readout(),
    );
  }

  Widget _readout() {
    final MatchState? state = controller.state;
    if (state == null) return const SizedBox.shrink();
    final PoseFrame? pose = controller.pose;
    final ShotAssessment shot = controller.assessNow();
    final String target = controller.resolveTargetId() ?? 'none';
    final String targetName = state.players[target]?.name ?? target;
    final String poseLine = pose == null
        ? 'POSE  no frame yet'
        : 'POSE  ${pose.confidence.toStringAsFixed(2)}'
            '  head ${pose.head == null ? '-' : 'y'}'
            '  torso ${pose.torso == null ? '-' : 'y'}'
            '${pose.usedFallbackTorso ? '  fallback' : ''}'
            '  ${pose.inferenceMs}ms';
    final String aimLine = 'AIM   ${shot.matched}  '
        '${shot.hit ? 'INSIDE' : 'outside'}  ${shot.confidence.toStringAsFixed(2)}';
    final String markerLine = controller.settings.useMarkerFallback
        ? 'MARK  ${controller.marker.found ? controller.marker.confidence.toStringAsFixed(2) : 'none'}'
            '${controller.marker.found ? '  seen' : ''}'
        : 'MARK  off (pose only)';
    final String targetLine = 'TGT   $targetName  '
        '${controller.targetWasPicked ? 'picked' : 'auto'}'
        '${controller.pingMs >= 0 ? '  ${controller.pingMs}ms' : ''}';

    return Positioned(
      left: 14,
      top: 64,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final String line in <String>[
                poseLine,
                aimLine,
                markerLine,
                targetLine,
              ])
                Text(line, style: kMono.copyWith(fontSize: 9.5)),
            ],
          ),
        ),
      ),
    );
  }

  /// Who this phone's shots land on. Two players means one possible answer, so
  /// the chips only appear once there are three or more.
}

/// Who this phone's shots land on. Two players means one possible answer, so
/// the chips only appear once there are three or more.
class TargetChips extends StatelessWidget {
  const TargetChips({super.key, required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) => _chips(),
    );
  }

  Widget _chips() {
    final MatchState? match = controller.state;
    if (match == null) return const SizedBox.shrink();
    final List<String> others = match
        .othersOf(controller.myId)
        .where((String id) => match.players[id]!.alive)
        .toList();
    if (others.length < 2) return const SizedBox.shrink();
    final String? target = controller.resolveTargetId();
    return Positioned(
      right: 8,
      top: 0,
      bottom: 0,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Text(Ar.target, style: kMono.copyWith(fontSize: 10)),
            const SizedBox(height: 6),
            for (final String id in others)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _chip(match, id, selected: id == target),
              ),
          ],
        ),
      ),
    );
  }

  Widget _chip(MatchState match, String id, {required bool selected}) {
    final PlayerScore player = match.players[id]!;
    final Color color = kPlayerColors[player.colorIndex % kPlayerColors.length];
    return Material(
      color: Colors.black.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => controller.selectTarget(id),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? color : color.withValues(alpha: 0.35),
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(
                player.name,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? Colors.white : AppColors.textDim,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
