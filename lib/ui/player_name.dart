import 'package:shared_preferences/shared_preferences.dart';

/// The name this phone plays under, kept on the phone so it is typed once.
///
/// Names matter once there are three or four players: the target chips and the
/// kill feed show names, so two phones both called "Player 2" make the game
/// unplayable.
class PlayerName {
  static const String _key = 'player_name';

  static Future<String> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      return (prefs.getString(_key) ?? '').trim();
    } catch (_) {
      // No storage on this platform (tests, a phone that refused): the name is
      // simply not remembered, which costs one typing, not a broken screen.
      return '';
    }
  }

  static Future<void> save(String name) async {
    final String clean = name.trim();
    if (clean.isEmpty) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, clean);
    } catch (_) {
      // Same: remembering the name is a convenience, never a requirement.
    }
  }
}
