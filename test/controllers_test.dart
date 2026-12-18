import 'package:flutter_test/flutter_test.dart';
import 'package:laser_tag/detect/pose_frame.dart';
import 'package:laser_tag/detect/target_boxes.dart';
import 'package:laser_tag/game/client_controller.dart';
import 'package:laser_tag/game/game_config.dart';
import 'package:laser_tag/game/game_controller.dart';
import 'package:laser_tag/game/host_controller.dart';
import 'package:laser_tag/game/match_state.dart';
import 'package:laser_tag/game/weapons.dart';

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

/// End to end over real loopback sockets: the host runs the server, the guest
/// joins, the host starts the round, the guest fires, and both phones end up
/// with the same match.
void main() {
  test('a shot from the guest is applied by the host on both phones', () async {
    final HostController host = HostController(
      roomName: 'Player 1',
      roomCode: '4321',
    );
    await host.start();
    expect(host.link, LinkState.waitingForGuest);
    expect(host.port, greaterThan(0));

    final ClientController guest = ClientController();
    final bool connected = await guest.connect(
      address: '127.0.0.1',
      port: host.port,
      code: '4321',
      name: 'Player 2',
    );
    expect(connected, isTrue);
    await settle();

    expect(host.link, LinkState.connected);
    expect(host.state!.players.length, 2);
    expect(guest.myId, 'p2');

    await host.requestStart();
    await settle();
    expect(host.state!.phase, GamePhase.playing);
    expect(guest.state!.phase, GamePhase.playing);

    // The guest has the other player in view, so its shot is a hit.
    guest.updateTracking(
      poseFrame: buildPoseFrame(personInView(), gate: 0.55),
    );
    await guest.fire();
    await settle(400);

    expect(host.state!.players['p2']!.hits, 1);
    expect(host.state!.players['p1']!.health,
        GameConfig.maxHealth - WeaponSpec.pistol.damage);
    // The guest sees exactly what the host decided.
    expect(guest.state!.players['p1']!.health,
        host.state!.players['p1']!.health);
    expect(guest.state!.log.length, 1);

    await guest.shutdown();
    await host.shutdown();
    guest.dispose();
    host.dispose();
  });

  test('a shot with nobody in view is a miss on both phones', () async {
    final HostController host = HostController(
      roomName: 'Player 1',
      roomCode: '1111',
    );
    await host.start();

    final ClientController guest = ClientController();
    await guest.connect(
      address: '127.0.0.1',
      port: host.port,
      code: '1111',
      name: 'Player 2',
    );
    await settle();
    await host.requestStart();
    await settle();

    guest.updateTracking(poseFrame: const PoseFrame.empty());
    await guest.fire();
    await settle(400);

    expect(host.state!.players['p1']!.health, GameConfig.maxHealth);
    expect(host.state!.log.single.hit, isFalse);
    expect(guest.state!.log.single.hit, isFalse);

    await guest.shutdown();
    await host.shutdown();
    guest.dispose();
    host.dispose();
  });

  test('a round ends when health reaches zero, and rematch refills it', () async {
    final HostController host = HostController(
      roomName: 'Player 1',
      roomCode: '2222',
    );
    await host.start();

    final ClientController guest = ClientController();
    await guest.connect(
      address: '127.0.0.1',
      port: host.port,
      code: '2222',
      name: 'Player 2',
    );
    await settle();
    await host.requestStart();
    await settle();

    guest.updateTracking(
      poseFrame: buildPoseFrame(personInView(), gate: 0.55),
    );
    for (int i = 0; i < 6; i++) {
      await guest.fire();
      await settle(200);
    }

    expect(host.state!.phase, GamePhase.roundOver);
    expect(host.state!.roundWinnerId, 'p2');
    expect(guest.state!.phase, GamePhase.roundOver);

    await host.requestRematch();
    await settle();
    expect(guest.state!.phase, GamePhase.lobby);
    expect(guest.state!.players['p1']!.health, GameConfig.maxHealth);

    await host.requestStart();
    await settle();
    expect(guest.state!.phase, GamePhase.playing);

    await guest.shutdown();
    await host.shutdown();
    guest.dispose();
    host.dispose();
  });
}
