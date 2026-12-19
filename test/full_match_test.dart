import 'package:flutter_test/flutter_test.dart';
import 'package:laser_tag/detect/pose_frame.dart';
import 'package:laser_tag/detect/target_boxes.dart';
import 'package:laser_tag/game/client_controller.dart';
import 'package:laser_tag/game/game_config.dart';
import 'package:laser_tag/game/host_controller.dart';
import 'package:laser_tag/game/match_state.dart';

Map<String, Landmark> personInView() => <String, Landmark>{
      'nose': const Landmark(x: 0.50, y: 0.22, likelihood: 0.92),
      'leftEye': const Landmark(x: 0.47, y: 0.20, likelihood: 0.90),
      'rightEye': const Landmark(x: 0.53, y: 0.20, likelihood: 0.90),
      'leftShoulder': const Landmark(x: 0.38, y: 0.38, likelihood: 0.88),
      'rightShoulder': const Landmark(x: 0.62, y: 0.38, likelihood: 0.88),
      'leftHip': const Landmark(x: 0.42, y: 0.68, likelihood: 0.80),
      'rightHip': const Landmark(x: 0.58, y: 0.68, likelihood: 0.80),
    };

Future<void> settle([int milliseconds = 250]) =>
    Future<void>.delayed(Duration(milliseconds: milliseconds));

/// A whole match, not one shot: two rounds won by the same player, the score
/// kept, health refilled between rounds, and the rematch starting clean. This
/// is the path a real game takes, over real sockets.
void main() {
  test('a match runs to two round wins, then a rematch starts clean', () async {
    final HostController host =
        HostController(roomName: 'Mohamed', roomCode: '7788');
    await host.start();

    final ClientController guest = ClientController();
    expect(
      await guest.connect(
        address: '127.0.0.1',
        port: host.port,
        code: '7788',
        name: 'Ali',
      ),
      isTrue,
    );
    await settle();

    Future<void> guestWinsRound() async {
      guest.updateTracking(
        poseFrame: buildPoseFrame(personInView(), gate: 0.55),
      );
      for (int i = 0; i < 6; i++) {
        await guest.fire();
        await settle(200);
      }
    }

    await host.requestStart();
    await settle();
    expect(host.state!.round, 1);

    await guestWinsRound();
    expect(host.state!.phase, GamePhase.roundOver);
    expect(host.state!.roundWinnerId, 'p2');
    expect(host.state!.matchWinnerId, isNull);
    expect(host.state!.players['p2']!.roundsWon, 1);
    expect(guest.state!.players['p2']!.roundsWon, 1,
        reason: 'both phones show the same score');

    await host.requestNextRound();
    await settle();
    expect(host.state!.phase, GamePhase.playing);
    expect(host.state!.round, 2);
    expect(host.state!.players['p1']!.health, GameConfig.maxHealth,
        reason: 'a new round starts with everyone full');
    expect(guest.state!.phase, GamePhase.playing);

    await guestWinsRound();
    expect(host.state!.phase, GamePhase.matchOver);
    expect(host.state!.matchWinnerId, 'p2');
    expect(guest.state!.matchWinnerId, 'p2');

    await host.requestRematch();
    await settle();
    expect(guest.state!.phase, GamePhase.lobby);
    expect(guest.state!.players['p2']!.roundsWon, 0);
    expect(guest.state!.matchWinnerId, isNull);

    await guest.shutdown();
    await host.shutdown();
    guest.dispose();
    host.dispose();
  });
}
