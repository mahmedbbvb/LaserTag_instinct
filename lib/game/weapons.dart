/// The four weapons. Damage, rate, magazine and reload are the whole balance.
///
/// The host re-reads this table when it applies a shot, so a phone cannot
/// report more damage than its weapon does.
class WeaponSpec {
  final String id;
  final String name;
  final String arabicName;

  /// Damage for a body hit. Head hits multiply by [headMultiplier].
  final int damage;

  /// How many rounds a full magazine holds.
  final int magazine;

  /// Minimum time between two shots.
  final Duration fireInterval;

  final Duration reloadTime;

  /// Sound played when this weapon fires, under assets/sounds/.
  final String fireSound;

  /// One line describing the trade-off, shown in the picker.
  final String tagline;

  const WeaponSpec({
    required this.id,
    required this.name,
    required this.arabicName,
    required this.damage,
    required this.magazine,
    required this.fireInterval,
    required this.reloadTime,
    required this.fireSound,
    required this.tagline,
  });

  /// A head hit does this much of the body damage.
  static const double headMultiplier = 1.5;

  int damageFor(String matched) {
    if (matched == 'head') return (damage * headMultiplier).round();
    if (matched == 'blast') return damage;
    return damage;
  }

  /// Damage per second while the trigger is held, ignoring reloads.
  double get burstDps =>
      damage / (fireInterval.inMilliseconds / 1000).clamp(0.001, 10);

  /// Rounds a second.
  double get roundsPerSecond => 1000 / fireInterval.inMilliseconds;

  static const WeaponSpec pistol = WeaponSpec(
    id: 'pistol',
    name: 'PISTOL',
    arabicName: 'مسدس',
    damage: 18,
    magazine: 12,
    fireInterval: Duration(milliseconds: 320),
    reloadTime: Duration(milliseconds: 1200),
    fireSound: 'sounds/fire_pistol.wav',
    tagline: 'Starts in your hand. Always loaded, never impressive.',
  );

  static const WeaponSpec smg = WeaponSpec(
    id: 'smg',
    name: 'SMG',
    arabicName: 'رشاش صغير',
    damage: 9,
    magazine: 30,
    fireInterval: Duration(milliseconds: 90),
    reloadTime: Duration(milliseconds: 1600),
    fireSound: 'sounds/fire_smg.wav',
    tagline: 'Fast and light. You will reload more than you shoot.',
  );

  static const WeaponSpec rifle = WeaponSpec(
    id: 'rifle',
    name: 'RIFLE',
    arabicName: 'بندقية',
    damage: 24,
    magazine: 20,
    fireInterval: Duration(milliseconds: 240),
    reloadTime: Duration(milliseconds: 1900),
    fireSound: 'sounds/fire_rifle.wav',
    tagline: 'The middle of everything. Good at every range.',
  );

  static const WeaponSpec sniper = WeaponSpec(
    id: 'sniper',
    name: 'SNIPER',
    arabicName: 'قناصة',
    damage: 85,
    magazine: 5,
    fireInterval: Duration(milliseconds: 1400),
    reloadTime: Duration(milliseconds: 2600),
    fireSound: 'sounds/fire_sniper.wav',
    tagline: 'One head shot ends it. Miss and you are standing still.',
  );

  static const List<WeaponSpec> all = <WeaponSpec>[pistol, smg, rifle, sniper];

  static WeaponSpec byId(String? id) {
    for (final WeaponSpec weapon in all) {
      if (weapon.id == id) return weapon;
    }
    return pistol;
  }

  /// Grenades are a throwable, not a gun: fixed blast damage and radius.
  static const int grenadeDamage = 55;
  static const int grenadeCarry = 2;
  static const Duration grenadeFuse = Duration(milliseconds: 1800);
  static const Duration grenadeCooldown = Duration(seconds: 6);
}

/// Loot that can appear on the floor in front of a player.
enum PickupKind { ammo, health, grenade }

class PickupSpec {
  final PickupKind kind;
  final String label;
  final String arabicLabel;

  const PickupSpec(this.kind, this.label, this.arabicLabel);

  static const PickupSpec ammo =
      PickupSpec(PickupKind.ammo, 'AMMO', 'ذخيرة');
  static const PickupSpec health =
      PickupSpec(PickupKind.health, 'HEALTH', 'صحة');
  static const PickupSpec grenade =
      PickupSpec(PickupKind.grenade, 'GRENADE', 'قنبلة');
}

/// How much each pickup gives.
class PickupValue {
  static const int healthRestore = 35;
  static const int ammoRounds = 15;
  static const int grenades = 1;
}
