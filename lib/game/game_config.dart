/// Fixed numbers for one v1 game. Change them here, nothing else.
class GameConfig {
  /// TCP port the host listens on for the game socket.
  static const int defaultPort = 47800;

  /// UDP port the host broadcasts its room on so the second phone finds it.
  static const int discoveryPort = 47801;

  /// Bumped whenever the message format changes, so two different builds
  /// refuse to talk instead of behaving strangely.
  static const int protocolVersion = 1;

  static const int maxHealth = 100;

  /// Free for all, up to four players in one room.
  static const int maxPlayers = 4;

  /// First to two round wins takes the match (best of three).
  static const int roundsToWin = 2;

  /// A round that runs this long ends on health.
  static const int roundSeconds = 180;
  static const int damagePerHit = 20;

  /// How long a round should take to end by damage alone.
  static int get hitsToKill => (maxHealth / damagePerHit).ceil();

  /// Broadcast interval for the room beacon.
  static const Duration beaconInterval = Duration(seconds: 1);

  /// A room that has not been heard from for this long is treated as gone.
  static const Duration roomTimeout = Duration(seconds: 4);

  /// Ping interval used for the latency readout.
  static const Duration pingInterval = Duration(seconds: 2);
}
