import 'package:flutter_test/flutter_test.dart';
import 'package:laser_tag/detect/pose_frame.dart';
import 'package:laser_tag/detect/target_boxes.dart';
import 'package:laser_tag/game/client_controller.dart';
import 'package:laser_tag/game/game_config.dart';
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

Future<void> settle([int ms = 250]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

/// Four phones in one room, over real loopback sockets.
void main() {
  test('a full room of four joins, readies up and starts', () async {
    final HostController host =
        HostController(roomName: 'AHMED', roomCode: '9182');
    await host.start();

    final List<ClientController> guests = <ClientController>[];
    for (int i = 0; i < 3; i++) {
      final ClientController guest = ClientController();
      final bool ok = await guest.connect(
        address: '127.0.0.1',
        port: host.port,
        code: '9182',
        name: 'Guest ${i + 2}',
      );
      expect(ok, isTrue);
      guests.add(guest);
      await settle(200);
    }

    expect(host.state!.players.length, 4);
    expect(host.state!.players.keys.toSet(),
        <String>{'p1', 'p2', 'p3', 'p4'});
    // Every player has their own colour band index.
    final Set<int> colours =
        host.state!.players.values.map((PlayerScore p) => p.colorIndex).toSet();
    expect(colours.length, 4);

    // Nobody can start until the guests are ready.
    expect(host.state!.canStart, isFalse);
    for (final ClientController guest in guests) {
      await guest.setReady(true);
    }
    await settle(400);
    expect(host.state!.canStart, isTrue);

    await host.requestStart();
    await settle(400);
    for (final ClientController guest in guests) {
      expect(guest.state!.phase, GamePhase.playing);
    }

    // A guest fires with a body in view: the host applies it to the resolved
    // target, and every phone sees the same health.
    guests.first.updateTracking(
      poseFrame: buildPoseFrame(personInView(), gate: 0.55),
    );
    await guests.first.fire();
    await settle(400);

    final MatchState hostState = host.state!;
    final String? target = hostState.log.isEmpty ? null : hostState.log.last.target;
    expect(target, isNotNull);
    expect(hostState.players[target]!.health, lessThan(GameConfig.maxHealth));
    for (final ClientController guest in guests) {
      expect(guest.state!.players[target]!.health,
          hostState.players[target]!.health);
    }

    // A player leaving mid-match drops everyone back to the lobby.
    await guests.last.shutdown();
    guests.last.dispose();
    await settle(400);
    expect(host.state!.players.length, 3);
    expect(host.state!.phase, GamePhase.lobby);

    for (final ClientController guest in guests.take(2)) {
      await guest.shutdown();
      guest.dispose();
    }
    await host.shutdown();
    host.dispose();
  });

  test('the host applies weapon damage, not whatever the phone claims',
      () async {
    final HostController host =
        HostController(roomName: 'AHMED', roomCode: '5555');
    await host.start();
    final ClientController guest = ClientController();
    await guest.connect(
      address: '127.0.0.1',
      port: host.port,
      code: '5555',
      name: 'Guest',
    );
    await settle(300);
    await guest.setReady(true);
    await settle(200);
    await host.requestStart();
    await settle(300);

    // The guest carries the pistol, the weakest gun.
    guest.updateTracking(poseFrame: buildPoseFrame(personInView(), gate: 0.55));
    await guest.fire();
    await settle(400);

    final int taken =
        GameConfig.maxHealth - host.state!.players['p1']!.health;
    expect(taken, WeaponSpec.pistol.damage);

    await guest.shutdown();
    await host.shutdown();
    guest.dispose();
    host.dispose();
  });

  test('two phones with the same name get told apart in the room', () async {
    final HostController host =
        HostController(roomName: 'Ali', roomCode: '4417');
    await host.start();

    final ClientController first = ClientController();
    final ClientController second = ClientController();
    expect(
      await first.connect(
        address: '127.0.0.1',
        port: host.port,
        code: '4417',
        name: 'Ali',
      ),
      isTrue,
    );
    await settle(200);
    expect(
      await second.connect(
        address: '127.0.0.1',
        port: host.port,
        code: '4417',
        name: 'Ali',
      ),
      isTrue,
    );
    await settle(300);

    final List<String> names =
        host.state!.players.values.map((PlayerScore p) => p.name).toList();
    expect(names.toSet().length, names.length,
        reason:
            'the target chips and the kill feed need names they can tell apart');
    expect(names.where((String n) => n.startsWith('Ali')).length, 3);

    await first.shutdown();
    await second.shutdown();
    await host.shutdown();
  });
}
