import 'dart:async';

import '../detect/hit_test.dart';
import '../net/discovery.dart';
import '../net/lan_host.dart';
import '../net/protocol.dart';
import 'detection_settings.dart';
import 'game_config.dart';
import 'game_controller.dart';
import 'match_state.dart';
import 'weapons.dart';

/// The phone that opened the room. It runs the server, owns the match, and is
/// the only side that applies damage.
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
  Timer? _clockTimer;
  Timer? _autoNextTimer;

  /// Connection id (c1, c2, ...) to player id (p2, p3, p4).
  final Map<String, String> _playerByConnection = <String, String>{};
  final Map<String, String> _connectionByPlayer = <String, String>{};

  List<String> addresses = <String>[];
  int port = 0;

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
    state = MatchState.lobby(
      hostId: myId,
      hostName: roomName,
      roundsToWin: GameConfig.roundsToWin,
    );
    link = LinkState.waitingForGuest;
    statusLine = 'Waiting for players';
    _events = host.events.listen(_onHostEvent);
    _pingTimer = Timer.periodic(GameConfig.pingInterval, (_) => _pingAll());
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    notifyListeners();
  }

  void _pingAll() {
    _host?.broadcast(GameMessage.ping(DateTime.now().millisecondsSinceEpoch));
  }

  /// Round clock and the automatic move to the next round.
  void _tick() {
    final MatchState? match = state;
    if (match == null) return;
    if (match.phase == GamePhase.playing) {
      final int? startedAt = match.roundStartedAtMs;
      if (startedAt != null &&
          DateTime.now().millisecondsSinceEpoch - startedAt >
              GameConfig.roundSeconds * 1000) {
        match.endRoundOnTime();
        _host?.broadcast(GameMessage.state(match));
      }
      notifyListeners();
      return;
    }
    if (match.phase == GamePhase.roundOver) {
      _autoNextTimer ??= Timer(const Duration(seconds: 8), () {
        _autoNextTimer = null;
        requestNextRound();
      });
    }
  }

  void _onHostEvent(HostEvent event) {
    switch (event.kind) {
      case HostEventKind.peerConnected:
        statusLine = 'A phone is connecting';
        notifyListeners();
        break;
      case HostEventKind.peerDisconnected:
        _dropConnection(event.peerId);
        break;
      case HostEventKind.peerMessage:
        final GameMessage? message = event.message;
        if (message != null) _onMessage(event.peerId, message);
        break;
    }
  }

  void _dropConnection(String connectionId) {
    final String? playerId = _playerByConnection.remove(connectionId);
    if (playerId == null) return;
    _connectionByPlayer.remove(playerId);
    final MatchState? match = state;
    if (match == null) return;
    match.removePlayer(playerId);
    _host?.broadcast(GameMessage.state(match));
    statusLine = 'A player left';
    if (match.players.length <= 1) link = LinkState.waitingForGuest;
    notifyListeners();
  }

  String? _nextFreePlayerId() {
    final MatchState? match = state;
    if (match == null) return null;
    for (int i = 2; i <= GameConfig.maxPlayers; i++) {
      final String id = 'p$i';
      if (!match.players.containsKey(id)) return id;
    }
    return null;
  }

  void _onMessage(String connectionId, GameMessage message) {
    final LanHost? host = _host;
    final MatchState? match = state;
    if (host == null || match == null) return;
    final String? playerId = _playerByConnection[connectionId];

    switch (message.type) {
      case MessageType.hello:
        final int version = message.integer('v') ?? 0;
        if (version != GameConfig.protocolVersion) {
          host.send(
            connectionId,
            GameMessage.error(
              'version',
              'The phones run different versions of the app.',
            ),
          );
          return;
        }
        if ((message.str('code') ?? '') != roomCode) {
          host.send(
            connectionId,
            GameMessage.error('wrong-code', 'That room code does not match.'),
          );
          statusLine = 'Someone tried the wrong room code';
          notifyListeners();
          return;
        }
        if (playerId != null) {
          host.send(connectionId, GameMessage.welcome(youId: playerId, state: match));
          return;
        }
        final String? freeId = _nextFreePlayerId();
        if (freeId == null) {
          host.send(connectionId, GameMessage.error('room-full', 'The room is full.'));
          return;
        }
        final String name = _uniqueName(message.str('name') ?? 'Player');
        _playerByConnection[connectionId] = freeId;
        _connectionByPlayer[freeId] = connectionId;
        match.addPlayer(freeId, name);
        link = LinkState.connected;
        statusLine = '$name joined';
        host.send(connectionId, GameMessage.welcome(youId: freeId, state: match));
        host.broadcast(GameMessage.state(match));
        notifyListeners();
        break;

      case MessageType.ready:
        if (playerId == null) return;
        match.setReady(playerId, message.boolean('ready') ?? false);
        host.broadcast(GameMessage.state(match));
        notifyListeners();
        break;

      case MessageType.weapon:
        if (playerId == null) return;
        final String? weaponId = message.str('id');
        if (weaponId == null) return;
        match.setWeapon(playerId, WeaponSpec.byId(weaponId).id);
        host.broadcast(GameMessage.state(match));
        notifyListeners();
        break;

      case MessageType.fire:
        if (playerId == null) return;
        _applyRemoteShot(playerId, message);
        break;

      case MessageType.blast:
        if (playerId == null) return;
        _applyRemoteBlast(playerId, message);
        break;

      case MessageType.nextRound:
        if (playerId != null) requestNextRound();
        break;

      case MessageType.heal:
        if (playerId == null) return;
        final int amount = message.integer('amount') ?? 0;
        if (match.heal(playerId, amount) > 0) {
          _host?.broadcast(GameMessage.state(match));
          notifyListeners();
        }
        break;

      case MessageType.rematch:
        if (playerId != null) requestRematch();
        break;

      case MessageType.pong:
        final int? sentAt = message.integer('ts');
        if (sentAt != null) {
          pingMs = DateTime.now().millisecondsSinceEpoch - sentAt;
          notifyListeners();
        }
        break;

      case MessageType.bye:
        _dropConnection(connectionId);
        break;
    }
  }

  void _applyRemoteShot(String shooterId, GameMessage message) {
    final LanHost? host = _host;
    final MatchState? match = state;
    if (host == null || match == null) return;

    final WeaponSpec weapon = WeaponSpec.byId(message.str('weapon'));
    final String matched = message.str('matched') ?? 'none';
    final String target = message.str('target') ?? '';
    final bool hit = message.boolean('hit') ?? false;

    final ShotRecord? record = match.registerShot(
      shooterId: shooterId,
      targetId: target,
      hit: hit,
      confidence: message.number('conf') ?? 0,
      matched: matched,
      weaponId: weapon.id,
      damage: weapon.damageFor(matched),
    );
    if (record == null) return;

    _publishShot(record);
    onFeedback?.call(
      ShotFeedback(
        hit: record.hit,
        matched: record.matched,
        byMe: false,
        reason: 'hit on you',
        seq: ++shotSeq,
        damage: record.damage,
        targetId: record.target,
      ),
    );
    notifyListeners();
  }

  void _applyRemoteBlast(String shooterId, GameMessage message) {
    final MatchState? match = state;
    if (match == null) return;
    final List<ShotRecord> records = match.registerBlast(
      shooterId: shooterId,
      victimIds: message.stringList('victims'),
      damage: WeaponSpec.grenadeDamage,
      weaponId: 'grenade',
    );
    if (records.isEmpty) return;
    _host?.broadcast(GameMessage.state(match));
    for (final ShotRecord record in records) {
      _host?.broadcast(
        GameMessage.shot(
          shooter: record.shooter,
          target: record.target,
          hit: record.hit,
          damage: record.damage,
          confidence: record.confidence,
          matched: record.matched,
          weaponId: record.weaponId,
        ),
      );
    }
    onFeedback?.call(
      ShotFeedback(
        hit: true,
        matched: 'blast',
        byMe: false,
        reason: 'grenade',
        seq: ++shotSeq,
        damage: WeaponSpec.grenadeDamage,
        targetId: records.first.target,
      ),
    );
    notifyListeners();
  }

  void _publishShot(ShotRecord record) {
    final MatchState? match = state;
    final LanHost? host = _host;
    if (match == null || host == null) return;
    host.broadcast(GameMessage.state(match));
    host.broadcast(
      GameMessage.shot(
        shooter: record.shooter,
        target: record.target,
        hit: record.hit,
        damage: record.damage,
        confidence: record.confidence,
        matched: record.matched,
        weaponId: record.weaponId,
      ),
    );
  }

  @override
  Future<void> fire() async {
    final MatchState? match = state;
    if (match == null || !match.isPlaying) return;
    final String? targetId = resolveTargetId();
    if (targetId == null) return;

    final WeaponSpec weapon = WeaponSpec.byId(match.players[myId]?.weaponId);
    final ShotAssessment assessment = assessNow();
    final ShotRecord? record = match.registerShot(
      shooterId: myId,
      targetId: targetId,
      hit: assessment.hit,
      confidence: assessment.confidence,
      matched: assessment.matched,
      weaponId: weapon.id,
      damage: weapon.damageFor(assessment.matched),
    );
    lastShot = assessment;
    onFeedback?.call(
      ShotFeedback(
        hit: assessment.hit,
        matched: assessment.matched,
        byMe: true,
        reason: assessment.reason,
        seq: ++shotSeq,
        damage: record?.damage ?? 0,
        targetId: targetId,
      ),
    );
    if (record != null) _publishShot(record);
    notifyListeners();
  }

  @override
  Future<void> throwGrenade() async {
    final MatchState? match = state;
    if (match == null || !match.isPlaying || grenades <= 0) return;
    grenades -= 1;
    final String? targetId = resolveTargetId();
    final List<ShotRecord> records = match.registerBlast(
      shooterId: myId,
      victimIds: targetId == null ? const <String>[] : <String>[targetId],
      damage: WeaponSpec.grenadeDamage,
      weaponId: 'grenade',
    );
    if (records.isNotEmpty) {
      _host?.broadcast(GameMessage.state(match));
      for (final ShotRecord record in records) {
        _host?.broadcast(
          GameMessage.shot(
            shooter: record.shooter,
            target: record.target,
            hit: record.hit,
            damage: record.damage,
            confidence: record.confidence,
            matched: record.matched,
            weaponId: record.weaponId,
          ),
        );
      }
    }
    notifyListeners();
  }

  @override
  Future<void> requestHeal(int amount) async {
    final MatchState? match = state;
    if (match == null) return;
    if (match.heal(myId, amount) > 0) {
      _host?.broadcast(GameMessage.state(match));
      notifyListeners();
    }
  }

  @override
  Future<void> setReady(bool ready) async {
    final MatchState? match = state;
    if (match == null) return;
    match.setReady(myId, ready);
    _host?.broadcast(GameMessage.state(match));
    notifyListeners();
  }

  @override
  Future<void> chooseWeapon(String weaponId) async {
    final MatchState? match = state;
    if (match == null) return;
    match.setWeapon(myId, WeaponSpec.byId(weaponId).id);
    _host?.broadcast(GameMessage.state(match));
    notifyListeners();
  }

  @override
  Future<void> requestStart() async {
    final MatchState? match = state;
    final LanHost? host = _host;
    if (match == null || host == null) return;
    if (match.players.length < 2) {
      statusLine = 'Waiting for at least one more player';
      notifyListeners();
      return;
    }
    match.startRound();
    host.broadcast(GameMessage.state(match));
    notifyListeners();
  }

  @override
  Future<void> requestNextRound() async {
    final MatchState? match = state;
    final LanHost? host = _host;
    if (match == null || host == null) return;
    if (match.phase != GamePhase.roundOver) return;
    _autoNextTimer?.cancel();
    _autoNextTimer = null;
    match.nextRound();
    host.broadcast(GameMessage.state(match));
    notifyListeners();
  }

  @override
  Future<void> requestRematch() async {
    final MatchState? match = state;
    final LanHost? host = _host;
    if (match == null || host == null) return;
    _autoNextTimer?.cancel();
    _autoNextTimer = null;
    match.rematch();
    host.broadcast(GameMessage.state(match));
    notifyListeners();
  }

  /// Two phones can easily be called the same thing, and the room needs names
  /// it can tell apart: the target chips and the kill feed show them, and a
  /// player picking "Ali" out of three "Ali"s cannot aim at anyone.
  String _uniqueName(String asked) {
    final String base = asked.trim().isEmpty ? 'Player' : asked.trim();
    final Set<String> taken = state?.players.values
            .map((PlayerScore player) => player.name)
            .toSet() ??
        <String>{};
    if (!taken.contains(base)) return base;
    for (int i = 2; i < 10; i++) {
      final String candidate = '$base $i';
      if (!taken.contains(candidate)) return candidate;
    }
    return base;
  }

  @override
  Future<void> shutdown() async {
    _pingTimer?.cancel();
    _pingTimer = null;
    _clockTimer?.cancel();
    _clockTimer = null;
    _autoNextTimer?.cancel();
    _autoNextTimer = null;
    await _events?.cancel();
    _events = null;
    await _host?.stop();
    _host = null;
    link = LinkState.idle;
  }
}
