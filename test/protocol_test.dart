import 'package:flutter_test/flutter_test.dart';
import 'package:laser_tag/game/game_config.dart';
import 'package:laser_tag/game/match_state.dart';
import 'package:laser_tag/net/protocol.dart';

void main() {
  test('a hello carries the version, the room code and the name', () {
    final GameMessage hello = GameMessage.hello(
      version: GameConfig.protocolVersion,
      code: '4821',
      name: 'Player 2',
    );
    final GameMessage decoded = GameMessage.tryDecode(hello.encode())!;

    expect(decoded.type, MessageType.hello);
    expect(decoded.integer('v'), GameConfig.protocolVersion);
    expect(decoded.str('code'), '4821');
    expect(decoded.str('name'), 'Player 2');
  });

  test('a state message survives a full round trip', () {
    final MatchState state = MatchState.lobby(hostId: 'p1', hostName: 'Player 1');
    state.addPlayer('p2', 'Player 2');
    state.startRound();
    state.registerShot(
      shooterId: 'p1',
      targetId: 'p2',
      hit: true,
      confidence: 0.72,
      matched: 'head',
      weaponId: 'rifle',
      damage: 36,
    );

    final GameMessage decoded =
        GameMessage.tryDecode(GameMessage.state(state).encode())!;
    final MatchState restored = decoded.matchState()!;

    expect(decoded.type, MessageType.state);
    expect(restored.phase, GamePhase.playing);
    expect(restored.players['p2']!.health, 64);
    expect(restored.log.single.matched, 'head');
  });

  test('a fire message carries the shot the phone measured', () {
    final GameMessage fire = GameMessage.fire(
      seq: 7,
      target: 'p2',
      hit: true,
      confidence: 0.81,
      matched: 'torso',
      weaponId: 'rifle',
    );
    final GameMessage decoded = GameMessage.tryDecode(fire.encode())!;

    expect(decoded.type, MessageType.fire);
    expect(decoded.integer('seq'), 7);
    expect(decoded.boolean('hit'), isTrue);
    expect(decoded.number('conf'), closeTo(0.81, 0.001));
    expect(decoded.str('matched'), 'torso');
    expect(decoded.str('target'), 'p2');
    expect(decoded.str('weapon'), 'rifle');
  });

  test('a welcome tells the guest its player id and the match', () {
    final MatchState state = MatchState.lobby(hostId: 'p1', hostName: 'Player 1');
    state.addPlayer('p2', 'Player 2');
    final GameMessage decoded = GameMessage.tryDecode(
      GameMessage.welcome(youId: 'p2', state: state).encode(),
    )!;

    expect(decoded.str('you'), 'p2');
    expect(decoded.matchState()!.players.length, 2);
  });

  test('broken messages are refused, not thrown', () {
    expect(GameMessage.tryDecode('not json'), isNull);
    expect(GameMessage.tryDecode('[]'), isNull);
    expect(GameMessage.tryDecode('{"t":""}'), isNull);
    expect(GameMessage.tryDecode('{"x":1}'), isNull);
  });

  test('an unknown type still decodes so the receiver can ignore it', () {
    final GameMessage? decoded = GameMessage.tryDecode('{"t":"future-thing","a":1}');
    expect(decoded, isNotNull);
    expect(decoded!.type, 'future-thing');
    expect(decoded.integer('a'), 1);
  });
}
