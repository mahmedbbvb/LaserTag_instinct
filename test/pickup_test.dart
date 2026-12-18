import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:laser_tag/game/game_config.dart';
import 'package:laser_tag/game/match_state.dart';
import 'package:laser_tag/game/pickup.dart';
import 'package:laser_tag/game/weapons.dart';

void main() {
  group('loot', () {
    test('a pickup lands on the floor in front of the player', () {
      final PickupField field = PickupField(random: Random(7));
      final Pickup pickup = field.spawn(DateTime.now());

      expect(pickup.x, inInclusiveRange(0.2, 0.8));
      expect(pickup.y, inInclusiveRange(0.58, 0.84));
      expect(field.all.length, 1);
    });

    test('the field keeps at most its maximum and waits between spawns', () {
      final PickupField field = PickupField(
        random: Random(3),
        maxPickups: 2,
        spawnEvery: const Duration(seconds: 5),
      );
      final DateTime start = DateTime.now();

      expect(field.shouldSpawn(start), isTrue);
      field.spawn(start);
      expect(field.shouldSpawn(start.add(const Duration(seconds: 1))), isFalse);
      expect(
        field.shouldSpawn(start.add(const Duration(seconds: 6))),
        isTrue,
      );
      field.spawn(start.add(const Duration(seconds: 6)));
      expect(field.shouldSpawn(start.add(const Duration(seconds: 20))), isFalse);
    });

    test('pickups expire and are pruned', () {
      final PickupField field = PickupField(
        random: Random(1),
        lifetime: const Duration(seconds: 5),
      );
      final DateTime start = DateTime.now();
      field.spawn(start);
      expect(field.all.length, 1);

      field.prune(start.add(const Duration(seconds: 3)));
      expect(field.all.length, 1);

      field.prune(start.add(const Duration(seconds: 6)));
      expect(field.all, isEmpty);
    });

    test('the crosshair collects only what it is over', () {
      final PickupField field = PickupField(random: Random(11));
      final Pickup pickup = field.spawn(DateTime.now());

      expect(field.underAim(0.5, 0.5), isNull,
          reason: 'spawned somewhere else');
      expect(field.underAim(pickup.x, pickup.y)?.id, pickup.id);
      expect(field.underAim(pickup.x + 0.2, pickup.y), isNull);
    });

    test('clearing the field empties it and allows a fresh spawn', () {
      final PickupField field = PickupField(random: Random(5));
      field.spawn(DateTime.now());
      field.clear();
      expect(field.all, isEmpty);
      expect(field.shouldSpawn(DateTime.now()), isTrue);
    });

    test('every kind exists and has a label', () {
      expect(PickupKind.values.length, 3);
      expect(PickupSpec.ammo.arabicLabel.isNotEmpty, isTrue);
      expect(PickupSpec.health.arabicLabel.isNotEmpty, isTrue);
      expect(PickupSpec.grenade.arabicLabel.isNotEmpty, isTrue);
    });
  });

  group('health pickups', () {
    MatchState playing() {
      final MatchState state =
          MatchState.lobby(hostId: 'p1', hostName: 'Player 1');
      state.addPlayer('p2', 'Player 2');
      state.startRound();
      return state;
    }

    test('healing tops up but never past full', () {
      final MatchState state = playing();
      state.registerShot(
        shooterId: 'p2',
        targetId: 'p1',
        hit: true,
        confidence: 0.9,
        matched: 'torso',
        weaponId: 'rifle',
        damage: 60,
      );
      expect(state.players['p1']!.health, 40);

      expect(state.heal('p1', PickupValue.healthRestore), 35);
      expect(state.players['p1']!.health, 75);

      expect(state.heal('p1', 100), GameConfig.maxHealth - 75);
      expect(state.players['p1']!.health, GameConfig.maxHealth);
    });

    test('a dead player cannot heal, and healing does nothing outside a round',
        () {
      final MatchState state = playing();
      state.players['p2'] = state.players['p2']!.copyWith(health: 0);
      expect(state.heal('p2', 35), 0);

      final MatchState lobby = MatchState.lobby(hostId: 'p1', hostName: 'P1');
      expect(lobby.heal('p1', 35), 0);
    });
  });
}
