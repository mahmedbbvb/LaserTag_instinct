import 'package:flutter/material.dart';

import '../../game/game_controller.dart';
import '../theme.dart';

/// Live sliders for the numbers that decide a hit, so the two of you can tune
/// the game on the phones without rebuilding it.
Future<void> showTuneSheet(BuildContext context, GameController controller) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (BuildContext context) {
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setSheetState) {
          final ThemeData theme = Theme.of(context);

          Widget slider({
            required String label,
            required double value,
            required double min,
            required double max,
            required ValueChanged<double> onChanged,
            String Function(double)? format,
          }) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(label, style: const TextStyle(fontSize: 13)),
                    Text(
                      format == null ? value.toStringAsFixed(2) : format(value),
                      style: kMono.copyWith(color: AppColors.accentAlt),
                    ),
                  ],
                ),
                Slider(
                  value: value.clamp(min, max).toDouble(),
                  min: min,
                  max: max,
                  onChanged: (double next) {
                    onChanged(next);
                    setSheetState(() {});
                    controller.notifyListeners();
                  },
                ),
              ],
            );
          }

          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 18,
              bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text('Tune the hit test', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  const Text(
                    'Changes apply immediately on this phone. Copy the values you like into lib/game/detection_settings.dart.',
                    style: TextStyle(fontSize: 12, color: AppColors.textDim),
                  ),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Colour marker fallback'),
                    subtitle: const Text(
                      'For dark rooms. Shows the magenta band and uses it instead of pose detection.',
                      style: TextStyle(fontSize: 12, color: AppColors.textDim),
                    ),
                    value: controller.settings.useMarkerFallback,
                    onChanged: (bool value) {
                      controller.settings = controller.settings
                          .copyWith(useMarkerFallback: value);
                      setSheetState(() {});
                      controller.notifyListeners();
                    },
                  ),
                  const Divider(color: AppColors.line),
                  slider(
                    label: 'Pose confidence gate',
                    value: controller.settings.poseGate,
                    min: 0.2,
                    max: 0.95,
                    onChanged: (double v) => controller.settings =
                        controller.settings.copyWith(poseGate: v),
                  ),
                  slider(
                    label: 'Marker: minimum confidence',
                    value: controller.settings.minConfidence,
                    min: 0.1,
                    max: 0.9,
                    onChanged: (double v) => controller.settings =
                        controller.settings.copyWith(minConfidence: v),
                  ),
                  slider(
                    label: 'Marker: aim tolerance',
                    value: controller.settings.hitTolerance,
                    min: 0.05,
                    max: 0.4,
                    onChanged: (double v) => controller.settings =
                        controller.settings.copyWith(hitTolerance: v),
                  ),
                  slider(
                    label: 'Marker: Cr threshold',
                    value: controller.settings.minCr.toDouble(),
                    min: 120,
                    max: 220,
                    format: (double v) => v.round().toString(),
                    onChanged: (double v) => controller.settings =
                        controller.settings.copyWith(minCr: v.round()),
                  ),
                  slider(
                    label: 'Marker: Cb threshold',
                    value: controller.settings.minCb.toDouble(),
                    min: 120,
                    max: 220,
                    format: (double v) => v.round().toString(),
                    onChanged: (double v) => controller.settings =
                        controller.settings.copyWith(minCb: v.round()),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Pose coordinates are rotated'),
                    subtitle: const Text(
                      'Leave on. Turn off only if the boxes are drawn sideways.',
                      style: TextStyle(fontSize: 12, color: AppColors.textDim),
                    ),
                    value: controller.settings.poseCoordsRotated,
                    onChanged: (bool value) {
                      controller.settings = controller.settings
                          .copyWith(poseCoordsRotated: value);
                      setSheetState(() {});
                      controller.notifyListeners();
                    },
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
