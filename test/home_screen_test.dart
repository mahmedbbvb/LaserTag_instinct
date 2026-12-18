import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laser_tag/ui/home_screen.dart';
import 'package:laser_tag/ui/theme.dart';

/// The home screen is the first thing anybody sees, on whatever phone they
/// have, so it has to fit a small one without overflowing and it has to offer
/// a name to play under.
void main() {
  Future<void> pumpHome(WidgetTester tester, Size logical) async {
    tester.view.physicalSize = logical * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: buildTheme(), home: const HomeScreen()),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('fits a small phone with the name field', (WidgetTester tester) async {
    await pumpHome(tester, const Size(360, 640));
    expect(tester.takeException(), isNull);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('اعمل غرفة'), findsOneWidget);
    expect(find.text('ادخل غرفة'), findsOneWidget);
  });

  testWidgets('fits a tall phone', (WidgetTester tester) async {
    await pumpHome(tester, const Size(390, 844));
    expect(tester.takeException(), isNull);
  });
}
