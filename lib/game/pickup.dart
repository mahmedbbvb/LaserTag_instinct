import 'dart:math';

import 'weapons.dart';

/// One loot object lying on the floor of *this* phone's view.
///
/// Loot is deliberately local: each phone places its own pickups in its own
/// camera frame, and only the player holding that phone is affected. Nothing
/// about loot is shared between phones except the health a pickup heals, which
/// the host applies because health is part of the match.
class Pickup {
  final String id;
  final PickupKind kind;

  /// Position in this phone's own upright camera frame, 0..1.
  final double x;
  final double y;
  final DateTime spawnedAt;
  final Duration lifetime;

  Pickup({
    required this.id,
    required this.kind,
    required this.x,
    required this.y,
    required this.spawnedAt,
    required this.lifetime,
  });

  bool expiredAt(DateTime now) => now.difference(spawnedAt) > lifetime;

  /// How faded it should look as it runs out.
  double fadeAt(DateTime now) {
    final double left =
        1 - now.difference(spawnedAt).inMilliseconds / lifetime.inMilliseconds;
    return left.clamp(0.0, 1.0);
  }
}

/// Keeps a few pickups in front of the player and decides what the crosshair is
/// over. Pure logic, so the rules can be tested without a camera.
class PickupField {
  PickupField({
    Random? random,
    this.maxPickups = 3,
    this.lifetime = const Duration(seconds: 22),
    this.spawnEvery = const Duration(seconds: 7),
  }) : _random = random ?? Random();

  final Random _random;
  final int maxPickups;
  final Duration lifetime;
  final Duration spawnEvery;

  final List<Pickup> _pickups = <Pickup>[];
  DateTime? _lastSpawn;
  int _counter = 0;

  List<Pickup> get all => List<Pickup>.unmodifiable(_pickups);

  /// True when it is time for another pickup and there is room for one.
  bool shouldSpawn(DateTime now) {
    if (_pickups.length >= maxPickups) return false;
    final DateTime? last = _lastSpawn;
    if (last == null) return true;
    return now.difference(last) >= spawnEvery;
  }

  /// Places a pickup somewhere on the floor in front of the player: low in the
  /// frame, never hard against an edge.
  Pickup spawn(DateTime now, {PickupKind? kind}) {
    final PickupKind chosen = kind ?? _rollKind();
    final Pickup pickup = Pickup(
      id: 'loot-${_counter++}',
      kind: chosen,
      x: 0.2 + _random.nextDouble() * 0.6,
      y: 0.58 + _random.nextDouble() * 0.26,
      spawnedAt: now,
      lifetime: lifetime,
    );
    _pickups.add(pickup);
    _lastSpawn = now;
    return pickup;
  }

  PickupKind _rollKind() {
    final int roll = _random.nextInt(100);
    if (roll < 50) return PickupKind.ammo;
    if (roll < 80) return PickupKind.health;
    return PickupKind.grenade;
  }

  void prune(DateTime now) {
    _pickups.removeWhere((Pickup pickup) => pickup.expiredAt(now));
  }

  void remove(String id) {
    _pickups.removeWhere((Pickup pickup) => pickup.id == id);
  }

  /// The pickup the crosshair is over, if any.
  Pickup? underAim(double aimX, double aimY, {double radius = 0.085}) {
    Pickup? closest;
    double closestDistance = radius;
    for (final Pickup pickup in _pickups) {
      final double dx = pickup.x - aimX;
      final double dy = pickup.y - aimY;
      final double distance = dx * dx + dy * dy;
      if (distance <= closestDistance * closestDistance) {
        closest = pickup;
        closestDistance = distance;
      }
    }
    return closest;
  }

  void clear() {
    _pickups.clear();
    _lastSpawn = null;
  }
}
