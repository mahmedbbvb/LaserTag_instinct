import 'dart:async';

import '../detect/hit_test.dart';
import '../net/lan_client.dart';
import '../net/protocol.dart';
import 'detection_settings.dart';
import 'game_config.dart';
import 'game_controller.dart';
import 'match_state.dart';
import 'weapons.dart';

/// A phone that joined the room. It mirrors the host's match and asks the host
/// to apply its shots.
class ClientController extends GameController {
  ClientController({DetectionSettings? settings})
      : super(settings: settings ?? const DetectionSettings());

  LanClient? _client;
  StreamSubscription<GameMessage>? _messages;
  StreamSubscription<LinkStatus>? _status;
  Timer? _pingTimer;
  bool _readySent = false;

  Future<bool> connect({
    required String address,
    required int port,
    required String code,
    required String name,
  }) async {
    final LanClient client = LanClient();
    _client = client;
    link = LinkState.connecting;
    statusLine = 'Connecting to $address';
    notifyListeners();

    _status = client.status.listen((LinkStatus status) {
      if (status == LinkStatus.closed || status == LinkStatus.failed) {
        if (link == LinkState.connected || link == LinkState.connecting) {
          link = LinkState.failed;
          errorMessage = client.lastError ?? 'The connection to the host closed.';
          notifyListeners();
        }
      }
    });
    _messages = client.messages.listen(_onMessage);

    final bool ok = await client.connect(address, port);
    if (!ok) {
      link = LinkState.failed;
      errorMessage = client.lastError ?? 'Could not reach the host.';
      notifyListeners();
      return false;
    }

    client.send(
      GameMessage.hello(
        version: GameConfig.protocolVersion,
        code: code,
        name: name,
      ),
    );
    link = LinkState.connected;
    statusLine = 'Connected, waiting for the host';
    _pingTimer = Timer.periodic(GameConfig.pingInterval, (_) {
      client.send(GameMessage.ping(DateTime.now().millisecondsSinceEpoch));
    });
    notifyListeners();
    return true;
  }

  void _onMessage(GameMessage message) {
    switch (message.type) {
      case MessageType.welcome:
        myId = message.str('you') ?? 'p2';
        final MatchState? incoming = message.matchState();
        if (incoming != null) state = incoming;
        link = LinkState.connected;
        statusLine = 'In the room';
        _readySent = false;
        notifyListeners();
        break;

      case MessageType.state:
        final MatchState? incoming = message.matchState();
        if (incoming != null) {
          state = incoming;
          notifyListeners();
        }
        break;

      case MessageType.shot:
        final bool hit = message.boolean('hit') ?? false;
        final bool byMe = (message.str('by') ?? '') == myId;
        final String matched = message.str('matched') ?? 'none';
        final int damage = message.integer('dmg') ?? 0;
        onFeedback?.call(
          ShotFeedback(
            hit: hit,
            matched: matched,
            byMe: byMe,
            reason: byMe ? 'you fired' : 'you were hit',
            seq: ++shotSeq,
            damage: damage,
            targetId: message.str('on') ?? '',
          ),
        );
        notifyListeners();
        break;

      case MessageType.error:
        errorMessage = message.str('message') ?? 'The host refused the connection.';
        statusLine = errorMessage;
        link = LinkState.failed;
        notifyListeners();
        break;

      case MessageType.pong:
        final int? sentAt = message.integer('ts');
        if (sentAt != null) {
          pingMs = DateTime.now().millisecondsSinceEpoch - sentAt;
          notifyListeners();
        }
        break;

      case MessageType.bye:
        link = LinkState.failed;
        statusLine = 'The host closed the room';
        notifyListeners();
        break;
    }
  }

  @override
  Future<void> fire() async {
    final LanClient? client = _client;
    final MatchState? match = state;
    if (client == null || match == null || !match.isPlaying) return;
    final String? targetId = resolveTargetId();
    if (targetId == null) return;

    final WeaponSpec weapon = WeaponSpec.byId(match.players[myId]?.weaponId);
    final ShotAssessment assessment = assessNow();
    lastShot = assessment;
    onTrigger?.call();
    client.send(
      GameMessage.fire(
        seq: ++shotSeq,
        target: targetId,
        hit: assessment.hit,
        confidence: assessment.confidence,
        matched: assessment.matched,
        weaponId: weapon.id,
      ),
    );
    notifyListeners();
  }

  @override
  Future<void> throwGrenade() async {
    final LanClient? client = _client;
    final MatchState? match = state;
    if (client == null || match == null || !match.isPlaying) return;
    if (grenades <= 0) return;
    grenades -= 1;
    final String? targetId = resolveTargetId();
    client.send(
      GameMessage.blast(
        seq: ++shotSeq,
        victims: targetId == null ? const <String>[] : <String>[targetId],
        weaponId: 'grenade',
      ),
    );
    notifyListeners();
  }

  @override
  Future<void> requestHeal(int amount) async {
    _client?.send(GameMessage.heal(amount));
  }

  @override
  Future<void> setReady(bool ready) async {
    _client?.send(GameMessage.ready(ready));
    _readySent = ready;
    notifyListeners();
  }

  bool get readySent => _readySent;

  @override
  Future<void> chooseWeapon(String weaponId) async {
    _client?.send(GameMessage.weapon(WeaponSpec.byId(weaponId).id));
  }

  @override
  Future<void> requestStart() async {
    // Only the host starts a round.
  }

  @override
  Future<void> requestNextRound() async {
    _client?.send(GameMessage(MessageType.nextRound));
  }

  @override
  Future<void> requestRematch() async {
    _client?.send(GameMessage(MessageType.rematch));
  }

  @override
  Future<void> shutdown() async {
    _pingTimer?.cancel();
    _pingTimer = null;
    await _messages?.cancel();
    await _status?.cancel();
    await _client?.close();
    _client = null;
    link = LinkState.idle;
  }
}
