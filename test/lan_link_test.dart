import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:laser_tag/game/game_config.dart';
import 'package:laser_tag/game/match_state.dart';
import 'package:laser_tag/net/lan_client.dart';
import 'package:laser_tag/net/lan_host.dart';
import 'package:laser_tag/net/protocol.dart';

/// These tests run the real sockets over the loopback interface: the same
/// HttpServer, WebSocket upgrade and JSON framing the two phones use.
void main() {
  test('a guest can connect, say hello and receive the match', () async {
    final LanHost host = LanHost(
      roomName: 'Player 1',
      roomCode: '1234',
      preferredPort: 48100,
    );
    final int port = await host.start();
    final List<HostEvent> hostEvents = <HostEvent>[];
    final StreamSubscription<HostEvent> hostSubscription =
        host.events.listen(hostEvents.add);

    final LanClient client = LanClient();
    final List<GameMessage> clientMessages = <GameMessage>[];
    final StreamSubscription<GameMessage> clientSubscription =
        client.messages.listen(clientMessages.add);

    final bool connected = await client.connect('127.0.0.1', port);
    expect(connected, isTrue);

    client.send(
      GameMessage.hello(
        version: GameConfig.protocolVersion,
        code: '1234',
        name: 'Player 2',
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 250));

    final Iterable<HostEvent> messages = hostEvents.where(
      (HostEvent event) => event.kind == HostEventKind.peerMessage,
    );
    expect(messages, isNotEmpty);
    expect(messages.first.message!.type, MessageType.hello);
    expect(messages.first.message!.str('code'), '1234');
    expect(messages.first.peerId, 'c1');

    final MatchState state = MatchState.lobby(
      hostId: 'p1',
      hostName: 'Player 1',
    )..addPlayer('p2', 'Player 2');
    host.send(messages.first.peerId, GameMessage.welcome(youId: 'p2', state: state));
    await Future<void>.delayed(const Duration(milliseconds: 250));

    expect(clientMessages, isNotEmpty);
    expect(clientMessages.first.type, MessageType.welcome);
    expect(clientMessages.first.str('you'), 'p2');
    expect(clientMessages.first.matchState()!.players.length, 2);

    await clientSubscription.cancel();
    await hostSubscription.cancel();
    await client.close();
    await host.stop();
  });

  test('the room takes four guests and refuses the fifth', () async {
    final LanHost host = LanHost(
      roomName: 'Player 1',
      roomCode: '1234',
      preferredPort: 48110,
    );
    final int port = await host.start();

    final List<LanClient> guests = <LanClient>[];
    for (int i = 0; i < 4; i++) {
      final LanClient guest = LanClient();
      expect(await guest.connect('127.0.0.1', port), isTrue);
      guests.add(guest);
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }

    final LanClient extra = LanClient();
    final List<GameMessage> extraMessages = <GameMessage>[];
    final StreamSubscription<GameMessage> subscription =
        extra.messages.listen(extraMessages.add);
    await extra.connect('127.0.0.1', port);
    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(
      extraMessages.any(
        (GameMessage message) =>
            message.type == MessageType.error &&
            message.str('code') == 'room-full',
      ),
      isTrue,
    );

    await subscription.cancel();
    await extra.close();
    for (final LanClient guest in guests) {
      await guest.close();
    }
    await host.stop();
  });

  test('a wrong room code is refused by the host', () async {
    final LanHost host = LanHost(
      roomName: 'Player 1',
      roomCode: '1234',
      preferredPort: 48120,
    );
    final int port = await host.start();
    final List<GameMessage> sentToGuest = <GameMessage>[];
    final StreamSubscription<HostEvent> hostSubscription = host.events.listen(
      (HostEvent event) {
        if (event.kind == HostEventKind.peerMessage &&
            event.message!.type == MessageType.hello) {
          // Mirrors HostController: check the code, answer with an error.
          if (event.message!.str('code') != '1234') {
            sentToGuest.add(GameMessage.error('wrong-code', 'no'));
            host.send(event.peerId, GameMessage.error('wrong-code', 'no'));
          }
        }
      },
    );

    final LanClient client = LanClient();
    final List<GameMessage> clientMessages = <GameMessage>[];
    final StreamSubscription<GameMessage> clientSubscription =
        client.messages.listen(clientMessages.add);
    await client.connect('127.0.0.1', port);
    client.send(
      GameMessage.hello(
        version: GameConfig.protocolVersion,
        code: '9999',
        name: 'Player 2',
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));

    expect(sentToGuest, isNotEmpty);
    expect(clientMessages.first.type, MessageType.error);
    expect(clientMessages.first.str('code'), 'wrong-code');

    await clientSubscription.cancel();
    await hostSubscription.cancel();
    await client.close();
    await host.stop();
  });
}
