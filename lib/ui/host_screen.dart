import 'package:flutter/material.dart';

import '../game/game_config.dart';
import '../game/host_controller.dart';
import '../game/match_state.dart';
import 'game_view.dart';
import 'theme.dart';

/// The host's screen: shows the room code and waits for phone 2, then turns
/// into the game.
class HostScreen extends StatefulWidget {
  const HostScreen({super.key, required this.roomCode});

  final String roomCode;

  @override
  State<HostScreen> createState() => _HostScreenState();
}

class _HostScreenState extends State<HostScreen> {
  late final HostController _controller;

  @override
  void initState() {
    super.initState();
    _controller = HostController(roomName: 'Player 1', roomCode: widget.roomCode);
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
        return _lobby(context, state);
      },
    );
  }

  Widget _lobby(BuildContext context, MatchState? state) {
    final bool guestHere = state != null && state.players.length > 1;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'HOSTING',
          style: TextStyle(fontSize: 13, letterSpacing: 3, color: AppColors.textDim),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Text(
                'ROOM CODE',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 2.4,
                  color: AppColors.textDim,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 22),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.line),
                ),
                child: Center(
                  child: Text(
                    widget.roomCode,
                    style: const TextStyle(
                      fontSize: 52,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 12,
                      color: AppColors.accent,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Phone 2 opens JOIN, picks this room and types this code.',
                style: TextStyle(fontSize: 12, color: AppColors.textDim),
              ),
              const SizedBox(height: 24),
              _statusRow(guestHere),
              const SizedBox(height: 18),
              const Text(
                'THIS PHONE',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 2.4,
                  color: AppColors.textDim,
                ),
              ),
              const SizedBox(height: 6),
              if (_controller.addresses.isEmpty)
                const Text(
                  'No wifi address found. Check that wifi is on and both phones are on the same network.',
                  style: TextStyle(fontSize: 12, color: AppColors.warn),
                )
              else
                ..._controller.addresses.map(
                  (String address) => Text(
                    '$address:${_controller.port}',
                    style: kMono.copyWith(color: Colors.white, fontSize: 13),
                  ),
                ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.line),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.info_outline, size: 18, color: AppColors.accentAlt),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Stand in one place and turn to aim. Do not walk around while playing, and keep both phones on the same wifi.',
                        style: TextStyle(fontSize: 12, color: AppColors.textDim),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: guestHere ? _controller.requestStart : null,
                child: Text(guestHere ? 'START ROUND' : 'WAITING FOR PHONE 2'),
              ),
              const SizedBox(height: 8),
              Text(
                _controller.errorMessage ?? _controller.statusLine ?? '',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: _controller.errorMessage != null
                      ? AppColors.danger
                      : AppColors.textDim,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  int get _playerCount => _controller.state?.players.length ?? 1;

  Widget _statusRow(bool guestHere) {
    final Color color = guestHere ? AppColors.good : AppColors.warn;
    return Row(
      children: <Widget>[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          guestHere
              ? '$_playerCount players in the room'
              : 'Waiting for players',
          style: TextStyle(fontSize: 13, color: color),
        ),
        const Spacer(),
        if (guestHere)
          Text(
            '${GameConfig.hitsToKill} hits to win',
            style: kMono,
          ),
      ],
    );
  }
}
