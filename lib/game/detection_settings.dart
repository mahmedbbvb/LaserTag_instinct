/// Everything that decides whether a shot counts.
///
/// The live values are shown in the debug readout on the game screen, and can
/// be changed with the sliders there while playing. Copy the values you settle
/// on back into the defaults below.
class DetectionSettings {
  // ---- pose detection (the normal path) ----

  /// Landmark likelihood below this counts as "low confidence". When the whole
  /// pose is below it we fall back to a generous fixed torso box instead of
  /// calling the shot a miss.
  final double poseGate;

  /// How far a landmark may be from the crosshair for a head/torso box to be
  /// considered; kept for symmetry with the marker path, unused by boxes.

  // ---- colour marker (fallback for dark rooms) ----

  /// Look at every Nth pixel. 4 keeps a 720p frame cheap.
  final int sampleStep;

  /// Y (brightness) floor. Below this the pixel is too dark to trust.
  final int minLuma;

  /// Cr (red-difference) floor. Magenta sits far above everything else here.
  final int minCr;

  /// Cb (blue-difference) floor. Magenta is high in both Cr and Cb.
  final int minCb;

  /// How many sampled pixels the blob needs before it counts at all.
  final int minBlobSamples;

  /// Minimum confidence (0..1) for a marker detection to be usable.
  final double minConfidence;

  /// How far the marker centre may be from the crosshair, as a fraction of the
  /// frame's short side, for a shot to count as a hit.
  final double hitTolerance;

  /// When true the coloured target band is shown and the marker detector is
  /// used instead of pose detection. Default is pose detection.
  final bool useMarkerFallback;

  /// ML Kit returns landmark coordinates in the rotated (upright) frame. If a
  /// device ever reports them unrotated, flip this in the tune sheet.
  final bool poseCoordsRotated;

  const DetectionSettings({
    this.poseGate = 0.55,
    this.sampleStep = 4,
    this.minLuma = 60,
    this.minCr = 168,
    this.minCb = 160,
    this.minBlobSamples = 36,
    this.minConfidence = 0.35,
    this.hitTolerance = 0.17,
    this.useMarkerFallback = false,
    this.poseCoordsRotated = true,
  });

  DetectionSettings copyWith({
    double? poseGate,
    int? sampleStep,
    int? minLuma,
    int? minCr,
    int? minCb,
    int? minBlobSamples,
    double? minConfidence,
    double? hitTolerance,
    bool? useMarkerFallback,
    bool? poseCoordsRotated,
  }) {
    return DetectionSettings(
      poseGate: poseGate ?? this.poseGate,
      sampleStep: sampleStep ?? this.sampleStep,
      minLuma: minLuma ?? this.minLuma,
      minCr: minCr ?? this.minCr,
      minCb: minCb ?? this.minCb,
      minBlobSamples: minBlobSamples ?? this.minBlobSamples,
      minConfidence: minConfidence ?? this.minConfidence,
      hitTolerance: hitTolerance ?? this.hitTolerance,
      useMarkerFallback: useMarkerFallback ?? this.useMarkerFallback,
      poseCoordsRotated: poseCoordsRotated ?? this.poseCoordsRotated,
    );
  }
}
