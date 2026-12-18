import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laser_tag/game/client_controller.dart';
import 'package:laser_tag/game/match_state.dart';
import 'package:laser_tag/ui/theme.dart';
import 'package:laser_tag/ui/widgets/hud_overlays.dart';

/// The two pieces of the game screen that say what the phone is judging: the
/// readout of the detection numbers, and the chips that pick who a shot lands
/// on. These tests check they show up, that a tap really changes the target,
/// and that they stay clear of the fire button and the health bar.
void main() {
  MatchState fourPlayerMatch() {
    final MatchState match = MatchState.lobby(hostId: 'p1', hostName: 'Mohamed');
    match.addPlayer('p2', 'Ali');
    match.addPlayer('p3', 'Omar');
    match.addPlayer('p4', 'Youssef');
    return match;
  }

  Future<ClientController> pumpOverlays(WidgetTester tester, {int players = 4}) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final MatchState match =
        players == 4 ? fourPlayerMatch() : MatchState.lobby(hostId: 'p1', hostName: 'Mohamed');
    if (players == 2) match.addPlayer('p2', 'Ali');
    final ClientController controller = ClientController()..state = match;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          backgroundColor: Colors.black,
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
    return controller;
  }

  testWidgets('four players get one chip each and a readout of the numbers',
      (WidgetTester tester) async {
    final ClientController controller = await pumpOverlays(tester);
    expect(tester.takeException(), isNull);

    expect(find.text('Ali'), findsOneWidget);
    expect(find.text('Omar'), findsOneWidget);
    expect(find.text('Youssef'), findsOneWidget);

    expect(find.textContaining('POSE'), findsOneWidget);
    expect(find.textContaining('AIM'), findsOneWidget);
    expect(find.textContaining('MARK'), findsOneWidget);
    expect(find.textContaining('TGT'), findsOneWidget);
    expect(find.textContaining('auto'), findsOneWidget,
        reason: 'nothing picked yet, and the readout has to say so');

    controller.dispose();
  });

  testWidgets('tapping a chip changes who the shots land on',
      (WidgetTester tester) async {
    final ClientController controller = await pumpOverlays(tester);
    expect(controller.resolveTargetId(), 'p2');

    await tester.tap(find.text('Youssef'));
    await tester.pump();

    expect(controller.selectedTargetId, 'p4');
    expect(controller.resolveTargetId(), 'p4');
    expect(find.textContaining('picked'), findsOneWidget);
    controller.dispose();
  });

  testWidgets('two players need no chips at all', (WidgetTester tester) async {
    final ClientController controller = await pumpOverlays(tester, players: 2);
    expect(find.text('Ali'), findsNothing);
    expect(controller.resolveTargetId(), 'p2');
    controller.dispose();
  });

  testWidgets('the chips and the readout stay clear of the buttons',
      (WidgetTester tester) async {
    final ClientController controller = await pumpOverlays(tester);
    final Size screen = tester.view.physicalSize / tester.view.devicePixelRatio;

    final Rect readout = tester.getRect(find.textContaining('POSE'));
    final Rect firstChip = tester.getRect(find.text('Ali'));
    final Rect lastChip = tester.getRect(find.text('Youssef'));

    // Everything on the screen, not hanging off an edge.
    expect(readout.left, greaterThanOrEqualTo(0));
    expect(lastChip.right, lessThanOrEqualTo(screen.width));
    // The fire and grenade buttons live in the bottom band of the screen.
    expect(lastChip.bottom, lessThan(screen.height - 260));
    // The health bar owns the left edge, the chips the right one.
    expect(firstChip.left, greaterThan(readout.right));
    controller.dispose();
  });
}
