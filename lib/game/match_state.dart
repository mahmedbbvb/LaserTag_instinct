import 'game_config.dart';

enum GamePhase { lobby, playing, roundOver, matchOver }

/// One player in the match. The host owns this; guests only ever see a copy.
class PlayerScore {
  final String name;
  final int health;
  final int shots;
  final int hits;
  final int deaths;
  final int roundsWon;
  final bool ready;

  /// Weapon chosen in the lobby, see `weapons.dart`.
  final String weaponId;

  /// 0..3, picks the player's colour. Also the band colour on their screen.
  final int colorIndex;

  const PlayerScore({
    required this.name,
    this.health = GameConfig.maxHealth,
    this.shots = 0,
    this.hits = 0,
    this.deaths = 0,
    this.roundsWon = 0,
    this.ready = false,
    this.weaponId = 'pistol',
    this.colorIndex = 0,
  });

  bool get alive => health > 0;

  PlayerScore copyWith({
    String? name,
    int? health,
    int? shots,
    int? hits,
    int? deaths,
    int? roundsWon,
    bool? ready,
    String? weaponId,
    int? colorIndex,
  }) {
    return PlayerScore(
      name: name ?? this.name,
      health: health ?? this.health,
      shots: shots ?? this.shots,
      hits: hits ?? this.hits,
      deaths: deaths ?? this.deaths,
      roundsWon: roundsWon ?? this.roundsWon,
      ready: ready ?? this.ready,
      weaponId: weaponId ?? this.weaponId,
      colorIndex: colorIndex ?? this.colorIndex,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'hp': health,
        'shots': shots,
        'hits': hits,
        'deaths': deaths,
        'rounds': roundsWon,
        'ready': ready,
        'weapon': weaponId,
        'color': colorIndex,
      };

  static PlayerScore fromJson(Map<String, dynamic> json) {
    return PlayerScore(
      name: (json['name'] as String?) ?? 'Player',
      health: (json['hp'] as num?)?.toInt() ?? GameConfig.maxHealth,
      shots: (json['shots'] as num?)?.toInt() ?? 0,
      hits: (json['hits'] as num?)?.toInt() ?? 0,
      deaths: (json['deaths'] as num?)?.toInt() ?? 0,
      roundsWon: (json['rounds'] as num?)?.toInt() ?? 0,
      ready: (json['ready'] as bool?) ?? false,
      weaponId: (json['weapon'] as String?) ?? 'pistol',
      colorIndex: (json['color'] as num?)?.toInt() ?? 0,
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
  final String weaponId;

  const ShotRecord({
    required this.atMs,
    required this.shooter,
    required this.target,
    required this.hit,
    required this.damage,
    required this.confidence,
    required this.matched,
    this.weaponId = 'pistol',
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'at': atMs,
        'by': shooter,
        'on': target,
        'hit': hit,
        'dmg': damage,
        'conf': double.parse(confidence.toStringAsFixed(3)),
        'matched': matched,
        'weapon': weaponId,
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
      weaponId: (json['weapon'] as String?) ?? 'pistol',
    );
  }
}

/// One line in the kill feed: who tagged whom, with what.
class KillRecord {
  final int atMs;
  final String killer;
  final String victim;
  final String weaponId;

  const KillRecord({
    required this.atMs,
    required this.killer,
    required this.victim,
    required this.weaponId,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'at': atMs,
        'by': killer,
        'on': victim,
        'weapon': weaponId,
      };

  static KillRecord fromJson(Map<String, dynamic> json) {
    return KillRecord(
      atMs: (json['at'] as num?)?.toInt() ?? 0,
      killer: (json['by'] as String?) ?? '',
      victim: (json['on'] as String?) ?? '',
      weaponId: (json['weapon'] as String?) ?? 'pistol',
    );
  }
}

/// The whole match, as every phone sees it.
///
/// Free for all, up to [maxPlayers], best of [roundsToWin]. The host is the
/// only writer: it applies damage, decides rounds and broadcasts this object.
class MatchState {
  GamePhase phase;
  int round;
  final int roundsToWin;
  final String hostId;
  String? roundWinnerId;
  String? matchWinnerId;
  final Map<String, PlayerScore> players;
  final List<ShotRecord> log;
  final List<KillRecord> killFeed;

  /// Wall clock when the current round began, for the match timer.
  int? roundStartedAtMs;

  static const int maxPlayers = 4;
  static const int maxLogEntries = 60;
  static const int maxKillFeedEntries = 8;

  MatchState({
    required this.phase,
    required this.round,
    required this.hostId,
    required this.players,
    this.roundsToWin = 2,
    this.roundWinnerId,
    this.matchWinnerId,
    this.roundStartedAtMs,
    List<ShotRecord>? log,
    List<KillRecord>? killFeed,
  })  : log = log ?? <ShotRecord>[],
        killFeed = killFeed ?? <KillRecord>[];

  factory MatchState.lobby({
    required String hostId,
    required String hostName,
    int roundsToWin = 2,
  }) {
    return MatchState(
      phase: GamePhase.lobby,
      round: 1,
      hostId: hostId,
      roundsToWin: roundsToWin,
      players: <String, PlayerScore>{
        hostId: PlayerScore(name: hostName, ready: true, colorIndex: 0),
      },
    );
  }

  MatchState copy() => MatchState.fromJson(toJson());

  bool get isPlaying => phase == GamePhase.playing;
  bool get isOver => phase == GamePhase.roundOver || phase == GamePhase.matchOver;
  bool get isMatchOver => phase == GamePhase.matchOver;
  bool get isFull => players.length >= maxPlayers;

  List<String> get playerIds => players.keys.toList();

  /// Everyone except [playerId], in join order.
  List<String> othersOf(String playerId) =>
      players.keys.where((String id) => id != playerId).toList();

  int get aliveCount =>
      players.values.where((PlayerScore player) => player.alive).length;

  /// Round winner decided by remaining health when time runs out.
  String? leaderByHealth() {
    String? best;
    int bestHealth = -1;
    for (final MapEntry<String, PlayerScore> entry in players.entries) {
      if (entry.value.health > bestHealth) {
        bestHealth = entry.value.health;
        best = entry.key;
      }
    }
    return best;
  }

  bool addPlayer(String id, String name) {
    if (players.length >= maxPlayers || players.containsKey(id)) return false;
    final int colorIndex = _nextColorIndex();
    players[id] = PlayerScore(name: name, colorIndex: colorIndex);
    return true;
  }

  int _nextColorIndex() {
    for (int candidate = 0; candidate < maxPlayers; candidate++) {
      final bool taken =
          players.values.any((PlayerScore p) => p.colorIndex == candidate);
      if (!taken) return candidate;
    }
    return players.length % maxPlayers;
  }

  void removePlayer(String id) {
    players.remove(id);
    if (phase != GamePhase.lobby) {
      // Losing a player mid-match ends the round for everyone still here.
      phase = GamePhase.lobby;
      roundWinnerId = null;
      roundStartedAtMs = null;
      for (final String other in players.keys.toList()) {
        players[other] = players[other]!.copyWith(
          health: GameConfig.maxHealth,
          ready: true,
        );
      }
    }
  }

  void setReady(String id, bool ready) {
    final PlayerScore? player = players[id];
    if (player == null || phase != GamePhase.lobby) return;
    players[id] = player.copyWith(ready: ready);
  }

  void setWeapon(String id, String weaponId) {
    final PlayerScore? player = players[id];
    if (player == null || phase != GamePhase.lobby) return;
    players[id] = player.copyWith(weaponId: weaponId);
  }

  /// True when the host may start: at least two players and everyone ready.
  bool get canStart =>
      players.length >= 2 && players.values.every((PlayerScore p) => p.ready);

  void startRound() {
    if (players.length < 2) return;
    phase = GamePhase.playing;
    roundWinnerId = null;
    roundStartedAtMs = DateTime.now().millisecondsSinceEpoch;
    for (final String id in players.keys.toList()) {
      players[id] = players[id]!.copyWith(health: GameConfig.maxHealth);
    }
    log.clear();
  }

  /// Called by the host when the round is over and everyone is back in.
  void nextRound() {
    if (phase != GamePhase.roundOver) return;
    if ((players[roundWinnerId ?? '']?.roundsWon ?? 0) >= roundsToWin) {
      phase = GamePhase.matchOver;
      matchWinnerId = roundWinnerId;
      return;
    }
    round += 1;
    startRound();
  }

  /// Full reset, back to the lobby with the same players.
  void rematch() {
    phase = GamePhase.lobby;
    round = 1;
    roundWinnerId = null;
    matchWinnerId = null;
    roundStartedAtMs = null;
    log.clear();
    killFeed.clear();
    for (final String id in players.keys.toList()) {
      players[id] = players[id]!.copyWith(
        health: GameConfig.maxHealth,
        shots: 0,
        hits: 0,
        deaths: 0,
        roundsWon: 0,
        ready: true,
      );
    }
  }

  /// Applies one shot from [shooterId] at [targetId].
  ///
  /// Returns the record, or null when the shot cannot count (round not
  /// running, unknown or dead target, shooting yourself).
  ShotRecord? registerShot({
    required String shooterId,
    required String targetId,
    required bool hit,
    required double confidence,
    required String matched,
    required String weaponId,
    required int damage,
  }) {
    if (phase != GamePhase.playing) return null;
    if (shooterId == targetId) return null;
    final PlayerScore? shooter = players[shooterId];
    final PlayerScore? target = players[targetId];
    if (shooter == null || target == null || !target.alive) return null;

    final int appliedDamage = hit ? damage : 0;
    final int newHealth =
        hit ? (target.health - damage).clamp(0, GameConfig.maxHealth) : target.health;

    players[shooterId] = shooter.copyWith(
      shots: shooter.shots + 1,
      hits: shooter.hits + (hit ? 1 : 0),
    );
    players[targetId] = target.copyWith(
      health: newHealth,
      deaths: target.deaths + (hit && newHealth == 0 ? 1 : 0),
    );

    final int now = DateTime.now().millisecondsSinceEpoch;
    final ShotRecord record = ShotRecord(
      atMs: now,
      shooter: shooterId,
      target: targetId,
      hit: hit,
      damage: appliedDamage,
      confidence: confidence,
      matched: matched,
      weaponId: weaponId,
    );
    log.add(record);
    if (log.length > maxLogEntries) {
      log.removeRange(0, log.length - maxLogEntries);
    }

    if (hit && newHealth == 0) {
      killFeed.add(
        KillRecord(
          atMs: now,
          killer: shooterId,
          victim: targetId,
          weaponId: weaponId,
        ),
      );
      if (killFeed.length > maxKillFeedEntries) {
        killFeed.removeRange(0, killFeed.length - maxKillFeedEntries);
      }
      _endRound(winnerId: shooterId);
    }

    return record;
  }

  /// Applies a grenade blast: damage to every player inside the radius.
  /// [victimIds] is decided by the thrower's phone and validated by the host.
  List<ShotRecord> registerBlast({
    required String shooterId,
    required List<String> victimIds,
    required int damage,
    required String weaponId,
  }) {
    if (phase != GamePhase.playing) return <ShotRecord>[];
    final List<ShotRecord> records = <ShotRecord>[];
    for (final String victimId in victimIds) {
      if (victimId == shooterId) continue;
      final PlayerScore? victim = players[victimId];
      if (victim == null || !victim.alive) continue;
      final int newHealth = (victim.health - damage).clamp(0, GameConfig.maxHealth);
      final int now = DateTime.now().millisecondsSinceEpoch;
      players[victimId] = victim.copyWith(
        health: newHealth,
        deaths: victim.deaths + (newHealth == 0 ? 1 : 0),
      );
      records.add(
        ShotRecord(
          atMs: now,
          shooter: shooterId,
          target: victimId,
          hit: true,
          damage: damage,
          confidence: 1,
          matched: 'blast',
          weaponId: weaponId,
        ),
      );
      if (newHealth == 0) {
        killFeed.add(
          KillRecord(
            atMs: now,
            killer: shooterId,
            victim: victimId,
            weaponId: weaponId,
          ),
        );
        if (killFeed.length > maxKillFeedEntries) {
          killFeed.removeRange(0, killFeed.length - maxKillFeedEntries);
        }
      }
    }
    if (records.isEmpty) return records;
    log.addAll(records);
    if (log.length > maxLogEntries) {
      log.removeRange(0, log.length - maxLogEntries);
    }
    final String? lastKiller = killFeed.isEmpty ? null : killFeed.last.killer;
    if (phase == GamePhase.playing && lastKiller == shooterId) {
      _endRound(winnerId: shooterId);
    }
    return records;
  }

  /// A health pickup: only the host applies this, because health is shared.
  int heal(String playerId, int amount) {
    if (phase != GamePhase.playing) return 0;
    final PlayerScore? player = players[playerId];
    if (player == null || !player.alive) return 0;
    final int healed =
        (GameConfig.maxHealth - player.health).clamp(0, amount).toInt();
    if (healed <= 0) return 0;
    players[playerId] = player.copyWith(health: player.health + healed);
    return healed;
  }

  void _endRound({required String winnerId}) {
    if (phase != GamePhase.playing) return;
    phase = GamePhase.roundOver;
    roundWinnerId = winnerId;
    final PlayerScore? winner = players[winnerId];
    if (winner != null) {
      players[winnerId] = winner.copyWith(roundsWon: winner.roundsWon + 1);
    }
    if ((players[winnerId]?.roundsWon ?? 0) >= roundsToWin) {
      phase = GamePhase.matchOver;
      matchWinnerId = winnerId;
    }
  }

  /// Called by the host when the round timer runs out: highest health wins.
  void endRoundOnTime() {
    if (phase != GamePhase.playing) return;
    final String? leader = leaderByHealth();
    if (leader == null) return;
    _endRound(winnerId: leader);
  }

  /// Standings, best first: rounds won, then kills, then fewer deaths.
  List<MapEntry<String, PlayerScore>> standings() {
    final List<MapEntry<String, PlayerScore>> entries = players.entries.toList();
    entries.sort((MapEntry<String, PlayerScore> a, MapEntry<String, PlayerScore> b) {
      final int byRounds = b.value.roundsWon.compareTo(a.value.roundsWon);
      if (byRounds != 0) return byRounds;
      final int byHits = b.value.hits.compareTo(a.value.hits);
      if (byHits != 0) return byHits;
      return a.value.deaths.compareTo(b.value.deaths);
    });
    return entries;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'phase': phase.name,
        'round': round,
        'bestOf': roundsToWin,
        'winner': roundWinnerId,
        'matchWinner': matchWinnerId,
        'host': hostId,
        'startedAt': roundStartedAtMs,
        'players': players.map(
          (String id, PlayerScore p) =>
              MapEntry<String, dynamic>(id, p.toJson()),
        ),
        'log': log.map((ShotRecord r) => r.toJson()).toList(),
        'feed': killFeed.map((KillRecord k) => k.toJson()).toList(),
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
    final List<dynamic> rawFeed = (json['feed'] as List<dynamic>?) ?? <dynamic>[];
    return MatchState(
      phase: GamePhase.values.firstWhere(
        (GamePhase p) => p.name == json['phase'],
        orElse: () => GamePhase.lobby,
      ),
      round: (json['round'] as num?)?.toInt() ?? 1,
      roundsToWin: (json['bestOf'] as num?)?.toInt() ?? 2,
      hostId: (json['host'] as String?) ?? 'p1',
      roundWinnerId: json['winner'] as String?,
      matchWinnerId: json['matchWinner'] as String?,
      roundStartedAtMs: (json['startedAt'] as num?)?.toInt(),
      players: players,
      log: rawLog
          .whereType<Map<String, dynamic>>()
          .map(ShotRecord.fromJson)
          .toList(),
      killFeed: rawFeed
          .whereType<Map<String, dynamic>>()
          .map(KillRecord.fromJson)
          .toList(),
    );
  }
}
