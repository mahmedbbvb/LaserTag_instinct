import 'package:flutter/material.dart';

import '../game/host_controller.dart';
import '../game/match_state.dart';
import 'game_view.dart';
import 'lobby_view.dart';

/// The host's screen: the room, then the game.
class HostScreen extends StatefulWidget {
  const HostScreen({super.key, required this.roomCode, this.roomName = 'Player 1'});

  final String roomCode;

  /// The host's own name, typed on the home screen and remembered there.
  final String roomName;

  @override
  State<HostScreen> createState() => _HostScreenState();
}

class _HostScreenState extends State<HostScreen> {
  late final HostController _controller;

  @override
  void initState() {
    super.initState();
    _controller = HostController(roomName: widget.roomName, roomCode: widget.roomCode);
    _controller.start();
  }

  @override
  void dispose() {
    _controller.shutdown();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (BuildContext context, Widget? _) {
        final MatchState? state = _controller.state;
        if (state != null && state.phase != GamePhase.lobby) {
          return GameView(
            controller: _controller,
            onExit: () => Navigator.of(context).pop(),
          );
        }
        return LobbyView(
          controller: _controller,
          isHost: true,
          roomCode: widget.roomCode,
          addresses: _controller.addresses,
          port: _controller.port,
          onLeave: () => Navigator.of(context).pop(),
        );
      },
    );
  }
}
