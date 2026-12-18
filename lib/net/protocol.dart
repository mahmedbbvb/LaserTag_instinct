import 'dart:convert';

import '../game/match_state.dart';

class MessageType {
  static const String hello = 'hello';
  static const String welcome = 'welcome';
  static const String error = 'error';
  static const String state = 'state';
  static const String fire = 'fire';
  static const String shot = 'shot';
  static const String blast = 'blast';
  static const String rematch = 'rematch';
  static const String nextRound = 'next';
  static const String ready = 'ready';
  static const String weapon = 'weapon';
  static const String heal = 'heal';
  static const String ping = 'ping';
  static const String pong = 'pong';
  static const String bye = 'bye';
}

/// One JSON message on the wire: `{"t": "<type>", ...fields}`.
class GameMessage {
  final String type;
  final Map<String, dynamic> data;

  const GameMessage(this.type, [this.data = const <String, dynamic>{}]);

  String encode() => jsonEncode(<String, dynamic>{'t': type, ...data});

  static GameMessage? tryDecode(String raw) {
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final Object? type = decoded['t'];
      if (type is! String || type.isEmpty) return null;
      final Map<String, dynamic> data = Map<String, dynamic>.from(decoded);
      data.remove('t');
      return GameMessage(type, data);
    } catch (_) {
      return null;
    }
  }

  factory GameMessage.hello({
    required int version,
    required String code,
    required String name,
  }) {
    return GameMessage(MessageType.hello, <String, dynamic>{
      'v': version,
      'code': code,
      'name': name,
    });
  }

  factory GameMessage.welcome({
    required String youId,
    required MatchState state,
  }) {
    return GameMessage(MessageType.welcome, <String, dynamic>{
      'you': youId,
      'state': state.toJson(),
    });
  }

  factory GameMessage.error(String code, String message) {
    return GameMessage(MessageType.error, <String, dynamic>{
      'code': code,
      'message': message,
    });
  }

  factory GameMessage.state(MatchState state) {
    return GameMessage(MessageType.state, <String, dynamic>{
      'state': state.toJson(),
    });
  }

  factory GameMessage.fire({
    required int seq,
    required String target,
    required bool hit,
    required double confidence,
    required String matched,
    required String weaponId,
  }) {
    return GameMessage(MessageType.fire, <String, dynamic>{
      'seq': seq,
      'target': target,
      'hit': hit,
      'conf': double.parse(confidence.toStringAsFixed(3)),
      'matched': matched,
      'weapon': weaponId,
    });
  }

  factory GameMessage.shot({
    required String shooter,
    required String target,
    required bool hit,
    required int damage,
    required double confidence,
    required String matched,
    required String weaponId,
  }) {
    return GameMessage(MessageType.shot, <String, dynamic>{
      'by': shooter,
      'on': target,
      'hit': hit,
      'dmg': damage,
      'conf': double.parse(confidence.toStringAsFixed(3)),
      'matched': matched,
      'weapon': weaponId,
    });
  }

  factory GameMessage.blast({
    required int seq,
    required List<String> victims,
    required String weaponId,
  }) {
    return GameMessage(MessageType.blast, <String, dynamic>{
      'seq': seq,
      'victims': victims,
      'weapon': weaponId,
    });
  }

  factory GameMessage.ready(bool ready) =>
      GameMessage(MessageType.ready, <String, dynamic>{'ready': ready});

  factory GameMessage.heal(int amount) =>
      GameMessage(MessageType.heal, <String, dynamic>{'amount': amount});

  factory GameMessage.weapon(String weaponId) =>
      GameMessage(MessageType.weapon, <String, dynamic>{'id': weaponId});

  factory GameMessage.ping(int sentAtMs) =>
      GameMessage(MessageType.ping, <String, dynamic>{'ts': sentAtMs});

  factory GameMessage.pong(int sentAtMs) =>
      GameMessage(MessageType.pong, <String, dynamic>{'ts': sentAtMs});

  String? str(String key) {
    final Object? value = data[key];
    return value is String ? value : null;
  }

  int? integer(String key) {
    final Object? value = data[key];
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  double? number(String key) {
    final Object? value = data[key];
    if (value is num) return value.toDouble();
    return null;
  }

  bool? boolean(String key) {
    final Object? value = data[key];
    return value is bool ? value : null;
  }

  List<String> stringList(String key) {
    final Object? value = data[key];
    if (value is List<dynamic>) {
      return value.whereType<String>().toList();
    }
    return const <String>[];
  }

  MatchState? matchState() {
    final Object? raw = data['state'];
    if (raw is Map<String, dynamic>) return MatchState.fromJson(raw);
    return null;
  }

  @override
  String toString() => 'GameMessage($type, $data)';
}
