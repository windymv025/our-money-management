import 'dart:typed_data';

/// Shrinks a receipt photo before it is stored and uploaded (Story 11.4):
/// a JPEG whose long side is at most 1600 pixels, at about 80 % quality.
abstract interface class PhotoCompressor {
  /// The compressed JPEG of [photo], or `null` when [photo] is not an image
  /// the device can read. Never throws.
  Future<Uint8List?> compress(Uint8List photo);
}
