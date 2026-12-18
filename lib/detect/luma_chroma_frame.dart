import 'dart:typed_data';

/// One camera frame split into luma and chroma.
///
/// Two layouts exist on Android, so both are supported:
///  * three separate planes (Y, Cb, Cr) - the usual `ImageFormatGroup.yuv420`;
///  * one interleaved chroma plane (NV21 or NV12).
///
/// Keeping this class free of Flutter imports lets the detector be unit tested
/// with plain byte buffers.
class LumaChromaFrame {
  final int width;
  final int height;

  final Uint8List luma;
  final int lumaRowStride;

  final Uint8List? _cbPlane;
  final Uint8List? _crPlane;
  final Uint8List? _interleaved;
  /// Row length of the chroma plane in bytes.
  final int chromaRowStride;

  /// 1 for a plain plane, 2 when U and V are interleaved.
  final int chromaPixelStride;

  final bool _interleavedIsVFirst;

  /// Chroma is stored at half resolution in both directions for 4:2:0.
  static const int chromaShiftX = 1;
  static const int chromaShiftY = 1;

  LumaChromaFrame.separate({
    required this.width,
    required this.height,
    required this.luma,
    required this.lumaRowStride,
    required Uint8List cb,
    required Uint8List cr,
    required this.chromaRowStride,
    this.chromaPixelStride = 1,
  })  : _cbPlane = cb,
        _crPlane = cr,
        _interleaved = null,
        _interleavedIsVFirst = false;

  LumaChromaFrame.interleaved({
    required this.width,
    required this.height,
    required this.luma,
    required this.lumaRowStride,
    required Uint8List chroma,
    required this.chromaRowStride,
    bool vFirst = true,
  })  : _cbPlane = null,
        _crPlane = null,
        _interleaved = chroma,
        chromaPixelStride = 2,
        _interleavedIsVFirst = vFirst;

  bool get isInterleaved => _interleaved != null;

  int lumaAt(int x, int y) {
    final int index = y * lumaRowStride + x;
    if (index < 0 || index >= luma.length) return 0;
    return luma[index];
  }

  int _chromaIndex(int x, int y) {
    final int cx = x >> chromaShiftX;
    final int cy = y >> chromaShiftY;
    return cy * chromaRowStride + cx * chromaPixelStride;
  }

  int cbAt(int x, int y) {
    final int index = _chromaIndex(x, y);
    final Uint8List? plane = _cbPlane;
    if (plane != null) {
      if (index < 0 || index >= plane.length) return 128;
      return plane[index];
    }
    final Uint8List? packed = _interleaved;
    if (packed == null) return 128;
    final int at = _interleavedIsVFirst ? index + 1 : index;
    if (at < 0 || at >= packed.length) return 128;
    return packed[at];
  }

  int crAt(int x, int y) {
    final int index = _chromaIndex(x, y);
    final Uint8List? plane = _crPlane;
    if (plane != null) {
      if (index < 0 || index >= plane.length) return 128;
      return plane[index];
    }
    final Uint8List? packed = _interleaved;
    if (packed == null) return 128;
    final int at = _interleavedIsVFirst ? index : index + 1;
    if (at < 0 || at >= packed.length) return 128;
    return packed[at];
  }
}
