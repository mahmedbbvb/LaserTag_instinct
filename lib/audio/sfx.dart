import 'package:audioplayers/audioplayers.dart';

/// The four game sounds. Each one owns its own player so they can overlap
/// (fire while the previous hit is still ringing).
class Sfx {
  final AudioPlayer _fire = AudioPlayer(playerId: 'sfx-fire');
  final AudioPlayer _hit = AudioPlayer(playerId: 'sfx-hit');
  final AudioPlayer _miss = AudioPlayer(playerId: 'sfx-miss');
  final AudioPlayer _roundEnd = AudioPlayer(playerId: 'sfx-round');

  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    for (final AudioPlayer player in <AudioPlayer>[_fire, _hit, _miss, _roundEnd]) {
      await player.setPlayerMode(PlayerMode.lowLatency);
      await player.setReleaseMode(ReleaseMode.stop);
    }
    _ready = true;
  }

  Future<void> playFire() => _play(_fire, 'sounds/fire.wav');
  Future<void> playHit() => _play(_hit, 'sounds/hit.wav');
  Future<void> playMiss() => _play(_miss, 'sounds/miss.wav');
  Future<void> playRoundEnd() => _play(_roundEnd, 'sounds/round_end.wav');

  Future<void> _play(AudioPlayer player, String asset) async {
    try {
      await player.stop();
      await player.play(AssetSource(asset));
    } catch (_) {
      // A missing or busy audio device must never break the game.
    }
  }

  Future<void> dispose() async {
    await _fire.dispose();
    await _hit.dispose();
    await _miss.dispose();
    await _roundEnd.dispose();
  }
}
