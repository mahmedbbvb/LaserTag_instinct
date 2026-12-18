import 'package:flutter_test/flutter_test.dart';
import 'package:laser_tag/game/client_controller.dart';
import 'package:laser_tag/game/match_state.dart';

/// With three or four phones the camera cannot tell bodies apart, so the player
/// picks the target and the shot carries that player's id. These tests pin the
/// picking rules down: a pick wins, a dead or departed pick falls back instead
/// of silently hitting nobody, and two players need no picking at all.
void main() {
  MatchState fourPlayerMatch() {
    final MatchState match = MatchState.lobby(hostId: 'p1', hostName: 'Mohamed');
    match.addPlayer('p2', 'Ali');
    match.addPlayer('p3', 'Omar');
    match.addPlayer('p4', 'Youssef');
    return match;
  }

  test('with two players the other one is the target without any picking', () {
    final MatchState match = MatchState.lobby(hostId: 'p1', hostName: 'Mohamed');
    match.addPlayer('p2', 'Ali');
    final ClientController me = ClientController()..state = match;
    expect(me.resolveTargetId(), 'p2');
    expect(me.targetWasPicked, isFalse);
  });

  test('a picked player is the target even when he is not the first alive', () {
    final MatchState match = fourPlayerMatch();
    final ClientController me = ClientController()..state = match;
    me.selectTarget('p4');
    expect(me.resolveTargetId(), 'p4');
    expect(me.targetWasPicked, isTrue);
  });

  test('a pick that is not a player here is ignored', () {
    final MatchState match = fourPlayerMatch();
    final ClientController me = ClientController()..state = match;
    me.selectTarget('p9');
    me.selectTarget(me.myId);
    expect(me.selectedTargetId, isNull);
    expect(me.resolveTargetId(), 'p2');
  });

  test('a picked player who is tagged out hands the shots to the next alive one',
      () {
    final MatchState match = fourPlayerMatch();
    final ClientController me = ClientController()..state = match;
    me.selectTarget('p4');
    match.players['p4'] = match.players['p4']!.copyWith(health: 0);
    expect(me.resolveTargetId(), 'p2');
    expect(me.targetWasPicked, isFalse,
        reason: 'the readout has to say the target was not the picked one');
  });

  test('nobody left alive means no target, so the shot is not sent', () {
    final MatchState match = fourPlayerMatch();
    final ClientController me = ClientController()..state = match;
    for (final String id in <String>['p2', 'p3', 'p4']) {
      match.players[id] = match.players[id]!.copyWith(health: 0);
    }
    expect(me.resolveTargetId(), isNull);
  });
}
