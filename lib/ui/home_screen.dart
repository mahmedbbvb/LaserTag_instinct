import 'dart:math';

import 'package:flutter/material.dart';

import 'help_screen.dart';
import 'host_screen.dart';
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
  String _newRoomCode() {
    final Random random = Random.secure();
    return '${1000 + random.nextInt(9000)}';
  }

  void _host() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => HostScreen(roomCode: _newRoomCode()),
      ),
    );
  }

  void _join() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => const JoinScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const SizedBox(height: 18),
              const Align(alignment: Alignment.centerLeft, child: _Mark()),
              const SizedBox(height: 22),
              Row(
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
              const SizedBox(height: 8),
              const Text(
                Ar.tagline,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontSize: 13, color: AppColors.textDim),
              ),
              const SizedBox(height: 26),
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
              const Spacer(),
              FilledButton(
                onPressed: _host,
                child: const Text(Ar.host),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _join,
                child: const Text(Ar.join),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) => const HelpScreen(),
                  ),
                ),
                child: Text(
                  Ar.help,
                  style: const TextStyle(fontSize: 12, color: AppColors.textDim),
                ),
              ),
              const Center(
                child: Text(
                  'v1.0 · شبكة محلية فقط',
                  style: TextStyle(fontSize: 11, color: AppColors.textDim),
                ),
              ),
            ],
          ),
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
