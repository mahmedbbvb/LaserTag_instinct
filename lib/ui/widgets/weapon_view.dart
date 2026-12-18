import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A real little 3D renderer for the weapon in your hands.
///
/// Each gun is a handful of boxes in 3D space. The painter rotates them with
/// the phone's movement and the recoil, projects them with a simple
/// perspective camera, sorts the faces back to front and shades each one by how
/// it faces the light. That is enough to read as a 3D object while staying a
/// few hundred triangles of pure Dart, with no models to download and no GPU
/// shader to fight.
class Vec3 {
  final double x;
  final double y;
  final double z;
  const Vec3(this.x, this.y, this.z);

  Vec3 operator +(Vec3 other) => Vec3(x + other.x, y + other.y, z + other.z);
  Vec3 operator -(Vec3 other) => Vec3(x - other.x, y - other.y, z - other.z);
  Vec3 operator *(double k) => Vec3(x * k, y * k, z * k);

  double dot(Vec3 other) => x * other.x + y * other.y + z * other.z;

  Vec3 cross(Vec3 other) => Vec3(
        y * other.z - z * other.y,
        z * other.x - x * other.z,
        x * other.y - y * other.x,
      );

  double get length => math.sqrt(x * x + y * y + z * z);

  Vec3 get normalised {
    final double l = length;
    if (l == 0) return const Vec3(0, 0, 0);
    return Vec3(x / l, y / l, z / l);
  }

  Vec3 rotateX(double angle) {
    final double c = math.cos(angle);
    final double s = math.sin(angle);
    return Vec3(x, y * c - z * s, y * s + z * c);
  }

  Vec3 rotateY(double angle) {
    final double c = math.cos(angle);
    final double s = math.sin(angle);
    return Vec3(x * c + z * s, y, -x * s + z * c);
  }

  Vec3 rotateZ(double angle) {
    final double c = math.cos(angle);
    final double s = math.sin(angle);
    return Vec3(x * c - y * s, x * s + y * c, z);
  }
}

/// One box of a gun, in the gun's own space: x right, y up, z forward.
class GunBox {
  final Vec3 centre;
  final Vec3 size;
  final Color color;

  const GunBox(this.centre, this.size, this.color);
}

const Color _gunmetal = Color(0xFF474E5B);
const Color _gunmetalLight = Color(0xFF5D6676);
const Color _polymer = Color(0xFF2E333C);
const Color _accent = Color(0xFF77808F);

/// The boxes that make each weapon. Cheap, readable, and easy to change.
List<GunBox> gunMesh(String weaponId) {
  switch (weaponId) {
    case 'smg':
      return <GunBox>[
        const GunBox(Vec3(0, 0, 0.02), Vec3(0.15, 0.17, 0.40), _gunmetal),
        const GunBox(Vec3(0, 0.02, 0.30), Vec3(0.075, 0.075, 0.24), _gunmetalLight),
        const GunBox(Vec3(0, 0.02, 0.44), Vec3(0.055, 0.055, 0.06), _polymer),
        const GunBox(Vec3(0, 0.10, 0.06), Vec3(0.045, 0.035, 0.26), _accent),
        const GunBox(Vec3(0, 0.135, 0.30), Vec3(0.02, 0.03, 0.03), _polymer),
        const GunBox(Vec3(0, -0.14, 0.04), Vec3(0.09, 0.22, 0.12), _polymer),
        const GunBox(Vec3(0, -0.105, -0.16), Vec3(0.11, 0.19, 0.09), _polymer),
        const GunBox(Vec3(0, -0.055, 0.13), Vec3(0.03, 0.06, 0.10), _polymer),
        const GunBox(Vec3(0, 0.045, -0.25), Vec3(0.045, 0.045, 0.12), _gunmetalLight),
      ];
    case 'rifle':
      return <GunBox>[
        const GunBox(Vec3(0, 0, 0.06), Vec3(0.15, 0.17, 0.56), _gunmetal),
        const GunBox(Vec3(0, 0.02, 0.44), Vec3(0.07, 0.07, 0.34), _gunmetalLight),
        const GunBox(Vec3(0, 0.02, 0.64), Vec3(0.05, 0.05, 0.08), _polymer),
        const GunBox(Vec3(0, 0.115, 0.10), Vec3(0.05, 0.035, 0.38), _accent),
        const GunBox(Vec3(0, 0.15, 0.50), Vec3(0.022, 0.04, 0.03), _polymer),
        const GunBox(Vec3(0, -0.15, 0.10), Vec3(0.09, 0.24, 0.13), _polymer),
        const GunBox(Vec3(0, -0.12, -0.20), Vec3(0.11, 0.19, 0.10), _polymer),
        const GunBox(Vec3(0, -0.06, 0.15), Vec3(0.03, 0.07, 0.11), _polymer),
        const GunBox(Vec3(0, -0.02, -0.34), Vec3(0.09, 0.14, 0.26), _polymer),
        const GunBox(Vec3(0, 0.03, -0.52), Vec3(0.07, 0.11, 0.12), _gunmetalLight),
      ];
    case 'sniper':
      return <GunBox>[
        const GunBox(Vec3(0, 0, 0.10), Vec3(0.14, 0.15, 0.62), _gunmetal),
        const GunBox(Vec3(0, 0.02, 0.58), Vec3(0.055, 0.055, 0.44), _gunmetalLight),
        const GunBox(Vec3(0, 0.02, 0.84), Vec3(0.04, 0.04, 0.10), _polymer),
        const GunBox(Vec3(0, 0.155, 0.14), Vec3(0.065, 0.075, 0.34), _gunmetalLight),
        const GunBox(Vec3(0, 0.155, 0.34), Vec3(0.09, 0.09, 0.07), _accent),
        const GunBox(Vec3(0, 0.155, -0.04), Vec3(0.09, 0.09, 0.07), _accent),
        const GunBox(Vec3(0, -0.13, 0.12), Vec3(0.085, 0.22, 0.12), _polymer),
        const GunBox(Vec3(0, -0.11, -0.22), Vec3(0.11, 0.19, 0.10), _polymer),
        const GunBox(Vec3(0, -0.06, 0.16), Vec3(0.03, 0.07, 0.10), _polymer),
        const GunBox(Vec3(0, -0.02, -0.44), Vec3(0.09, 0.14, 0.30), _polymer),
        const GunBox(Vec3(0, 0.04, -0.62), Vec3(0.06, 0.10, 0.10), _gunmetalLight),
      ];
    case 'pistol':
    default:
      return <GunBox>[
        const GunBox(Vec3(0, 0.02, 0.02), Vec3(0.12, 0.13, 0.30), _gunmetal),
        const GunBox(Vec3(0, 0.02, 0.21), Vec3(0.065, 0.065, 0.14), _gunmetalLight),
        const GunBox(Vec3(0, 0.02, 0.29), Vec3(0.05, 0.05, 0.03), _polymer),
        const GunBox(Vec3(0, 0.09, 0.06), Vec3(0.035, 0.03, 0.22), _accent),
        const GunBox(Vec3(0, 0.115, 0.24), Vec3(0.018, 0.025, 0.02), _polymer),
        const GunBox(Vec3(0, -0.14, -0.02), Vec3(0.095, 0.26, 0.12), _polymer),
        const GunBox(Vec3(0, -0.055, -0.10), Vec3(0.075, 0.10, 0.09), _polymer),
        const GunBox(Vec3(0, -0.05, 0.06), Vec3(0.028, 0.055, 0.08), _polymer),
      ];
  }
}

class _Face {
  final List<Vec3> points;
  final Color color;

  _Face(this.points, this.color);
}

/// A gun turning on a turntable, for the weapon picker.
class RotatingWeapon extends StatefulWidget {
  const RotatingWeapon({
    super.key,
    required this.weaponId,
    this.period = const Duration(seconds: 7),
  });

  final String weaponId;
  final Duration period;

  @override
  State<RotatingWeapon> createState() => _RotatingWeaponState();
}

class _RotatingWeaponState extends State<RotatingWeapon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: widget.period,
  )..repeat();

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _spin,
      builder: (BuildContext context, Widget? child) {
        return WeaponView(
          weaponId: widget.weaponId,
          recoil: 0,
          sway: 0,
          spin: _spin.value * 6.28318,
          compact: true,
        );
      },
    );
  }
}

/// Draws a gun over the camera, kicking with recoil and swaying as the phone
/// moves.
class WeaponView extends StatelessWidget {
  const WeaponView({
    super.key,
    required this.weaponId,
    required this.recoil,
    required this.sway,
    this.aiming = false,
    this.spin = 0,
    this.compact = false,
  });

  final String weaponId;

  /// Extra rotation in radians, used by the picker to turn the model.
  final double spin;

  /// True in the weapon picker: centred and smaller, seen from the side.
  final bool compact;

  /// 0..1, 1 is the frame right after a shot.
  final double recoil;

  /// -1..1, the phone's roll, used to tilt the gun.
  final double sway;

  final bool aiming;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _GunPainter(
        boxes: gunMesh(weaponId),
        recoil: recoil,
        sway: sway,
        aiming: aiming,
        spin: spin,
        compact: compact,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _GunPainter extends CustomPainter {
  _GunPainter({
    required this.boxes,
    required this.recoil,
    required this.sway,
    required this.aiming,
    required this.spin,
    required this.compact,
  });

  final List<GunBox> boxes;
  final double recoil;
  final double sway;
  final bool aiming;
  final double spin;
  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    // In the hand the gun sits low and to the right, pointing away from you.
    // In the picker it is centred and seen from the side, turning.
    final double scale = compact
        ? size.shortestSide * 0.95
        : size.width * (aiming ? 0.62 : 0.58);
    final Vec3 camera = Vec3(0, compact ? 0.15 : 0.55, -1.35);
    final Vec3 anchor = compact
        ? Vec3(size.width * 0.5, size.height * 0.58, 0)
        : Vec3(size.width * 0.62, size.height * (aiming ? 0.98 : 1.04), 0);
    final double yaw = (compact ? -1.15 : -0.34) + sway * 0.05 + spin;
    final double pitch = -0.16 - recoil * 0.30;
    final double roll = 0.08 + sway * 0.04;

    final List<_Face> faces = <_Face>[];
    for (final GunBox box in boxes) {
      final List<Vec3> corners = <Vec3>[
        Vec3(-1, -1, -1),
        Vec3(1, -1, -1),
        Vec3(1, 1, -1),
        Vec3(-1, 1, -1),
        Vec3(-1, -1, 1),
        Vec3(1, -1, 1),
        Vec3(1, 1, 1),
        Vec3(-1, 1, 1),
      ].map((Vec3 unit) {
        final Vec3 local = Vec3(
          unit.x * box.size.x / 2,
          unit.y * box.size.y / 2,
          unit.z * box.size.z / 2,
        );
        final Vec3 world = local + box.centre;
        return world
            .rotateY(yaw)
            .rotateX(pitch)
            .rotateZ(roll)
            .rotateX(-0.06);
      }).toList();

      const List<List<int>> faceIndexes = <List<int>>[
        <int>[0, 1, 2, 3], // back
        <int>[5, 4, 7, 6], // front
        <int>[4, 0, 3, 7], // left
        <int>[1, 5, 6, 2], // right
        <int>[4, 5, 1, 0], // bottom
        <int>[3, 2, 6, 7], // top
      ];

      for (final List<int> indexes in faceIndexes) {
        final List<Vec3> points = indexes.map((int i) => corners[i]).toList();
        final Vec3 normal =
            (points[1] - points[0]).cross(points[2] - points[0]).normalised;
        final Vec3 toCamera = (camera - points[0]).normalised;
        if (normal.dot(toCamera) <= 0) continue;
        final double light =
            0.55 + 0.85 * normal.dot(const Vec3(-0.4, 0.8, -0.45).normalised).abs();
        faces.add(_Face(points, _shade(box.color, light)));
      }
    }

    faces.sort((_Face a, _Face b) => _depth(a).compareTo(_depth(b)));

    final Paint fill = Paint()..style = PaintingStyle.fill;
    final Paint edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = const Color(0x33000000);

    for (final _Face face in faces) {
      final Path path = Path();
      for (int i = 0; i < face.points.length; i++) {
        final Offset p = _project(face.points[i], camera, anchor, scale);
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
      fill.color = face.color;
      canvas.drawPath(path, fill);
      canvas.drawPath(path, edge);
    }
  }

  Color _shade(Color base, double light) {
    final double k = light.clamp(0.0, 1.4);
    return Color.fromARGB(
      255,
      (base.red * k).clamp(0, 255).round(),
      (base.green * k).clamp(0, 255).round(),
      (base.blue * k).clamp(0, 255).round(),
    );
  }

  double _depth(_Face face) {
    double sum = 0;
    for (final Vec3 point in face.points) {
      sum += point.z;
    }
    return sum / face.points.length;
  }

  Offset _project(Vec3 point, Vec3 camera, Vec3 anchor, double scale) {
    final double depth = (point.z - camera.z).clamp(0.2, 10.0);
    final double f = 1.9 * scale / depth;
    return Offset(
      anchor.x + (point.x - camera.x) * f,
      anchor.y - (point.y - camera.y) * f,
    );
  }

  @override
  bool shouldRepaint(_GunPainter oldDelegate) =>
      oldDelegate.spin != spin ||
      oldDelegate.compact != compact ||
      oldDelegate.recoil != recoil ||
      oldDelegate.sway != sway ||
      oldDelegate.aiming != aiming ||
      oldDelegate.boxes != boxes;
}
