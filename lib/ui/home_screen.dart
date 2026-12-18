import 'dart:math';

import 'package:flutter/material.dart';

import 'help_screen.dart';
import 'host_screen.dart';
import 'player_name.dart';
import 'strings.dart';
import 'join_screen.dart';
import 'theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// A fresh four-digit code per hosted room, so the second phone cannot join
  /// the wrong room by accident.
  final TextEditingController _nameField = TextEditingController();

  @override
  void initState() {
    super.initState();
    PlayerName.load().then((String saved) {
      if (!mounted || saved.isEmpty) return;
      setState(() => _nameField.text = saved);
    });
  }

  @override
  void dispose() {
    _nameField.dispose();
    super.dispose();
  }

  /// The name the phones play under. Empty is allowed: a player who does not
  /// want to type anything still gets a name, and the host adds a number when
  /// two phones end up with the same one.
  String get _playerName {
    final String typed = _nameField.text.trim();
    return typed.isEmpty ? Ar.defaultPlayer : typed;
  }

  void _rememberName() {
    PlayerName.save(_nameField.text);
  }

  String _newRoomCode() {
    final Random random = Random.secure();
    return '${1000 + random.nextInt(9000)}';
  }

  void _host() {
    _rememberName();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            HostScreen(roomCode: _newRoomCode(), roomName: _playerName),
      ),
    );
  }

  void _join() {
    _rememberName();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => JoinScreen(playerName: _playerName),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            // A short phone cannot fit all of this, and a tall one should still
            // put the buttons within reach of a thumb: scroll when it has to,
            // spread out when it does not.
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 40,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const SizedBox(height: 18),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: _Mark(),
                        ),
                        const SizedBox(height: 22),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: <Widget>[
                              const Text(
                                'LASER',
                                style: TextStyle(
                                  fontSize: 40,
                                  height: 1,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 4,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'TAG',
                                style: TextStyle(
                                  fontSize: 40,
                                  height: 1,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 4,
                                  color: AppColors.accent.withValues(alpha: 0.95),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          Ar.tagline,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textDim,
                          ),
                        ),
                        const SizedBox(height: 18),
                        TextField(
                          controller: _nameField,
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          maxLength: 16,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: const InputDecoration(
                            counterText: '',
                            hintText: Ar.yourNameHint,
                            prefixIcon: Icon(Icons.person_outline, size: 18),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.line),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text(
                                Ar.howItWorks,
                                textDirection: TextDirection.rtl,
                                style: TextStyle(
                                  fontSize: 10,
                                  letterSpacing: 1.4,
                                  color: AppColors.textDim,
                                ),
                              ),
                              const SizedBox(height: 10),
                              _rule('1', Ar.rule1),
                              _rule('2', Ar.rule2),
                              _rule('3', Ar.rule3),
                              _rule('4', Ar.rule4),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const SizedBox(height: 24),
                        FilledButton(onPressed: _host, child: const Text(Ar.host)),
                        const SizedBox(height: 12),
                        OutlinedButton(onPressed: _join, child: const Text(Ar.join)),
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (BuildContext context) =>
                                  const HelpScreen(),
                            ),
                          ),
                          child: Text(
                            Ar.help,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textDim,
                            ),
                          ),
                        ),
                        const Center(
                          child: Text(
                            'v1.0 · شبكة محلية فقط',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textDim,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _rule(String number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 18,
            child: Text(
              number,
              style: kMono.copyWith(color: AppColors.accent, fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              text,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 12.5, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// A small drawn target mark. No emoji, no image asset.
class _Mark extends StatelessWidget {
  const _Mark();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 46,
      height: 46,
      child: CustomPaint(painter: _MarkPainter()),
    );
  }
}

class _MarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final Paint ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = AppColors.accent;
    final Paint thin = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = AppColors.accentAlt;

    canvas.drawCircle(center, size.width * 0.46, ring);
    canvas.drawCircle(center, size.width * 0.26, thin);
    canvas.drawCircle(center, 3.2, Paint()..color = AppColors.accent);
    final Paint cross = Paint()
      ..strokeWidth = 2
      ..color = AppColors.accent;
    canvas.drawLine(
      Offset(center.dx - size.width * 0.46, center.dy),
      Offset(center.dx - size.width * 0.3, center.dy),
      cross,
    );
    canvas.drawLine(
      Offset(center.dx + size.width * 0.3, center.dy),
      Offset(center.dx + size.width * 0.46, center.dy),
      cross,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - size.height * 0.46),
      Offset(center.dx, center.dy - size.height * 0.3),
      cross,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy + size.height * 0.3),
      Offset(center.dx, center.dy + size.height * 0.46),
      cross,
    );
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
}
