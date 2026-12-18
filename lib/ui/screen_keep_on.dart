import 'package:flutter/services.dart';

/// Keeps the display awake while a match is on screen.
///
/// A phone that locks itself mid-round takes the camera and the wifi link with
/// it, so the playing screen holds the screen on and lets go when it closes.
/// If the channel is not there (tests, a platform without the native side) the
/// call fails quietly and the phone keeps its own timeout.
class ScreenKeepOn {
  static const MethodChannel _channel = MethodChannel('laser_tag/screen');
  static bool _on = false;

  static Future<void> set(bool on) async {
    if (on == _on) return;
    _on = on;
    try {
      await _channel.invokeMethod<void>('keepOn', <String, dynamic>{'on': on});
    } on MissingPluginException {
      // Nothing to hold the screen with here; the timeout stays as it was.
    } on PlatformException {
      // Same: a phone that refuses the flag keeps its own screen timeout.
    }
  }
}
