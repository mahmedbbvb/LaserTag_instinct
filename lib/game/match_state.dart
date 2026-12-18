import 'game_config.dart';

enum GamePhase { lobby, playing, roundOver }

class PlayerScore {
  final String name;
  final int health;
  final int shots;
  final int hits;

  const PlayerScore({
    required this.name,
    this.health = GameConfig.maxHealth,
    this.shots = 0,
    this.hits = 0,
  });

  PlayerScore copyWith({String? name, int? health, int? shots, int? hits}) {
    return PlayerScore(
      name: name ?? this.name,
      health: health ?? this.health,
      shots: shots ?? this.shots,
      hits: hits ?? this.hits,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'hp': health,
        'shots': shots,
        'hits': hits,
      };

  static PlayerScore fromJson(Map<String, dynamic> json) {
    return PlayerScore(
      name: (json['name'] as String?) ?? 'Player',
      health: (json['hp'] as num?)?.toInt() ?? GameConfig.maxHealth,
      shots: (json['shots'] as num?)?.toInt() ?? 0,
      hits: (json['hits'] as num?)?.toInt() ?? 0,
    );
  }
}

class ShotRecord {
  final int atMs;
  final String shooter;
  final String target;
  final bool hit;
  final int damage;
  final double confidence;
  final String matched;

  const ShotRecord({
    required this.atMs,
    required this.shooter,
    required this.target,
    required this.hit,
    required this.damage,
    required this.confidence,
    required this.matched,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'at': atMs,
        'by': shooter,
        'on': target,
        'hit': hit,
        'dmg': damage,
        'conf': double.parse(confidence.toStringAsFixed(3)),
        'matched': matched,
      };

  static ShotRecord fromJson(Map<String, dynamic> json) {
    return ShotRecord(
      atMs: (json['at'] as num?)?.toInt() ?? 0,
      shooter: (json['by'] as String?) ?? '',
      target: (json['on'] as String?) ?? '',
      hit: (json['hit'] as bool?) ?? false,
      damage: (json['dmg'] as num?)?.toInt() ?? 0,
      confidence: (json['conf'] as num?)?.toDouble() ?? 0,
      matched: (json['matched'] as String?) ?? 'none',
    );
  }
}

/// The whole match, as both phones see it. The host owns this object; the
/// guest only ever replaces its copy with what the host sends.
class MatchState {
  GamePhase phase;
  int round;
  String? winnerId;
  final String hostId;
  final Map<String, PlayerScore> players;
  final List<ShotRecord> log;

  static const int maxLogEntries = 40;

  MatchState({
    required this.phase,
    required this.round,
    required this.hostId,
    required this.players,
    this.winnerId,
    List<ShotRecord>? log,
  }) : log = log ?? <ShotRecord>[];

  factory MatchState.lobby({
    required String hostId,
    required String hostName,
  }) {
    return MatchState(
      phase: GamePhase.lobby,
      round: 1,
      hostId: hostId,
      players: <String, PlayerScore>{
        hostId: PlayerScore(name: hostName),
      },
    );
  }

  MatchState copy() {
    return MatchState(
      phase: phase,
      round: round,
      hostId: hostId,
      winnerId: winnerId,
      players: players.map(
        (String id, PlayerScore p) => MapEntry<String, PlayerScore>(id, p),
      ),
      log: List<ShotRecord>.from(log),
    );
  }

  bool get isPlaying => phase == GamePhase.playing;
  bool get isOver => phase == GamePhase.roundOver;

  String? get guestId {
    for (final String id in players.keys) {
      if (id != hostId) return id;
    }
    return null;
  }

  String? opponentOf(String playerId) {
    for (final String id in players.keys) {
      if (id != playerId) return id;
    }
    return null;
  }

  void addPlayer(String id, String name) {
    players.putIfAbsent(id, () => PlayerScore(name: name));
  }

  void removePlayer(String id) {
    players.remove(id);
    if (phase != GamePhase.lobby) {
      phase = GamePhase.lobby;
      winnerId = null;
    }
  }

  void startRound() {
    if (players.length < 2) return;
    phase = GamePhase.playing;
    winnerId = null;
    for (final String id in players.keys.toList()) {
      players[id] = players[id]!.copyWith(health: GameConfig.maxHealth);
    }
  }

  void rematch() {
    round += 1;
    log.clear();
    for (final String id in players.keys.toList()) {
      players[id] = players[id]!.copyWith(
        health: GameConfig.maxHealth,
        shots: 0,
        hits: 0,
      );
    }
    phase = players.length < 2 ? GamePhase.lobby : GamePhase.playing;
    winnerId = null;
  }

  /// Applies one shot. Returns the record that was added, or null when the
  /// shot cannot count (round not running, unknown player, already dead).
  ShotRecord? registerShot({
    required String shooterId,
    required bool hit,
    required double confidence,
    required String matched,
    int damage = GameConfig.damagePerHit,
  }) {
    if (phase != GamePhase.playing) return null;
    final PlayerScore? shooter = players[shooterId];
    final String? targetId = opponentOf(shooterId);
    if (shooter == null || targetId == null) return null;
    final PlayerScore target = players[targetId]!;
    if (target.health <= 0) return null;

    final int appliedDamage = hit ? damage : 0;
    final int newHealth =
        hit ? (target.health - damage).clamp(0, GameConfig.maxHealth) : target.health;

    players[shooterId] = shooter.copyWith(
      shots: shooter.shots + 1,
      hits: shooter.hits + (hit ? 1 : 0),
    );
    players[targetId] = target.copyWith(health: newHealth);

    final ShotRecord record = ShotRecord(
      atMs: DateTime.now().millisecondsSinceEpoch,
      shooter: shooterId,
      target: targetId,
      hit: hit,
      damage: appliedDamage,
      confidence: confidence,
      matched: matched,
    );
    log.add(record);
    if (log.length > maxLogEntries) {
      log.removeRange(0, log.length - maxLogEntries);
    }

    if (hit && newHealth <= 0) {
      phase = GamePhase.roundOver;
      winnerId = shooterId;
    }
    return record;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'phase': phase.name,
        'round': round,
        'winner': winnerId,
        'host': hostId,
        'players': players.map(
          (String id, PlayerScore p) =>
              MapEntry<String, dynamic>(id, p.toJson()),
        ),
        'log': log.map((ShotRecord r) => r.toJson()).toList(),
      };

  static MatchState fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> rawPlayers =
        (json['players'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final Map<String, PlayerScore> players = <String, PlayerScore>{};
    rawPlayers.forEach((String id, dynamic value) {
      if (value is Map<String, dynamic>) {
        players[id] = PlayerScore.fromJson(value);
      }
    });
    final List<dynamic> rawLog = (json['log'] as List<dynamic>?) ?? <dynamic>[];
    return MatchState(
      phase: GamePhase.values.firstWhere(
        (GamePhase p) => p.name == json['phase'],
        orElse: () => GamePhase.lobby,
      ),
      round: (json['round'] as num?)?.toInt() ?? 1,
      hostId: (json['host'] as String?) ?? 'p1',
      winnerId: json['winner'] as String?,
      players: players,
      log: rawLog
          .whereType<Map<String, dynamic>>()
          .map(ShotRecord.fromJson)
          .toList(),
    );
  }
}
