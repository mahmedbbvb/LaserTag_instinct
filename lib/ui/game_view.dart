import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../audio/sfx.dart';
import '../camera/pose_source.dart';
import '../detect/marker_detector.dart';
import '../detect/pose_frame.dart';
import '../game/game_config.dart';
import '../game/game_controller.dart';
import '../game/match_state.dart';
import '../game/pickup.dart';
import '../game/weapons.dart';
import 'screen_keep_on.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets/hud_overlays.dart';
import 'widgets/pose_overlay.dart';
import 'widgets/target_band.dart';
import 'widgets/tune_sheet.dart';
import 'widgets/weapon_view.dart';

/// A grenade in the air, or its blast once it lands.
class _GrenadeFlight {
  _GrenadeFlight(this.from, this.to);

  final Offset from;
  final Offset to;
  final Stopwatch age = Stopwatch()..start();
  bool exploded = false;

  static const int flightMs = 700;
  static const int blastMs = 700;

  bool get gone => age.elapsedMilliseconds > flightMs + blastMs;
  double get flightProgress =>
      (age.elapsedMilliseconds / flightMs).clamp(0.0, 1.0);
  double get blastProgress =>
      ((age.elapsedMilliseconds - flightMs) / blastMs).clamp(0.0, 1.0);
}

/// A damage number that floats up from where the hit landed.
class _DamageNumber {
  _DamageNumber(this.text, this.position, this.color);

  final String text;
  final Offset position; // normalised 0..1 in the camera frame
  final Color color;
  final Stopwatch age = Stopwatch()..start();

  bool get dead => age.elapsedMilliseconds > 900;
  double get progress => (age.elapsedMilliseconds / 900).clamp(0.0, 1.0);
}

/// The playing screen: camera, crosshair, gun in hand, and the HUD.
class GameView extends StatefulWidget {
  const GameView({super.key, required this.controller, required this.onExit});

  final GameController controller;
  final VoidCallback onExit;

  @override
  State<GameView> createState() => _GameViewState();
}

class _GameViewState extends State<GameView>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final Sfx _sfx = Sfx();

  CameraController? _camera;
  PoseSource? _source;
  StreamSubscription<AccelerometerEvent>? _accelerometer;
  Ticker? _ticker;

  String? _cameraError;
  bool _startingCamera = true;
  double _roll = 0;
  double _recoil = 0;
  bool _aiming = false;
  bool _roundEndSoundPlayed = false;

  final List<_DamageNumber> _damageNumbers = <_DamageNumber>[];
  final Stopwatch _sinceHit = Stopwatch();

  int _ammo = 0;
  bool _reloading = false;
  final Stopwatch _reloadClock = Stopwatch();
  final Stopwatch _sinceShot = Stopwatch()..start();
  int _grenades = WeaponSpec.grenadeCarry;
  int _roundLoaded = -1;
  String? _notice;
  DateTime? _countdownUntil;
  int _countdownShown = 0;

  /// Loot lives on this phone only: each player finds their own pickups.
  final PickupField _loot = PickupField();
  final List<_GrenadeFlight> _flights = <_GrenadeFlight>[];
  String? _aimedPickupId;
  final Stopwatch _pickupHold = Stopwatch();

  GameController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    controller.onFeedback = _onFeedback;
    controller.onTrigger = _onTrigger;
    _sfx.init();
    _accelerometer = accelerometerEventStream().listen((AccelerometerEvent event) {
      final double roll = math.atan2(event.x, event.y);
      if (!mounted) return;
      setState(() => _roll = roll.clamp(-1.2, 1.2) / 1.2);
    });
    _ticker = createTicker(_onTick)..start();
    WidgetsBinding.instance.addObserver(this);
    ScreenKeepOn.set(true);
    _initCamera();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The camera and the pose model do not survive being backgrounded on every
    // Android build, so stop cleanly on the way out and start again on return.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _source?.stop();
    } else if (state == AppLifecycleState.resumed) {
      _resumeCamera();
    }
  }

  Future<void> _resumeCamera() async {
    if (!mounted) return;
    if (_camera == null || _cameraError != null) {
      setState(() {
        _cameraError = null;
        _startingCamera = true;
      });
      await _initCamera();
      return;
    }
    try {
      final CameraController camera = _camera!;
      if (!camera.value.isInitialized) {
        await camera.initialize();
      }
      final PoseSource? source = _source;
      if (source != null) {
        await source.start();
      } else {
        await _initCamera();
      }
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        setState(() {
          _cameraError = 'Camera did not come back after the app resumed: $e';
        });
      }
    }
  }

  @override
  void dispose() {
    ScreenKeepOn.set(false);
    WidgetsBinding.instance.removeObserver(this);
    controller.onFeedback = null;
    controller.onTrigger = null;
    _ticker?.dispose();
    _accelerometer?.cancel();
    _source?.stop();
    _source?.dispose();
    _camera?.dispose();
    _sfx.dispose();
    super.dispose();
  }

  int _lastClockSecond = -1;

  void _onTick(Duration _) {
    if (!mounted) return;
    bool needsFrame = false;
    // The match clock and the loot both need a rebuild even when nothing else
    // is animating.
    final int second = DateTime.now().second;
    if (second != _lastClockSecond) {
      _lastClockSecond = second;
      needsFrame = true;
    }
    if (_recoil > 0) {
      _recoil = math.max(0, _recoil - 0.09);
      needsFrame = true;
    }
    if (_damageNumbers.isNotEmpty) {
      _damageNumbers.removeWhere((_DamageNumber n) => n.dead);
      needsFrame = true;
    }
    if (_reloading) {
      final WeaponSpec weapon = _myWeapon;
      if (_reloadClock.elapsed >= weapon.reloadTime) {
        _reloading = false;
        _ammo = weapon.magazine;
        setState(() {});
      } else {
        needsFrame = true;
      }
    }
    if (_tickLoot()) needsFrame = true;
    if (_tickGrenades()) needsFrame = true;
    if (_sinceHit.isRunning && _sinceHit.elapsedMilliseconds > 700) {
      _sinceHit.stop();
      _sinceHit.reset();
      needsFrame = true;
    }
    if (needsFrame) setState(() {});
  }

  /// Returns true while a grenade is in the air or exploding.
  bool _tickGrenades() {
    if (_flights.isEmpty) return false;
    for (final _GrenadeFlight flight in _flights) {
      if (!flight.exploded &&
          flight.age.elapsedMilliseconds >= _GrenadeFlight.flightMs) {
        flight.exploded = true;
        _sfx.playGrenade();
        HapticFeedback.heavyImpact();
      }
    }
    _flights.removeWhere((_GrenadeFlight flight) => flight.gone);
    return true;
  }

  /// Returns true when the loot layer changed and the screen must repaint.
  bool _tickLoot() {
    final MatchState? state = controller.state;
    if (state == null || !state.isPlaying) {
      if (_loot.all.isEmpty) return false;
      _loot.clear();
      return true;
    }
    final DateTime now = DateTime.now();
    bool changed = false;
    final int before = _loot.all.length;
    _loot.prune(now);
    if (_loot.all.length != before) changed = true;
    if (_loot.shouldSpawn(now)) {
      _loot.spawn(now);
      changed = true;
    }

    final Pickup? aimed = _loot.underAim(0.5, 0.5);
    if (aimed == null) {
      if (_aimedPickupId != null) changed = true;
      _aimedPickupId = null;
      _pickupHold
        ..stop()
        ..reset();
      return changed;
    }
    if (_aimedPickupId != aimed.id) {
      _aimedPickupId = aimed.id;
      _pickupHold
        ..reset()
        ..start();
      return true;
    }
    if (_pickupHold.elapsedMilliseconds > 600) {
      _collect(aimed);
      return true;
    }
    return changed;
  }

  void _collect(Pickup pickup) {
    _pickupHold
      ..stop()
      ..reset();
    _aimedPickupId = null;
    _loot.remove(pickup.id);
    switch (pickup.kind) {
      case PickupKind.ammo:
        _ammo = math.min(_myWeapon.magazine, _ammo + PickupValue.ammoRounds);
        break;
      case PickupKind.health:
        controller.requestHeal(PickupValue.healthRestore);
        break;
      case PickupKind.grenade:
        _grenades += PickupValue.grenades;
        break;
    }
    _sfx.playPickup();
    HapticFeedback.selectionClick();
    setState(() {});
  }

  PlayerScore? get _me {
    final MatchState? state = controller.state;
    if (state == null) return null;
    return state.players[controller.myId];
  }

  WeaponSpec get _myWeapon => WeaponSpec.byId(_me?.weaponId);

  Future<void> _initCamera() async {
    try {
      final List<CameraDescription> cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _cameraError = 'No camera found on this phone.';
            _startingCamera = false;
          });
        }
        return;
      }
      final CameraDescription back = cameras.firstWhere(
        (CameraDescription camera) =>
            camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final CameraController camera = CameraController(
        back,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await camera.initialize();
      if (!mounted) {
        await camera.dispose();
        return;
      }
      _camera = camera;
      final PoseSource source = PoseSource(
        controller: camera,
        settings: controller.settings,
      );
      source.pose.addListener(_pushTracking);
      source.marker.addListener(_pushTracking);
      source.consecutiveFailures.addListener(_onDetectionFailures);
      _source = source;
      await source.start();
      if (mounted) setState(() => _startingCamera = false);
    } on CameraException catch (e) {
      if (mounted) {
        setState(() {
          _cameraError = e.code == 'CameraAccessDenied'
              ? Ar.cameraPermission
              : (e.description ?? 'Camera error: ${e.code}');
          _startingCamera = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _cameraError = '$e';
          _startingCamera = false;
        });
      }
    }
  }

  /// If the pose model cannot run on this phone, do not leave the player with a
  /// camera that never finds anyone: switch to the colour marker and say so.
  void _onDetectionFailures() {
    final PoseSource? source = _source;
    if (source == null || !mounted) return;
    if (source.consecutiveFailures.value < 5) return;
    if (controller.settings.useMarkerFallback) return;
    setState(() {
      controller.settings =
          controller.settings.copyWith(useMarkerFallback: true);
      source.settings = controller.settings;
      _notice = 'The pose model is not running on this phone, so the game '
          'switched to the colour marker.';
    });
    Timer(const Duration(seconds: 6), () {
      if (mounted) setState(() => _notice = null);
    });
  }

  void _pushTracking() {
    final PoseSource? source = _source;
    if (source == null) return;
    controller.updateTracking(
      poseFrame: source.pose.value,
      markerResult: source.marker.value,
    );
  }

  void _onTrigger() {
    _sfx.playWeapon(_myWeapon.id);
  }

  void _onFeedback(ShotFeedback feedback) {
    if (!mounted) return;
    final bool onMe = feedback.targetId == controller.myId && feedback.hit;

    if (feedback.hit && feedback.byMe) {
      _sfx.playHit();
      HapticFeedback.mediumImpact();
      final PoseFrame? pose = controller.pose;
      final TargetBox? box = pose?.head ?? pose?.torso;
      _damageNumbers.add(
        _DamageNumber(
          '${feedback.damage}',
          Offset(box?.centerX ?? 0.5, (box?.centerY ?? 0.45) - 0.05),
          Colors.white,
        ),
      );
    } else if (feedback.hit && onMe) {
      _sfx.playHit();
      HapticFeedback.heavyImpact();
      _sinceHit
        ..reset()
        ..start();
    } else if (feedback.byMe) {
      _sfx.playMiss();
      HapticFeedback.selectionClick();
    }
    setState(() {});
  }

  void _startReload() {
    final WeaponSpec weapon = _myWeapon;
    if (_reloading || _ammo == weapon.magazine) return;
    _reloading = true;
    _reloadClock
      ..reset()
      ..start();
    _sfx.playReload();
    setState(() {});
  }

  bool get _countingDown {
    final DateTime? until = _countdownUntil;
    return until != null && DateTime.now().isBefore(until);
  }

  void _fire() {
    final MatchState? state = controller.state;
    if (state == null || !state.isPlaying) return;
    if (_countingDown) return;
    if (_reloading) return;
    final WeaponSpec weapon = _myWeapon;
    if (_sinceShot.elapsed < weapon.fireInterval) return;
    if (_ammo <= 0) {
      _startReload();
      return;
    }
    _sinceShot
      ..reset()
      ..start();
    _ammo -= 1;
    _recoil = 1;
    if (controller.isHost) _sfx.playWeapon(weapon.id);
    controller.fire();
    if (_ammo == 0) _startReload();
    setState(() {});
  }

  void _throwGrenade() {
    final MatchState? state = controller.state;
    if (state == null || !state.isPlaying || _grenades <= 0) return;
    _grenades -= 1;
    final PoseFrame? pose = controller.pose;
    final TargetBox? box = pose?.torso ?? pose?.head;
    _flights.add(
      _GrenadeFlight(
        const Offset(0.5, 0.98),
        Offset(box?.centerX ?? 0.5, box?.centerY ?? 0.5),
      ),
    );
    HapticFeedback.lightImpact();
    controller.throwGrenade();
    setState(() {});
  }

  void _syncRoundState(MatchState state) {
    if (state.isPlaying && state.round != _roundLoaded) {
      _roundLoaded = state.round;
      _ammo = _myWeapon.magazine;
      _grenades = WeaponSpec.grenadeCarry;
      _reloading = false;
      _reloadClock.reset();
      _loot.clear();
      _flights.clear();
      // Three beats before anyone can fire, so both phones start together.
      _countdownUntil = DateTime.now().add(const Duration(seconds: 3));
      _countdownShown = 3;
    }
  }

  @override
  Widget build(BuildContext context) {
    _source?.settings = controller.settings;
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        final MatchState? state = controller.state;
        if (state == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        _syncRoundState(state);
        if (state.isOver && !_roundEndSoundPlayed) {
          _roundEndSoundPlayed = true;
          _sfx.playRoundEnd();
        }
        if (!state.isOver && _roundEndSoundPlayed) {
          _roundEndSoundPlayed = false;
        }

        final bool taggedOut = (_me?.health ?? 1) <= 0;
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (bool didPop, Object? _) {
            if (didPop) return;
            _confirmLeave();
          },
          child: _screen(state, taggedOut),
        );
      },
    );
  }

  /// Leaving mid-match ends the room for everybody, so the back gesture asks
  /// first instead of dropping the player out of a live round.
  Future<void> _confirmLeave() async {
    final bool? leave = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(Ar.leaveTitle),
        content: Text(Ar.leaveBody,
            style: const TextStyle(fontSize: 14, height: 1.6)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(Ar.leaveNo),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(Ar.leaveYes,
                style: const TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (leave == true && mounted) widget.onExit();
  }

  Widget _screen(MatchState state, bool taggedOut) {
    return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: <Widget>[
              Column(
                children: <Widget>[
                  Expanded(child: _stage(state)),
                  if (controller.settings.useMarkerFallback) const TargetBand(),
                ],
              ),
              _topHud(state),
              _killFeed(state),
              _leftHealth(state),
              DetectionReadout(controller: controller),
              TargetChips(controller: controller),
              _bottomHud(state),
              if (state.isPlaying && _countingDown) _countdownOverlay(),
              if (taggedOut && !state.isOver) _taggedOutOverlay(),
              if (state.isOver) _resultOverlay(state),
              if (controller.link == LinkState.failed) _linkLostOverlay(),
            ],
          ),
        );
  }

  Widget _stage(MatchState state) {
    if (_cameraError != null) return _cameraProblem(_cameraError!);
    if (_startingCamera || _camera == null || _source == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final CameraController camera = _camera!;
    final PoseSource source = _source!;
    final double previewAspect = camera.value.aspectRatio;
    final double uprightAspect =
        source.swapsAxes ? 1 / previewAspect : previewAspect;

    return ValueListenableBuilder<PoseFrame?>(
      valueListenable: source.pose,
      builder: (BuildContext context, PoseFrame? pose, Widget? _) {
        return ValueListenableBuilder<DetectionResult?>(
          valueListenable: source.marker,
          builder: (BuildContext context, DetectionResult? marker, Widget? _) {
            final bool aimInside = controller.assessNow().hit;
            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Center(
                  child: AspectRatio(
                    aspectRatio: uprightAspect,
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        CameraPreview(camera),
                        PoseOverlay(
                          pose: pose,
                          marker: marker ?? const DetectionResult.none(),
                          markerFallback: controller.settings.useMarkerFallback,
                          aimInside: aimInside,
                        ),
                        if (state.isPlaying) ..._lootWidgets(),
                        ..._grenadeWidgets(),
                        if (state.isPlaying)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: WeaponView(
                                weaponId: _me?.weaponId ?? 'pistol',
                                recoil: _recoil,
                                sway: _roll,
                                aiming: _aiming,
                              ),
                            ),
                          ),
                        ..._damageNumbers.map(_damageNumberWidget),
                        if (_sinceHit.isRunning)
                          Positioned.fill(child: IgnorePointer(child: _redEdges())),
                      ],
                    ),
                  ),
                ),
                if (_notice != null)
                  Positioned(
                    left: 12,
                    right: 12,
                    top: 8,
                    child: _warning(_notice!),
                  )
                else if (controller.link == LinkState.failed)
                  Positioned(
                    left: 12,
                    right: 12,
                    top: 8,
                    child: _warning(
                      controller.errorMessage ?? Ar.linkLost,
                      danger: true,
                    ),
                  )
                else if (state.isPlaying && _trackingLost)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 10,
                    child: _warning(
                      controller.settings.useMarkerFallback
                          ? 'Point at the other phone, or move to better light.'
                          : Ar.trackingLost,
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  List<Widget> _grenadeWidgets() {
    return _flights.map((_GrenadeFlight flight) {
      if (!flight.exploded) {
        final double t = flight.flightProgress;
        final double arc = math.sin(t * math.pi) * 0.16;
        final Offset at = Offset(
          flight.from.dx + (flight.to.dx - flight.from.dx) * t,
          flight.from.dy + (flight.to.dy - flight.from.dy) * t - arc,
        );
        return Align(
          alignment: Alignment(at.dx * 2 - 1, at.dy * 2 - 1),
          child: IgnorePointer(
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF39414D),
                border: Border.all(color: AppColors.warn, width: 1.5),
              ),
            ),
          ),
        );
      }
      final double t = flight.blastProgress;
      return Align(
        alignment: Alignment(flight.to.dx * 2 - 1, flight.to.dy * 2 - 1),
        child: IgnorePointer(
          child: Opacity(
            opacity: (1 - t).clamp(0.0, 1.0),
            child: Container(
              width: 40 + 220 * t,
              height: 40 + 220 * t,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    AppColors.warn.withValues(alpha: 0.55),
                    AppColors.danger.withValues(alpha: 0.25),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }).toList();
  }

  List<Widget> _lootWidgets() {
    final DateTime now = DateTime.now();
    return _loot.all.map((Pickup pickup) {
      final bool aimed = pickup.id == _aimedPickupId;
      final double progress = aimed
          ? (_pickupHold.elapsedMilliseconds / 600).clamp(0.0, 1.0)
          : 0;
      final Color color = switch (pickup.kind) {
        PickupKind.ammo => AppColors.warn,
        PickupKind.health => AppColors.good,
        PickupKind.grenade => AppColors.accentAlt,
      };
      return Align(
        alignment: Alignment(pickup.x * 2 - 1, pickup.y * 2 - 1),
        child: IgnorePointer(
          child: Opacity(
            opacity: pickup.fadeAt(now).clamp(0.25, 1.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SizedBox(
                  width: 44,
                  height: 44,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      if (aimed)
                        SizedBox(
                          width: 44,
                          height: 44,
                          child: CircularProgressIndicator(
                            value: progress,
                            strokeWidth: 2.5,
                            valueColor: AlwaysStoppedAnimation<Color>(color),
                            backgroundColor: Colors.black.withValues(alpha: 0.4),
                          ),
                        ),
                      Transform.rotate(
                        angle: 0.785,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(3),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: color.withValues(alpha: 0.6),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  switch (pickup.kind) {
                    PickupKind.ammo => PickupSpec.ammo.arabicLabel,
                    PickupKind.health => PickupSpec.health.arabicLabel,
                    PickupKind.grenade => PickupSpec.grenade.arabicLabel,
                  },
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: color,
                    shadows: const <Shadow>[
                      Shadow(offset: Offset(1, 1), blurRadius: 2, color: Colors.black),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }).toList();
  }

  Widget _damageNumberWidget(_DamageNumber number) {
    final double t = number.progress;
    return Align(
      alignment: Alignment(
        number.position.dx * 2 - 1,
        number.position.dy * 2 - 1 - t * 0.35,
      ),
      child: IgnorePointer(
        child: Opacity(
          opacity: (1 - t).clamp(0.0, 1.0),
          child: Text(
            number.text,
            style: TextStyle(
              fontSize: 40 + 10 * (1 - t),
              fontWeight: FontWeight.w900,
              color: number.color,
              height: 1,
              shadows: const <Shadow>[
                Shadow(offset: Offset(2, 2), blurRadius: 0, color: Colors.black),
                Shadow(offset: Offset(-2, -2), blurRadius: 0, color: Colors.black),
                Shadow(offset: Offset(0, 2), blurRadius: 0, color: Colors.black),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _redEdges() {
    final double t = 1 - (_sinceHit.elapsedMilliseconds / 700).clamp(0.0, 1.0);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          radius: 1.05,
          colors: <Color>[
            Colors.transparent,
            AppColors.danger.withValues(alpha: 0.55 * t),
          ],
          stops: const <double>[0.55, 1.0],
        ),
      ),
    );
  }

  Widget _topHud(MatchState state) {
    final int elapsed = state.roundStartedAtMs == null
        ? 0
        : (DateTime.now().millisecondsSinceEpoch - state.roundStartedAtMs!) ~/ 1000;
    final int remaining = (GameConfig.roundSeconds - elapsed).clamp(0, GameConfig.roundSeconds);
    final String clock =
        '${(remaining ~/ 60).toString().padLeft(2, '0')}:${(remaining % 60).toString().padLeft(2, '0')}';
    final WeaponSpec weapon = _myWeapon;
    final bool empty = _ammo <= 0;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  clock,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                  ),
                ),
                Text(
                  'ROUND ${state.round} · ${Ar.freeForAll}',
                  style: kMono.copyWith(fontSize: 10),
                ),
              ],
            ),
            const Spacer(),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  '$_ammo/${weapon.magazine}',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: empty ? AppColors.danger : Colors.white,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
                Text(
                  weapon.name,
                  style: kMono.copyWith(fontSize: 10),
                ),
              ],
            ),
            IconButton(
              onPressed: () => showTuneSheet(context, controller),
              icon: const Icon(Icons.tune, size: 18),
              color: AppColors.textDim,
              tooltip: 'Tune',
            ),
          ],
        ),
      ),
    );
  }

  Widget _killFeed(MatchState state) {
    if (state.killFeed.isEmpty) return const SizedBox.shrink();
    final KillRecord kill = state.killFeed.last;
    final int age = DateTime.now().millisecondsSinceEpoch - kill.atMs;
    if (age > 4500) return const SizedBox.shrink();
    final String killer = state.players[kill.killer]?.name ?? '?';
    final String victim = state.players[kill.victim]?.name ?? '?';
    final bool mine = kill.killer == controller.myId;

    return Positioned(
      top: 74,
      left: 0,
      right: 0,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.good.withValues(alpha: 0.6)),
          ),
          child: Text(
            '$killer ${Ar.taggedVerb} $victim',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: mine ? AppColors.good : Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _leftHealth(MatchState state) {
    final PlayerScore? me = _me;
    final int health = me?.health ?? GameConfig.maxHealth;
    final double ratio = (health / GameConfig.maxHealth).clamp(0.0, 1.0);
    final Color color = ratio > 0.5
        ? AppColors.good
        : ratio > 0.25
            ? AppColors.warn
            : AppColors.danger;

    return Positioned(
      left: 14,
      top: 0,
      bottom: 0,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              '$health',
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w900,
                color: color,
                height: 1,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: 6,
              height: 96,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: FractionallySizedBox(
                  heightFactor: ratio,
                  child: Container(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomHud(MatchState state) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              _grenadeButton(state),
              const Spacer(),
              _ringButton(
                label: Ar.aim,
                active: _aiming,
                onTapDown: () => setState(() => _aiming = true),
                onTapUp: () => setState(() => _aiming = false),
                icon: Icons.center_focus_weak,
              ),
              const SizedBox(width: 14),
              _fireRing(state),
            ],
          ),
        ),
      ),
    );
  }

  Widget _grenadeButton(MatchState state) {
    final bool enabled = state.isPlaying && _grenades > 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Material(
          color: enabled ? AppColors.surface : AppColors.surfaceHigh,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: enabled ? _throwGrenade : null,
            child: SizedBox(
              width: 62,
              height: 62,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    Icons.blur_circular,
                    size: 20,
                    color: enabled ? AppColors.warn : AppColors.textDim,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$_grenades',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: enabled ? Colors.white : AppColors.textDim,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(Ar.grenade, style: kMono.copyWith(fontSize: 9)),
      ],
    );
  }

  Widget _ringButton({
    required String label,
    required bool active,
    required VoidCallback onTapDown,
    required VoidCallback onTapUp,
    required IconData icon,
  }) {
    return GestureDetector(
      onTapDown: (_) => onTapDown(),
      onTapUp: (_) => onTapUp(),
      onTapCancel: onTapUp,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active
                  ? AppColors.accentAlt.withValues(alpha: 0.22)
                  : Colors.black.withValues(alpha: 0.45),
              border: Border.all(
                color: active ? AppColors.accentAlt : AppColors.line,
                width: 1.6,
              ),
            ),
            child: Icon(icon, size: 24, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(label, style: kMono.copyWith(fontSize: 9)),
        ],
      ),
    );
  }

  Widget _fireRing(MatchState state) {
    final bool enabled = state.isPlaying && controller.link != LinkState.failed;
    final double progress = _reloading
        ? (_reloadClock.elapsedMilliseconds / _myWeapon.reloadTime.inMilliseconds)
            .clamp(0.0, 1.0)
        : 0;

    return GestureDetector(
      onTap: enabled ? _fire : null,
      onLongPressStart: enabled ? (_) => _fire() : null,
      child: SizedBox(
        width: 96,
        height: 96,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            SizedBox(
              width: 96,
              height: 96,
              child: CircularProgressIndicator(
                value: _reloading ? progress : 0,
                strokeWidth: 4,
                backgroundColor: Colors.black.withValues(alpha: 0.45),
                valueColor: const AlwaysStoppedAnimation<Color>(AppColors.warn),
              ),
            ),
            Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: enabled
                    ? (_reloading ? AppColors.surfaceHigh : AppColors.accent)
                    : AppColors.surfaceHigh,
              ),
              child: Center(
                child: Text(
                  _reloading ? Ar.reloading : (_ammo <= 0 ? Ar.noAmmo : Ar.fire),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: _reloading || _ammo <= 0 ? 11 : 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                    color: enabled ? Colors.white : AppColors.textDim,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _countdownOverlay() {
    final int left =
        (_countdownUntil!.difference(DateTime.now()).inMilliseconds / 1000).ceil();
    final int shown = left.clamp(1, 3);
    if (shown != _countdownShown) {
      _countdownShown = shown;
      HapticFeedback.selectionClick();
    }
    return Positioned.fill(
      child: IgnorePointer(
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.35),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '$shown',
                  style: const TextStyle(
                    fontSize: 96,
                    fontWeight: FontWeight.w900,
                    height: 1,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'استعد',
                  textDirection: TextDirection.rtl,
                  style: kMono.copyWith(fontSize: 14, color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _taggedOutOverlay() {
    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
          color: AppColors.danger.withValues(alpha: 0.55),
          alignment: Alignment.center,
          child: Text(
            Ar.tagged,
            style: const TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w900,
              letterSpacing: 6,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  /// The room is gone: the host closed the app, or the wifi dropped. Say so in
  /// one place and give a way out, instead of leaving a dead arena running
  /// behind a small warning bar.
  Widget _linkLostOverlay() {
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.92),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const Icon(Icons.link_off, color: AppColors.danger, size: 36),
                const SizedBox(height: 14),
                Text(
                  Ar.connectionLost,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  controller.errorMessage ?? Ar.linkLost,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.7,
                    color: AppColors.textDim,
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: widget.onExit,
                  child: const Text(Ar.leave),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _resultOverlay(MatchState state) {
    final bool matchOver = state.isMatchOver;
    final bool iWonRound = state.roundWinnerId == controller.myId;
    final bool iWonMatch = state.matchWinnerId == controller.myId;
    final List<MapEntry<String, PlayerScore>> table = state.standings();

    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.88),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            child: Column(
              children: <Widget>[
                Text(
                  matchOver
                      ? (iWonMatch ? Ar.matchWon : Ar.matchLost)
                      : (iWonRound ? Ar.roundWon : Ar.roundLost),
                  style: TextStyle(
                    fontSize: 13,
                    letterSpacing: 3,
                    color: (matchOver ? iWonMatch : iWonRound)
                        ? AppColors.good
                        : AppColors.danger,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  matchOver
                      ? (state.players[state.matchWinnerId ?? '']?.name ?? '')
                      : 'ROUND ${state.round} · ${state.roundsToWin} to win',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: ListView.builder(
                    itemCount: table.length,
                    itemBuilder: (BuildContext context, int index) {
                      final MapEntry<String, PlayerScore> entry = table[index];
                      final bool isMe = entry.key == controller.myId;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: isMe
                              ? AppColors.accent.withValues(alpha: 0.14)
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isMe ? AppColors.accent : AppColors.line,
                          ),
                        ),
                        child: Row(
                          children: <Widget>[
                            SizedBox(
                              width: 26,
                              child: Text(
                                '${index + 1}',
                                style: kMono.copyWith(color: AppColors.textDim),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                isMe ? '${entry.value.name} (${Ar.you})' : entry.value.name,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              '${entry.value.roundsWon}W · ${entry.value.hits}H',
                              style: kMono,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                if (matchOver) ...<Widget>[
                  FilledButton(
                    onPressed: controller.requestRematch,
                    child: Text(Ar.rematch),
                  ),
                  const SizedBox(height: 10),
                ] else ...<Widget>[
                  FilledButton(
                    onPressed: controller.requestNextRound,
                    child: Text(Ar.nextRound),
                  ),
                  const SizedBox(height: 10),
                ],
                OutlinedButton(
                  onPressed: widget.onExit,
                  child: Text(Ar.leave),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cameraProblem(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.videocam_off_outlined, color: AppColors.warn, size: 34),
            const SizedBox(height: 12),
            Text(
              Ar.noCamera,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: const TextStyle(fontSize: 12, color: AppColors.textDim, height: 1.6),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () {
                setState(() {
                  _cameraError = null;
                  _startingCamera = true;
                });
                _initCamera();
              },
              child: const Text('TRY AGAIN'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _warning(String text, {bool danger = false}) {
    final Color tint = danger ? AppColors.danger : AppColors.warn;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tint.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            danger ? Icons.link_off : Icons.wb_sunny_outlined,
            size: 16,
            color: tint,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 11, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  bool get _trackingLost {
    final DateTime? last = controller.lastPoseAt;
    if (last == null) return true;
    return DateTime.now().difference(last) > const Duration(milliseconds: 2500);
  }
}
