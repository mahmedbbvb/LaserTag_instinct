import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laser_tag/game/host_controller.dart';
import 'package:laser_tag/game/match_state.dart';
import 'package:laser_tag/ui/help_screen.dart';
import 'package:laser_tag/ui/join_screen.dart';
import 'package:laser_tag/ui/lobby_view.dart';
import 'package:laser_tag/ui/theme.dart';

/// A host controller with a match already set up, without opening any socket.
HostController fakeHost({int players = 2}) {
  final HostController controller =
      HostController(roomName: 'Player 1', roomCode: '4821');
  final MatchState state =
      MatchState.lobby(hostId: 'p1', hostName: 'Player 1');
  for (int i = 2; i <= players; i++) {
    state.addPlayer('p$i', 'Player $i');
    state.setReady('p$i', true);
  }
  controller.state = state;
  controller.myId = 'p1';
  return controller;
}

Future<void> pumpPhone(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1170, 2532); // iPhone-ish portrait
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(theme: buildTheme(), home: child),
  );
  await tester.pump(const Duration(milliseconds: 50));
}


/// A short, narrow phone: 360x640 is still common and is the size the home
/// screen already overflowed on.
Future<void> pumpSmallPhone(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1080, 1920);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(theme: buildTheme(), home: child),
  );
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('the lobby fits a phone with two players', (WidgetTester tester) async {
    final HostController controller = fakeHost();
    await pumpPhone(
      tester,
      LobbyView(
        controller: controller,
        isHost: true,
        roomCode: '4821',
        port: 47800,
        addresses: const <String>['192.168.1.5'],
        onLeave: () {},
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('4821'), findsOneWidget);
    expect(find.textContaining('2/4'), findsOneWidget);
    expect(find.text('ابدأ الماتش'), findsOneWidget);
    controller.dispose();
  });

  testWidgets('the lobby fits a full room of four', (WidgetTester tester) async {
    final HostController controller = fakeHost(players: 4);
    await pumpPhone(
      tester,
      LobbyView(
        controller: controller,
        isHost: true,
        roomCode: '4821',
        onLeave: () {},
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.textContaining('4/4'), findsOneWidget);
    expect(find.textContaining('Player 4'), findsOneWidget);
    controller.dispose();
  });

  testWidgets('a guest sees the ready button, not the start button',
      (WidgetTester tester) async {
    final HostController controller = fakeHost();
    controller.myId = 'p2';
    controller.state!.setReady('p2', false);
    await pumpPhone(
      tester,
      LobbyView(
        controller: controller,
        isHost: false,
        roomCode: '4821',
        onLeave: () {},
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('مستعد؟'), findsOneWidget);
    expect(find.text('ابدأ الماتش'), findsNothing);
    controller.dispose();
  });

  testWidgets('the help screen scrolls without overflowing',
      (WidgetTester tester) async {
    await pumpPhone(tester, const HelpScreen());
    expect(tester.takeException(), isNull);
    expect(find.text('مساعدة'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a full room of four fits a short phone', (WidgetTester tester) async {
    final HostController controller = fakeHost(players: 4);
    await pumpSmallPhone(
      tester,
      LobbyView(
        controller: controller,
        isHost: true,
        roomCode: '4821',
        port: 47800,
        addresses: const <String>['192.168.1.5'],
        onLeave: () {},
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.textContaining('4/4'), findsOneWidget);
    controller.dispose();
  });

  testWidgets('the help screen fits a short phone', (WidgetTester tester) async {
    await pumpSmallPhone(tester, const HelpScreen());
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the join screen fits a short phone', (WidgetTester tester) async {
    await pumpSmallPhone(tester, const JoinScreen(playerName: 'Ali'));
    expect(tester.takeException(), isNull);
    expect(find.text('ادخل غرفة'), findsWidgets);
  });
}
