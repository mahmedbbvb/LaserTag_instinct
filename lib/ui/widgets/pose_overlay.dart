import 'package:flutter/material.dart';

import '../../detect/marker_detector.dart';
import '../../detect/pose_frame.dart';
import '../theme.dart';

/// Draws the crosshair and the boxes the detector found, in the same
/// normalised space the hit test uses, so what you see is what was judged.
class PoseOverlay extends StatelessWidget {
  const PoseOverlay({
    super.key,
    required this.pose,
    required this.marker,
    required this.markerFallback,
    required this.aimInside,
  });

  final PoseFrame? pose;
  final DetectionResult marker;
  final bool markerFallback;
  final bool aimInside;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _PosePainter(
        pose: pose,
        marker: marker,
        markerFallback: markerFallback,
        aimInside: aimInside,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _PosePainter extends CustomPainter {
  _PosePainter({
    required this.pose,
    required this.marker,
    required this.markerFallback,
    required this.aimInside,
  });

  final PoseFrame? pose;
  final DetectionResult marker;
  final bool markerFallback;
  final bool aimInside;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset aim = Offset(size.width / 2, size.height / 2);

    if (markerFallback) {
      if (marker.found) {
        final Rect rect = Rect.fromLTWH(
          (marker.centerX - marker.boxWidth / 2) * size.width,
          (marker.centerY - marker.boxHeight / 2) * size.height,
          marker.boxWidth * size.width,
          marker.boxHeight * size.height,
        );
        _stroke(canvas, rect, AppColors.accentAlt, 2);
      }
    } else {
      final PoseFrame? frame = pose;
      if (frame != null) {
        final TargetBox? head = frame.head;
        if (head != null) {
          _stroke(canvas, _toRect(head, size), AppColors.accentAlt, 2);
        }
        final TargetBox? torso = frame.torso;
        if (torso != null) {
          _stroke(
            canvas,
            _toRect(torso, size),
            frame.usedFallbackTorso ? AppColors.warn : AppColors.accent,
            frame.usedFallbackTorso ? 2 : 2.5,
          );
        }
      }
    }

    _drawCrosshair(canvas, aim, aimInside);
  }

  Rect _toRect(TargetBox box, Size size) => Rect.fromLTRB(
        box.left * size.width,
        box.top * size.height,
        box.right * size.width,
        box.bottom * size.height,
      );

  void _stroke(Canvas canvas, Rect rect, Color color, double width) {
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(6)),
      paint,
    );
  }

  void _drawCrosshair(Canvas canvas, Offset aim, bool inside) {
    final Color color = inside ? AppColors.good : Colors.white;
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    canvas.drawCircle(aim, 16, paint);
    canvas.drawLine(aim.translate(-30, 0), aim.translate(-8, 0), paint);
    canvas.drawLine(aim.translate(8, 0), aim.translate(30, 0), paint);
    canvas.drawLine(aim.translate(0, -30), aim.translate(0, -8), paint);
    canvas.drawLine(aim.translate(0, 8), aim.translate(0, 30), paint);
    canvas.drawCircle(aim, 2.4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PosePainter oldDelegate) => true;
}
