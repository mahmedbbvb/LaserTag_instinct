import 'package:flutter/material.dart';

/// The magenta band shown when the colour-marker fallback is on.
///
/// The colour is deliberately a pure, saturated magenta: in YUV it is the one
/// common colour with both Cr and Cb far above neutral, so the detector can
/// find it in a dark room where pose landmarks disappear.
class TargetBand extends StatefulWidget {
  const TargetBand({super.key, this.height = 116});

  final double height;

  @override
  State<TargetBand> createState() => _TargetBandState();
}

class _TargetBandState extends State<TargetBand>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (BuildContext context, Widget? child) {
          final double t = _pulse.value;
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              const ColoredBox(color: Color(0xFFFF00FF)),
              Center(
                child: Container(
                  width: 64 + 26 * t,
                  height: 64 + 26 * t,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.35 + 0.55 * t),
                      width: 4,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
