import 'package:flutter_test/flutter_test.dart';
import 'package:laser_tag/game/game_config.dart';
import 'package:laser_tag/game/match_state.dart';
import 'package:laser_tag/game/weapons.dart';

MatchState playingMatch({int players = 2}) {
  final MatchState state = MatchState.lobby(hostId: 'p1', hostName: 'Player 1');
  for (int i = 2; i <= players; i++) {
    state.addPlayer('p$i', 'Player $i');
  }
  state.startRound();
  return state;
}

ShotRecord? shoot(
  MatchState state, {
  String from = 'p1',
  String to = 'p2',
  bool hit = true,
  String weapon = 'rifle',
  String matched = 'torso',
}) {
  final WeaponSpec spec = WeaponSpec.byId(weapon);
  return state.registerShot(
    shooterId: from,
    targetId: to,
    hit: hit,
    confidence: 0.8,
    matched: matched,
    weaponId: spec.id,
    damage: spec.damageFor(matched),
  );
}

void main() {
  test('a round cannot start with one player', () {
    final MatchState state = MatchState.lobby(hostId: 'p1', hostName: 'Player 1');
    state.startRound();
    expect(state.phase, GamePhase.lobby);
  });

  test('four players fit in a room and a fifth is refused', () {
    final MatchState state = MatchState.lobby(hostId: 'p1', hostName: 'Player 1');
    expect(state.addPlayer('p2', 'P2'), isTrue);
    expect(state.addPlayer('p3', 'P3'), isTrue);
    expect(state.addPlayer('p4', 'P4'), isTrue);
    expect(state.addPlayer('p5', 'P5'), isFalse);
    expect(state.players.length, GameConfig.maxPlayers);
    // Everyone gets a different colour band.
    final Set<int> colours =
        state.players.values.map((PlayerScore p) => p.colorIndex).toSet();
    expect(colours.length, GameConfig.maxPlayers);
  });

  test('a rifle body hit takes the rifle damage off the target only', () {
    final MatchState state = playingMatch();
    shoot(state);

    expect(state.players['p2']!.health, GameConfig.maxHealth - WeaponSpec.rifle.damage);
    expect(state.players['p1']!.health, GameConfig.maxHealth);
    expect(state.players['p1']!.shots, 1);
    expect(state.players['p1']!.hits, 1);
    expect(state.log.single.target, 'p2');
  });

  test('a head hit does half again the damage', () {
    final MatchState state = playingMatch();
    shoot(state, matched: 'head');
    final int expected =
        GameConfig.maxHealth - WeaponSpec.rifle.damageFor('head');
    expect(state.players['p2']!.health, expected);
  });

  test('a sniper head shot ends the round in one', () {
    final MatchState state = playingMatch();
    shoot(state, weapon: 'sniper', matched: 'head');

    expect(state.players['p2']!.health, 0);
    expect(state.phase, GamePhase.roundOver);
    expect(state.roundWinnerId, 'p1');
    expect(state.killFeed.single.victim, 'p2');
    expect(state.killFeed.single.weaponId, 'sniper');
  });

  test('a miss costs a shot but no health', () {
    final MatchState state = playingMatch();
    shoot(state, from: 'p2', to: 'p1', hit: false);

    expect(state.players['p1']!.health, GameConfig.maxHealth);
    expect(state.players['p2']!.shots, 1);
    expect(state.players['p2']!.hits, 0);
    expect(state.log.single.hit, isFalse);
  });

  test('you cannot shoot yourself or a dead player', () {
    final MatchState state = playingMatch();
    expect(shoot(state, from: 'p1', to: 'p1'), isNull);
    state.players['p2'] = state.players['p2']!.copyWith(health: 0);
    expect(shoot(state, from: 'p1', to: 'p2'), isNull);
  });

  test('in free for all any player can damage any other', () {
    final MatchState state = playingMatch(players: 4);
    shoot(state, from: 'p3', to: 'p4');

    expect(state.players['p4']!.health, lessThan(GameConfig.maxHealth));
    expect(state.players['p1']!.health, GameConfig.maxHealth);
    expect(state.players['p3']!.hits, 1);
  });

  test('a grenade hits everyone in the blast and can win the round', () {
    final MatchState state = playingMatch(players: 3);
    final List<ShotRecord> records = state.registerBlast(
      shooterId: 'p1',
      victimIds: <String>['p2', 'p3'],
      damage: WeaponSpec.grenadeDamage,
      weaponId: 'grenade',
    );

    expect(records.length, 2);
    expect(state.players['p2']!.health, GameConfig.maxHealth - WeaponSpec.grenadeDamage);
    expect(state.players['p3']!.health, GameConfig.maxHealth - WeaponSpec.grenadeDamage);
    expect(state.players['p1']!.health, GameConfig.maxHealth);
  });

  test('best of three: two round wins ends the match', () {
    final MatchState state = playingMatch();
    // Round one: sniper head shot.
    shoot(state, weapon: 'sniper', matched: 'head');
    expect(state.phase, GamePhase.roundOver);
    expect(state.players['p1']!.roundsWon, 1);

    state.nextRound();
    expect(state.phase, GamePhase.playing);
    expect(state.round, 2);
    expect(state.players['p2']!.health, GameConfig.maxHealth);

    shoot(state, weapon: 'sniper', matched: 'head');
    expect(state.phase, GamePhase.matchOver);
    expect(state.matchWinnerId, 'p1');
    expect(state.players['p1']!.roundsWon, 2);
  });

  test('the round clock can end a round on health', () {
    final MatchState state = playingMatch();
    shoot(state, hit: true);
    state.endRoundOnTime();
    expect(state.phase, GamePhase.roundOver);
    expect(state.roundWinnerId, 'p1');
  });

  test('a player leaving mid-match puts everyone back in the lobby', () {
    final MatchState state = playingMatch(players: 3);
    state.removePlayer('p3');
    expect(state.phase, GamePhase.lobby);
    expect(state.players['p1']!.health, GameConfig.maxHealth);
  });

  test('only the host starts a round, and only when everyone is ready', () {
    final MatchState state = MatchState.lobby(hostId: 'p1', hostName: 'Player 1');
    state.addPlayer('p2', 'P2');
    expect(state.canStart, isFalse);
    state.setReady('p2', true);
    expect(state.canStart, isTrue);
    state.startRound();
    expect(state.phase, GamePhase.playing);
  });

  test('a rematch clears the match and keeps the players', () {
    final MatchState state = playingMatch(players: 3);
    shoot(state, weapon: 'sniper', matched: 'head');
    state.rematch();

    expect(state.phase, GamePhase.lobby);
    expect(state.round, 1);
    expect(state.players.length, 3);
    expect(state.players['p2']!.health, GameConfig.maxHealth);
    expect(state.players['p1']!.roundsWon, 0);
    expect(state.killFeed, isEmpty);
  });

  test('standings put the round winner first', () {
    final MatchState state = playingMatch(players: 3);
    shoot(state, from: 'p3', to: 'p2', weapon: 'sniper', matched: 'head');
    final List<MapEntry<String, PlayerScore>> table = state.standings();
    expect(table.first.key, 'p3');
  });

  test('state survives a trip through JSON', () {
    final MatchState state = playingMatch(players: 3);
    shoot(state);
    final MatchState restored = MatchState.fromJson(state.toJson());

    expect(restored.phase, GamePhase.playing);
    expect(restored.players.length, 3);
    expect(restored.players['p2']!.health, 100 - WeaponSpec.rifle.damage);
    expect(restored.players['p3']!.colorIndex, 2);
    expect(restored.log.single.weaponId, 'rifle');
  });
}
