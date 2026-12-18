import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../game/game_config.dart';
import 'protocol.dart';

enum HostEventKind { peerConnected, peerMessage, peerDisconnected }

class HostEvent {
  final HostEventKind kind;
  final String peerId;
  final GameMessage? message;

  const HostEvent(this.kind, {this.peerId = '', this.message});
}

/// The game server that lives inside the host's phone.
///
/// It is a plain `HttpServer` on the local network; the second phone upgrades
/// to a WebSocket at `/ws`. Nothing leaves the wifi.
class LanHost {
  LanHost({
    required this.roomName,
    required this.roomCode,
    this.preferredPort = GameConfig.defaultPort,
  });

  final String roomName;
  final String roomCode;
  final int preferredPort;

  HttpServer? _server;
  RawDatagramSocket? _beacon;
  Timer? _beaconTimer;
  final Map<String, WebSocket> _peers = <String, WebSocket>{};
  int _connections = 0;
  final StreamController<HostEvent> _events =
      StreamController<HostEvent>.broadcast();

  Stream<HostEvent> get events => _events.stream;
  int get port => _server?.port ?? 0;
  bool get isListening => _server != null;
  int get peerCount => _peers.length;

  Future<int> start() async {
    HttpServer? server;
    Object? lastError;
    for (int candidate = preferredPort;
        candidate < preferredPort + 10;
        candidate++) {
      try {
        server = await HttpServer.bind(InternetAddress.anyIPv4, candidate);
        break;
      } on SocketException catch (e) {
        lastError = e;
        continue;
      }
    }
    if (server == null) {
      throw StateError(
        'No free port between $preferredPort and ${preferredPort + 9}: $lastError',
      );
    }
    _server = server;
    server.listen(_handleRequest, onError: (Object _) {});
    await _startBeacon();
    return server.port;
  }

  Future<void> _handleRequest(HttpRequest request) async {
    if (request.uri.path != '/ws' ||
        !WebSocketTransformer.isUpgradeRequest(request)) {
      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.text
        ..write('LaserTag room "$roomName" is listening.');
      await request.response.close();
      return;
    }

    final WebSocket socket;
    try {
      socket = await WebSocketTransformer.upgrade(request);
    } catch (_) {
      return;
    }

    if (_peers.length >= GameConfig.maxPlayers) {
      socket.add(
        GameMessage.error('room-full', 'This room is full.').encode(),
      );
      await socket.close(WebSocketStatus.normalClosure, 'room full');
      return;
    }

    final String peerId = 'c${++_connections}';
    _peers[peerId] = socket;
    _events.add(HostEvent(HostEventKind.peerConnected, peerId: peerId));

    socket.listen(
      (dynamic data) {
        if (data is! String) return;
        final GameMessage? message = GameMessage.tryDecode(data);
        if (message == null) return;
        _events.add(
          HostEvent(HostEventKind.peerMessage, peerId: peerId, message: message),
        );
      },
      onDone: () => _dropPeer(peerId),
      onError: (Object _) => _dropPeer(peerId),
      cancelOnError: true,
    );
  }

  void _dropPeer(String peerId) {
    if (_peers.remove(peerId) != null) {
      _events.add(
        HostEvent(HostEventKind.peerDisconnected, peerId: peerId),
      );
    }
  }

  void send(String peerId, GameMessage message) {
    _peers[peerId]?.add(message.encode());
  }

  void broadcast(GameMessage message) {
    final String payload = message.encode();
    for (final WebSocket socket in _peers.values) {
      socket.add(payload);
    }
  }

  Future<void> _startBeacon() async {
    try {
      final RawDatagramSocket socket =
          await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;
      _beacon = socket;
      _beaconTimer = Timer.periodic(GameConfig.beaconInterval, (_) => _sendBeacon());
    } catch (_) {
      // Discovery is a convenience; the manual IP field still works.
    }
  }

  void _sendBeacon() {
    final RawDatagramSocket? socket = _beacon;
    if (socket == null || _server == null) return;
    final List<int> payload = utf8.encode(
      jsonEncode(<String, dynamic>{
        'app': 'lasertag',
        'v': GameConfig.protocolVersion,
        'name': roomName,
        'port': port,
      }),
    );
    try {
      socket.send(
        payload,
        InternetAddress('255.255.255.255'),
        GameConfig.discoveryPort,
      );
    } catch (_) {
      // A network without broadcast still works through the manual IP field.
    }
  }

  Future<void> stop() async {
    _beaconTimer?.cancel();
    _beaconTimer = null;
    _beacon?.close();
    _beacon = null;
    for (final WebSocket socket in _peers.values.toList()) {
      try {
        socket.add(GameMessage(MessageType.bye).encode());
        await socket.close(WebSocketStatus.normalClosure, 'host closed');
      } catch (_) {
        // Closing a dead socket is fine.
      }
    }
    _peers.clear();
    await _server?.close(force: true);
    _server = null;
    await _events.close();
  }
}
