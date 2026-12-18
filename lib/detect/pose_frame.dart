/// One body landmark, already normalised to 0..1 across the upright camera
/// frame (0,0 = top left as the player sees it).
class Landmark {
  final double x;
  final double y;
  final double likelihood;

  const Landmark({required this.x, required this.y, required this.likelihood});

  Landmark operator +(Landmark other) =>
      Landmark(x: x + other.x, y: y + other.y, likelihood: likelihood);

  @override
  String toString() =>
      '(${x.toStringAsFixed(3)}, ${y.toStringAsFixed(3)} @ ${likelihood.toStringAsFixed(2)})';
}

/// A rectangle in the same normalised space, with the confidence of the
/// landmarks that produced it.
class TargetBox {
  final double left;
  final double top;
  final double right;
  final double bottom;
  final double confidence;
  final String label;

  const TargetBox({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    required this.confidence,
    required this.label,
  });

  double get width => right - left;
  double get height => bottom - top;
  double get centerX => (left + right) / 2;
  double get centerY => (top + bottom) / 2;

  bool contains(double x, double y) =>
      x >= left && x <= right && y >= top && y <= bottom;

  @override
  String toString() =>
      '$label[${left.toStringAsFixed(2)},${top.toStringAsFixed(2)} -> '
      '${right.toStringAsFixed(2)},${bottom.toStringAsFixed(2)} '
      '@${confidence.toStringAsFixed(2)}]';
}

/// The result of one pose-detection pass.
class PoseFrame {
  final bool poseFound;
  final TargetBox? head;
  final TargetBox? torso;

  /// Average likelihood of the landmarks the boxes were built from, 0..1.
  final double confidence;

  /// True when the landmarks were too weak to trust and the generous fixed
  /// torso box was used instead of a measured one.
  final bool usedFallbackTorso;

  /// How long the on-device model took, in milliseconds.
  final int inferenceMs;

  /// Key landmarks, kept for the debug overlay.
  final Map<String, Landmark> landmarks;

  const PoseFrame({
    required this.poseFound,
    this.head,
    this.torso,
    this.confidence = 0,
    this.usedFallbackTorso = false,
    this.inferenceMs = 0,
    this.landmarks = const <String, Landmark>{},
  });

  const PoseFrame.empty({this.inferenceMs = 0})
      : poseFound = false,
        head = null,
        torso = null,
        confidence = 0,
        usedFallbackTorso = false,
        landmarks = const <String, Landmark>{};

  bool get hasTarget => poseFound && (head != null || torso != null);
}
