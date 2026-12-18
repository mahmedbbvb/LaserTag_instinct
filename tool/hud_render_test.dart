import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laser_tag/game/client_controller.dart';
import 'package:laser_tag/game/match_state.dart';
import 'package:laser_tag/ui/theme.dart';
import 'package:laser_tag/ui/widgets/hud_overlays.dart';

Future<void> loadFont(String family, String path) async {
  final Uint8List bytes = await File(path).readAsBytes();
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

/// Not part of the normal test run: this renders the game-screen overlays to a
/// PNG so a person can look at them. Run it from the project root:
///
///   flutter test --update-goldens tool/hud_render_test.dart
///
/// and open tool/hud_overlays.png. It needs the DejaVu fonts that ship with
/// most Linux installs, which is why it stays out of `flutter test` in CI.
void main() {
  testWidgets('render the overlays for a look', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await loadFont('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
      await loadFont(
          'monospace', '/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf');
    });
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final MatchState match = MatchState.lobby(hostId: 'p1', hostName: 'Mohamed');
    match.addPlayer('p2', 'Ali');
    match.addPlayer('p3', 'Omar');
    match.addPlayer('p4', 'Youssef');
    final ClientController controller = ClientController()..state = match;
    controller.selectTarget('p4');

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          backgroundColor: const Color(0xFF20242E),
          body: Stack(
            children: <Widget>[
              TargetChips(controller: controller),
              DetectionReadout(controller: controller),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('hud_overlays.png'),
    );
  });
}
