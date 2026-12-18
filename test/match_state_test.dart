import 'package:flutter_test/flutter_test.dart';
import 'package:laser_tag/game/game_config.dart';
import 'package:laser_tag/game/match_state.dart';

MatchState playingMatch() {
  final MatchState state = MatchState.lobby(hostId: 'p1', hostName: 'Player 1');
  state.addPlayer('p2', 'Player 2');
  state.startRound();
  return state;
}

void main() {
  test('a round cannot start with one player', () {
    final MatchState state = MatchState.lobby(hostId: 'p1', hostName: 'Player 1');
    state.startRound();
    expect(state.phase, GamePhase.lobby);
  });

  test('a hit takes health off the other player only', () {
    final MatchState state = playingMatch();
    state.registerShot(shooterId: 'p1', hit: true, confidence: 0.8, matched: 'torso');

    expect(state.players['p2']!.health, GameConfig.maxHealth - GameConfig.damagePerHit);
    expect(state.players['p1']!.health, GameConfig.maxHealth);
    expect(state.players['p1']!.shots, 1);
    expect(state.players['p1']!.hits, 1);
    expect(state.log.length, 1);
    expect(state.log.first.target, 'p2');
  });

  test('a miss costs a shot but no health', () {
    final MatchState state = playingMatch();
    state.registerShot(shooterId: 'p2', hit: false, confidence: 0.1, matched: 'none');

    expect(state.players['p1']!.health, GameConfig.maxHealth);
    expect(state.players['p2']!.shots, 1);
    expect(state.players['p2']!.hits, 0);
    expect(state.log.single.hit, isFalse);
  });

  test('enough hits end the round with a winner', () {
    final MatchState state = playingMatch();
    for (int i = 0; i < GameConfig.hitsToKill; i++) {
      state.registerShot(shooterId: 'p1', hit: true, confidence: 0.9, matched: 'torso');
    }

    expect(state.phase, GamePhase.roundOver);
    expect(state.winnerId, 'p1');
    expect(state.players['p2']!.health, 0);
  });

  test('health never goes below zero and shots after the round are ignored', () {
    final MatchState state = playingMatch();
    for (int i = 0; i < GameConfig.hitsToKill + 3; i++) {
      state.registerShot(shooterId: 'p1', hit: true, confidence: 0.9, matched: 'torso');
    }

    expect(state.players['p2']!.health, 0);
    expect(state.log.length, GameConfig.hitsToKill);
  });

  test('a rematch refills both players and bumps the round', () {
    final MatchState state = playingMatch();
    for (int i = 0; i < GameConfig.hitsToKill; i++) {
      state.registerShot(shooterId: 'p2', hit: true, confidence: 0.9, matched: 'head');
    }
    state.rematch();

    expect(state.phase, GamePhase.playing);
    expect(state.round, 2);
    expect(state.winnerId, isNull);
    expect(state.log, isEmpty);
    expect(state.players['p1']!.health, GameConfig.maxHealth);
    expect(state.players['p2']!.health, GameConfig.maxHealth);
  });

  test('the hit log is capped', () {
    final MatchState state = playingMatch();
    for (int i = 0; i < MatchState.maxLogEntries + 12; i++) {
      state.registerShot(shooterId: 'p1', hit: false, confidence: 0.1, matched: 'none');
    }
    expect(state.log.length, MatchState.maxLogEntries);
  });

  test('state survives a trip through JSON', () {
    final MatchState state = playingMatch();
    state.registerShot(shooterId: 'p1', hit: true, confidence: 0.66, matched: 'torso');
    final MatchState restored = MatchState.fromJson(state.toJson());

    expect(restored.phase, GamePhase.playing);
    expect(restored.round, 1);
    expect(restored.hostId, 'p1');
    expect(restored.players['p2']!.health, 80);
    expect(restored.players['p2']!.name, 'Player 2');
    expect(restored.log.single.confidence, closeTo(0.66, 0.001));
  });

  test('the opponent is the other player', () {
    final MatchState state = playingMatch();
    expect(state.opponentOf('p1'), 'p2');
    expect(state.opponentOf('p2'), 'p1');
  });
}
