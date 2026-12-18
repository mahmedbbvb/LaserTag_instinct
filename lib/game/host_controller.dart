import 'dart:async';

import '../detect/hit_test.dart';
import '../net/discovery.dart';
import '../net/lan_host.dart';
import '../net/protocol.dart';
import 'detection_settings.dart';
import 'game_config.dart';
import 'game_controller.dart';
import 'match_state.dart';

/// The phone that opened the room. It runs the server and owns the match.
class HostController extends GameController {
  HostController({
    required this.roomName,
    required this.roomCode,
    DetectionSettings? settings,
  }) : super(settings: settings ?? const DetectionSettings());

  final String roomName;
  final String roomCode;

  LanHost? _host;
  StreamSubscription<HostEvent>? _events;
  Timer? _pingTimer;

  List<String> addresses = <String>[];
  int port = 0;
  String? guestName;

  Future<void> start() async {
    final LanHost host = LanHost(roomName: roomName, roomCode: roomCode);
    _host = host;
    try {
      port = await host.start();
    } catch (e) {
      errorMessage = 'Could not open the room: $e';
      link = LinkState.failed;
      notifyListeners();
      return;
    }
    addresses = await localIPv4Addresses();
    myId = 'p1';
    state = MatchState.lobby(hostId: myId, hostName: roomName);
    link = LinkState.waitingForGuest;
    statusLine = 'Waiting for phone 2';
    _events = host.events.listen(_onHostEvent);
    _pingTimer = Timer.periodic(GameConfig.pingInterval, (_) => _ping());
    notifyListeners();
  }

  void _ping() {
    _host?.send('p2', GameMessage.ping(DateTime.now().millisecondsSinceEpoch));
  }

  void _onHostEvent(HostEvent event) {
    switch (event.kind) {
      case HostEventKind.peerConnected:
        statusLine = 'Phone 2 connected, checking its room code';
        notifyListeners();
        break;
      case HostEventKind.peerDisconnected:
        guestName = null;
        state?.removePlayer('p2');
        link = LinkState.waitingForGuest;
        statusLine = 'Phone 2 left the room';
        notifyListeners();
        break;
      case HostEventKind.peerMessage:
        final GameMessage? message = event.message;
        if (message != null) _onMessage(event.peerId, message);
        break;
    }
  }

  void _onMessage(String peerId, GameMessage message) {
    final LanHost? host = _host;
    if (host == null) return;

    switch (message.type) {
      case MessageType.hello:
        final int version = message.integer('v') ?? 0;
        if (version != GameConfig.protocolVersion) {
          host.send(
            peerId,
            GameMessage.error(
              'version',
              'The two phones run different versions of the app.',
            ),
          );
          return;
        }
        if ((message.str('code') ?? '') != roomCode) {
          host.send(
            peerId,
            GameMessage.error('wrong-code', 'That room code does not match.'),
          );
          statusLine = 'Phone 2 tried the wrong room code';
          notifyListeners();
          return;
        }
        guestName = message.str('name') ?? 'Player 2';
        final MatchState? current = state;
        if (current == null) return;
        current.addPlayer('p2', guestName!);
        current.phase = GamePhase.lobby;
        link = LinkState.connected;
        statusLine = '$guestName joined';
        host.send(peerId, GameMessage.welcome(youId: 'p2', state: current));
        host.broadcast(GameMessage.state(current));
        notifyListeners();
        break;

      case MessageType.fire:
        _applyRemoteShot(peerId, message);
        break;

      case MessageType.rematch:
        requestRematch();
        break;

      case MessageType.pong:
        final int? sentAt = message.integer('ts');
        if (sentAt != null) {
          pingMs = DateTime.now().millisecondsSinceEpoch - sentAt;
          notifyListeners();
        }
        break;

      case MessageType.bye:
        host.send(peerId, GameMessage(MessageType.bye));
        break;
    }
  }

  void _applyRemoteShot(String peerId, GameMessage message) {
    final LanHost? host = _host;
    final MatchState? current = state;
    if (host == null || current == null) return;

    final bool hit = message.boolean('hit') ?? false;
    final double confidence = message.number('conf') ?? 0;
    final String matched = message.str('matched') ?? 'none';

    final ShotRecord? record = current.registerShot(
      shooterId: peerId,
      hit: hit,
      confidence: confidence,
      matched: matched,
    );
    if (record == null) return;

    host.broadcast(GameMessage.state(current));
    host.broadcast(
      GameMessage.shot(
        shooter: peerId,
        target: record.target,
        hit: record.hit,
        damage: record.damage,
        confidence: record.confidence,
        matched: record.matched,
      ),
    );
    _emitFeedback(
      ShotFeedback(
        hit: record.hit,
        matched: record.matched,
        byMe: false,
        reason: 'phone 2 fired',
        seq: ++shotSeq,
      ),
    );
    notifyListeners();
  }

  @override
  Future<void> fire() async {
    final LanHost? host = _host;
    final MatchState? current = state;
    if (host == null || current == null || !current.isPlaying) return;

    final ShotAssessment assessment = assessNow();
    final ShotRecord? record = current.registerShot(
      shooterId: myId,
      hit: assessment.hit,
      confidence: assessment.confidence,
      matched: assessment.matched,
    );
    lastShot = assessment;
    _emitFeedback(
      ShotFeedback(
        hit: assessment.hit,
        matched: assessment.matched,
        byMe: true,
        reason: assessment.reason,
        seq: ++shotSeq,
      ),
    );
    if (record != null) {
      host.broadcast(GameMessage.state(current));
      host.broadcast(
        GameMessage.shot(
          shooter: myId,
          target: record.target,
          hit: record.hit,
          damage: record.damage,
          confidence: record.confidence,
          matched: record.matched,
        ),
      );
    }
    notifyListeners();
  }

  @override
  Future<void> requestStart() async {
    final MatchState? current = state;
    final LanHost? host = _host;
    if (current == null || host == null) return;
    if (current.players.length < 2) {
      statusLine = 'Phone 2 has not joined yet';
      notifyListeners();
      return;
    }
    current.startRound();
    host.broadcast(GameMessage.state(current));
    notifyListeners();
  }

  @override
  Future<void> requestRematch() async {
    final MatchState? current = state;
    final LanHost? host = _host;
    if (current == null || host == null) return;
    current.rematch();
    host.broadcast(GameMessage.state(current));
    notifyListeners();
  }

  void _emitFeedback(ShotFeedback feedback) {
    onFeedback?.call(feedback);
  }

  @override
  Future<void> shutdown() async {
    _pingTimer?.cancel();
    _pingTimer = null;
    await _events?.cancel();
    _events = null;
    await _host?.stop();
    _host = null;
    link = LinkState.idle;
  }
}
