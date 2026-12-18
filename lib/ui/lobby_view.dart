import 'package:flutter/material.dart';

import '../game/game_config.dart';
import '../game/game_controller.dart';
import '../game/match_state.dart';
import '../game/weapons.dart';
import 'help_screen.dart';
import 'strings.dart';
import 'widgets/weapon_view.dart';
import 'theme.dart';

/// Player colours, in the same order the host assigns them. The band on each
/// phone's screen uses the same colour.
const List<Color> kPlayerColors = <Color>[
  Color(0xFF3DDC84),
  Color(0xFFFFB020),
  Color(0xFF29E0FF),
  Color(0xFFE6EAF2),
];

/// The room before the match: code, who is in, what each of them carries.
class LobbyView extends StatelessWidget {
  const LobbyView({
    super.key,
    required this.controller,
    required this.isHost,
    required this.roomCode,
    required this.onLeave,
    this.addresses = const <String>[],
    this.port = 0,
    this.scanNote,
    this.children = const <Widget>[],
  });

  final GameController controller;
  final bool isHost;
  final String roomCode;
  final VoidCallback onLeave;
  final List<String> addresses;
  final int port;
  final String? scanNote;

  /// Extra widgets under the room code, used by the join screen for its room
  /// list and manual address field.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final MatchState? state = controller.state;
    final int playerCount = state?.players.length ?? 1;
    final PlayerScore? me = state?.players[controller.myId];

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
          children: <Widget>[
            Row(
              children: <Widget>[
                _CodeChip(code: roomCode),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${Ar.freeForAll} · $playerCount/${GameConfig.maxPlayers}',
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: AppColors.textDim),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) => const HelpScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.help_outline, size: 20),
                  color: AppColors.textDim,
                  tooltip: Ar.help,
                ),
              ],
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.45,
              children: List<Widget>.generate(GameConfig.maxPlayers, (int index) {
                final List<String> ids = state?.playerIds ?? <String>[];
                if (index < ids.length) {
                  final String id = ids[index];
                  return _PlayerCard(
                    player: state!.players[id]!,
                    isHostPlayer: id == state.hostId,
                    isMe: id == controller.myId,
                  );
                }
                return const _EmptySlot();
              }),
            ),
            const SizedBox(height: 16),
            if (state != null && me != null) ...<Widget>[
              Text(
                Ar.chooseWeapon,
                style: const TextStyle(fontSize: 11, letterSpacing: 1.4, color: AppColors.textDim),
              ),
              const SizedBox(height: 8),
              Row(
                children: WeaponSpec.all.map((WeaponSpec weapon) {
                  final bool selected = me.weaponId == weapon.id;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: InkWell(
                        onTap: () => controller.chooseWeapon(weapon.id),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.accent.withValues(alpha: 0.18)
                                : AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected ? AppColors.accent : AppColors.line,
                            ),
                          ),
                          child: Column(
                            children: <Widget>[
                              SizedBox(
                                height: 46,
                                child: RotatingWeapon(weaponId: weapon.id),
                              ),
                              Text(
                                weapon.arabicName,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: selected ? Colors.white : AppColors.textDim,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${weapon.damage} · ${weapon.magazine}',
                                style: kMono.copyWith(fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
            if (addresses.isNotEmpty) ...<Widget>[
              const SizedBox(height: 14),
              Text(
                isHost ? 'العنوان بتاع الغرفة' : 'متصل',
                style: const TextStyle(fontSize: 11, letterSpacing: 1.4, color: AppColors.textDim),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 12,
                children: addresses
                    .map((String address) => Text(
                          '$address:$port',
                          style: kMono.copyWith(color: Colors.white),
                        ))
                    .toList(),
              ),
            ],
            if (scanNote != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                scanNote!,
                style: const TextStyle(fontSize: 12, color: AppColors.warn),
              ),
            ],
            ...children,
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.line),
              ),
              child: const Row(
                children: <Widget>[
                  Icon(Icons.directions_walk, size: 16, color: AppColors.warn),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      Ar.safety,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(fontSize: 12, color: AppColors.textDim, height: 1.6),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (isHost)
              FilledButton(
                onPressed: (state?.canStart ?? false) ? controller.requestStart : null,
                child: Text((state?.canStart ?? false) ? Ar.startMatch : Ar.waitingForPlayers),
              )
            else
              FilledButton(
                onPressed: () => controller.setReady(!(me?.ready ?? false)),
                child: Text((me?.ready ?? false) ? Ar.ready : Ar.notReady),
              ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: onLeave,
              child: Text(
                Ar.leave,
                style: const TextStyle(color: AppColors.textDim, fontSize: 12),
              ),
            ),
            if (controller.errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  controller.errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: AppColors.danger),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CodeChip extends StatelessWidget {
  const _CodeChip({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.key, size: 14, color: AppColors.textDim),
          const SizedBox(width: 8),
          Text(
            code,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: 3,
              color: AppColors.accent,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({
    required this.player,
    required this.isHostPlayer,
    required this.isMe,
  });

  final PlayerScore player;
  final bool isHostPlayer;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final Color color =
        kPlayerColors[player.colorIndex % kPlayerColors.length];
    final WeaponSpec weapon = WeaponSpec.byId(player.weaponId);
    final String state = isHostPlayer
        ? Ar.hostLabel
        : player.ready
            ? Ar.ready
            : Ar.standby;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isMe ? '${player.name} (${Ar.you})' : player.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            weapon.arabicName,
            style: const TextStyle(fontSize: 12, color: AppColors.textDim),
          ),
          const SizedBox(height: 6),
          Text(
            state,
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
              color: isHostPlayer || player.ready ? color : AppColors.textDim,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line, style: BorderStyle.solid),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.add, size: 18, color: AppColors.textDim),
            const SizedBox(height: 6),
            Text(
              Ar.inviteSlot,
              style: const TextStyle(fontSize: 11, color: AppColors.textDim),
            ),
          ],
        ),
      ),
    );
  }
}
