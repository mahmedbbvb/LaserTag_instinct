import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../audio/sfx.dart';
import '../camera/pose_source.dart';
import '../detect/hit_test.dart';
import '../detect/marker_detector.dart';
import '../detect/pose_frame.dart';
import '../game/game_config.dart';
import '../game/game_controller.dart';
import '../game/match_state.dart';
import 'theme.dart';
import 'widgets/health_bar.dart';
import 'widgets/pose_overlay.dart';
import 'widgets/target_band.dart';
import 'widgets/tune_sheet.dart';

/// The playing screen: camera preview, crosshair, health, hit log and the
/// debug readout used to tune detection on real phones.
class GameView extends StatefulWidget {
  const GameView({super.key, required this.controller, required this.onExit});

  final GameController controller;
  final VoidCallback onExit;

  @override
  State<GameView> createState() => _GameViewState();
}

class _GameViewState extends State<GameView> {
  final Sfx _sfx = Sfx();

  CameraController? _camera;
  PoseSource? _source;
  StreamSubscription<AccelerometerEvent>? _accelerometer;
  Timer? _flashTimer;
  Timer? _watchdog;

  String? _cameraError;
  bool _startingCamera = true;
  double _tilt = 0;
  Color? _flash;
  bool _debugExpanded = true;
  bool _roundEndSoundPlayed = false;

  GameController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    controller.onFeedback = _onFeedback;
    controller.onTrigger = _sfx.playFire;
    _sfx.init();
    _accelerometer = accelerometerEventStream().listen((AccelerometerEvent event) {
      final double tilt = math.atan2(event.x, event.y) * 180 / math.pi;
      if (!mounted) return;
      setState(() => _tilt = tilt);
    });
    _watchdog = Timer.periodic(const Duration(milliseconds: 600), (_) {
      if (mounted) setState(() {});
    });
    _initCamera();
  }

  @override
  void dispose() {
    controller.onFeedback = null;
    controller.onTrigger = null;
    _flashTimer?.cancel();
    _watchdog?.cancel();
    _accelerometer?.cancel();
    _source?.stop();
    _source?.dispose();
    _camera?.dispose();
    _sfx.dispose();
    super.dispose();
  }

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
      _source = source;
      await source.start();
      if (mounted) setState(() => _startingCamera = false);
    } on CameraException catch (e) {
      if (mounted) {
        setState(() {
          _cameraError = e.description ?? 'Camera error: ${e.code}';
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

  void _pushTracking() {
    final PoseSource? source = _source;
    if (source == null) return;
    controller.updateTracking(
      poseFrame: source.pose.value,
      markerResult: source.marker.value,
    );
  }

  void _onFeedback(ShotFeedback feedback) {
    if (!mounted) return;
    if (feedback.hit) {
      _sfx.playHit();
      HapticFeedback.heavyImpact();
      _showFlash(AppColors.good.withValues(alpha: 0.28));
    } else {
      _sfx.playMiss();
      HapticFeedback.selectionClick();
      _showFlash(AppColors.danger.withValues(alpha: 0.22));
    }
  }

  void _showFlash(Color color) {
    setState(() => _flash = color);
    _flashTimer?.cancel();
    _flashTimer = Timer(const Duration(milliseconds: 220), () {
      if (mounted) setState(() => _flash = null);
    });
  }

  void _fire() {
    if (!controller.isHost) {
      // The guest sends the shot to the host; the sound plays on trigger.
    } else {
      _sfx.playFire();
    }
    controller.fire();
  }

  bool get _trackingLost {
    final DateTime? last = controller.lastPoseAt;
    if (last == null) return true;
    return DateTime.now().difference(last) > const Duration(milliseconds: 2500);
  }

  @override
  Widget build(BuildContext context) {
    // The tune sheet replaces the settings object, so hand the new one to the
    // detector on every rebuild; otherwise the sliders would only affect the
    // hit test and not what the camera is looking for.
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
        if (state.isOver && !_roundEndSoundPlayed) {
          _roundEndSoundPlayed = true;
          _sfx.playRoundEnd();
        }
        if (!state.isOver && _roundEndSoundPlayed) {
          _roundEndSoundPlayed = false;
        }

        return Scaffold(
          body: SafeArea(
            child: Stack(
              children: <Widget>[
                Column(
                  children: <Widget>[
                    _header(state),
                    Expanded(child: _cameraArea(state)),
                    if (controller.settings.useMarkerFallback) const TargetBand(),
                    _bottomBar(state),
                  ],
                ),
                if (state.isOver) _roundOverOverlay(state),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _header(MatchState state) {
    final PlayerScore? mine = state.players[controller.myId];
    final String opponentId =
        state.opponentOf(controller.myId) ?? (controller.myId == 'p1' ? 'p2' : 'p1');
    final PlayerScore? theirs = state.players[opponentId];

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Row(
        children: <Widget>[
          HealthBar(
            name: mine?.name ?? 'You',
            health: mine?.health ?? GameConfig.maxHealth,
            isMe: true,
          ),
          const Spacer(),
          Column(
            children: <Widget>[
              Text(
                'ROUND ${state.round}',
                style: const TextStyle(
                  fontSize: 10,
                  letterSpacing: 1.6,
                  color: AppColors.textDim,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                controller.pingMs >= 0 ? '${controller.pingMs} ms' : '--',
                style: kMono.copyWith(color: AppColors.accentAlt),
              ),
            ],
          ),
          const Spacer(),
          HealthBar(
            name: theirs?.name ?? 'Opponent',
            health: theirs?.health ?? GameConfig.maxHealth,
            alignEnd: true,
          ),
          IconButton(
            onPressed: widget.onExit,
            icon: const Icon(Icons.close, size: 20),
            color: AppColors.textDim,
            tooltip: 'Leave the game',
          ),
        ],
      ),
    );
  }

  Widget _cameraArea(MatchState state) {
    if (_cameraError != null) {
      return _cameraProblem(_cameraError!);
    }
    if (_startingCamera || _camera == null || _source == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final CameraController camera = _camera!;
    final PoseSource source = _source!;
    final double previewAspect = camera.value.aspectRatio;
    final double uprightAspect = source.swapsAxes ? 1 / previewAspect : previewAspect;

    return ValueListenableBuilder<PoseFrame?>(
      valueListenable: source.pose,
      builder: (BuildContext context, PoseFrame? pose, Widget? _) {
        return ValueListenableBuilder<DetectionResult?>(
          valueListenable: source.marker,
          builder: (BuildContext context, DetectionResult? marker, Widget? _) {
            final bool aimInside = controller.assessNow().hit;
            return Stack(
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
                        if (_flash != null)
                          ColoredBox(color: _flash!),
                      ],
                    ),
                  ),
                ),
                if (controller.link == LinkState.failed)
                  Positioned(
                    left: 12,
                    right: 12,
                    top: 8,
                    child: _warning(
                      controller.errorMessage ??
                          'The link to the other phone dropped. Leave and join again.',
                      danger: true,
                    ),
                  )
                else if (state.isPlaying && _trackingLost)
                  Positioned(
                    left: 12,
                    right: 12,
                    top: 8,
                    child: _warning(
                      controller.settings.useMarkerFallback
                          ? 'No magenta marker in view. Point at the other phone, or move to better light.'
                          : 'No body detected. Move to better light, step back, or turn on the colour fallback.',
                    ),
                  ),
                if (controller.lastShot != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 10,
                    child: Center(child: _shotBadge(controller.lastShot!)),
                  ),
              ],
            );
          },
        );
      },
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
            const Text(
              'The camera did not start',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: AppColors.textDim),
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
        color: tint.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tint.withValues(alpha: 0.5)),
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

  Widget _shotBadge(ShotAssessment shot) {
    final bool hit = shot.hit;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: (hit ? AppColors.good : AppColors.danger).withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: (hit ? AppColors.good : AppColors.danger).withValues(alpha: 0.6),
        ),
      ),
      child: Text(
        hit ? 'HIT · ${shot.matched}' : 'MISS · ${shot.reason}',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: hit ? AppColors.good : AppColors.danger,
        ),
      ),
    );
  }

  Widget _bottomBar(MatchState state) {
    final PoseSource? source = _source;
    final PoseFrame? pose = source?.pose.value;
    final ShotAssessment preview = controller.assessNow();
    final double fps = source?.framesPerSecond.value ?? 0;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _hitLog(state),
                    if (_debugExpanded) ...<Widget>[
                      const SizedBox(height: 8),
                      _debugReadout(pose, preview, fps),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _fireButton(state),
            ],
          ),
          Row(
            children: <Widget>[
              TextButton(
                onPressed: () => setState(() => _debugExpanded = !_debugExpanded),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(60, 28),
                  alignment: Alignment.centerLeft,
                ),
                child: Text(
                  _debugExpanded ? 'HIDE DEBUG' : 'SHOW DEBUG',
                  style: kMono.copyWith(color: AppColors.textDim, fontSize: 10),
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => showTuneSheet(context, controller),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(50, 28),
                ),
                child: Text(
                  'TUNE',
                  style: kMono.copyWith(color: AppColors.accentAlt, fontSize: 10),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _hitLog(MatchState state) {
    final List<ShotRecord> recent = state.log.length > 3
        ? state.log.sublist(state.log.length - 3)
        : state.log;
    if (recent.isEmpty) {
      return const Text(
        'No shots yet',
        style: TextStyle(fontSize: 11, color: AppColors.textDim),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: recent.map((ShotRecord record) {
        final String shooter =
            state.players[record.shooter]?.name ?? record.shooter;
        final String target =
            state.players[record.target]?.name ?? record.target;
        return Text(
          record.hit
              ? '$shooter hit $target · ${record.damage} dmg · ${record.matched}'
              : '$shooter missed $target',
          style: kMono.copyWith(
            color: record.hit ? AppColors.good : AppColors.textDim,
          ),
        );
      }).toList(),
    );
  }

  Widget _debugReadout(PoseFrame? pose, ShotAssessment preview, double fps) {
    final PoseSource? source = _source;
    final DetectionResult marker =
        source?.marker.value ?? const DetectionResult.none();
    final String poseLine = pose == null
        ? 'pose: --'
        : pose.poseFound
            ? 'pose: found  conf ${pose.confidence.toStringAsFixed(2)}  '
                'gate ${controller.settings.poseGate.toStringAsFixed(2)}'
                '${pose.usedFallbackTorso ? '  FALLBACK BOX' : ''}'
            : 'pose: none in view';
    final String boxLine = pose == null
        ? 'boxes: --'
        : 'head ${_boxText(pose.head)}  torso ${_boxText(pose.torso)}';
    final String aimLine =
        'aim: ${preview.hit ? 'HIT READY (${preview.matched})' : 'no hit (${preview.reason})'}';
    final String perfLine =
        'model ${pose?.inferenceMs ?? 0} ms · det ${fps.toStringAsFixed(0)} fps · '
        'ping ${controller.pingMs >= 0 ? '${controller.pingMs} ms' : '--'} · '
        'tilt ${_tilt.toStringAsFixed(0)}°';
    final String modeLine = controller.settings.useMarkerFallback
        ? 'mode: colour marker · found ${marker.found} · conf ${marker.confidence.toStringAsFixed(2)} · '
            'dist ${marker.distanceFromCenter.toStringAsFixed(2)}'
        : 'mode: pose · ${controller.link.name}';

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(modeLine, style: kMono),
          Text(poseLine, style: kMono),
          Text(boxLine, style: kMono),
          Text(aimLine, style: kMono.copyWith(color: AppColors.accentAlt)),
          Text(perfLine, style: kMono),
        ],
      ),
    );
  }

  String _boxText(TargetBox? box) {
    if (box == null) return '--';
    return '${box.left.toStringAsFixed(2)},${box.top.toStringAsFixed(2)}>'
        '${box.right.toStringAsFixed(2)},${box.bottom.toStringAsFixed(2)}';
  }

  Widget _fireButton(MatchState state) {
    final bool enabled =
        state.isPlaying && controller.link != LinkState.failed;
    return SizedBox(
      width: 92,
      height: 92,
      child: Material(
        color: enabled ? AppColors.accent : AppColors.surfaceHigh,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: enabled ? _fire : null,
          child: Center(
            child: Text(
              'FIRE',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
                color: enabled ? Colors.white : AppColors.textDim,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _roundOverOverlay(MatchState state) {
    final bool iWon = state.winnerId == controller.myId;
    final String winnerName =
        state.players[state.winnerId ?? '']?.name ?? 'Nobody';
    return Positioned.fill(
      child: ColoredBox(
        color: AppColors.background.withValues(alpha: 0.82),
        child: Center(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 28),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.line),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  iWon ? 'ROUND WON' : 'ROUND LOST',
                  style: TextStyle(
                    fontSize: 12,
                    letterSpacing: 2.4,
                    color: iWon ? AppColors.good : AppColors.danger,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  iWon ? 'You win round ${state.round}' : '$winnerName wins round ${state.round}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: controller.requestRematch,
                  child: const Text('REMATCH'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: widget.onExit,
                  child: const Text('LEAVE'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
