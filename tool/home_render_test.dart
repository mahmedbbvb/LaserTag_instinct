import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laser_tag/ui/home_screen.dart';
import 'package:laser_tag/ui/theme.dart';

/// Not part of the normal test run: renders the home screen at two phone sizes
/// so a person can look at it.
///   flutter test --update-goldens tool/home_render_test.dart
Future<void> loadFont(String family, String path) async {
  final Uint8List bytes = await File(path).readAsBytes();
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  testWidgets('home screen on a short phone', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await loadFont('Roboto', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
      await loadFont(
          'monospace', '/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf');
    });
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: buildTheme(), home: const HomeScreen()),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('home_short.png'),
    );
  });
}
