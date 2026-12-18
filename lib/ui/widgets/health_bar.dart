import 'package:flutter/material.dart';

import '../../game/game_config.dart';
import '../theme.dart';

class HealthBar extends StatelessWidget {
  const HealthBar({
    super.key,
    required this.name,
    required this.health,
    this.isMe = false,
    this.alignEnd = false,
  });

  final String name;
  final int health;
  final bool isMe;
  final bool alignEnd;

  Color get _color {
    final double ratio = health / GameConfig.maxHealth;
    if (ratio > 0.5) return AppColors.good;
    if (ratio > 0.25) return AppColors.warn;
    return AppColors.danger;
  }

  @override
  Widget build(BuildContext context) {
    final double ratio =
        (health / GameConfig.maxHealth).clamp(0.0, 1.0).toDouble();
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              isMe ? '$name (you)' : name,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$health',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: _color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: 118,
          height: 8,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: AppColors.surfaceHigh,
              valueColor: AlwaysStoppedAnimation<Color>(_color),
            ),
          ),
        ),
      ],
    );
  }
}
