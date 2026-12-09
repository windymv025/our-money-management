import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;
import 'package:our_money/domain/attachments/attachment.dart';
import 'package:our_money/services/photo_compressor.dart';

/// The JPEG of [photo] with its long side at most [maxSide] pixels at
/// [quality], or `null` when [photo] is not an image. Applies the EXIF
/// orientation, so the pixels are upright, and keeps no metadata (location,
/// camera).
Uint8List? compressPhotoBytes(
  Uint8List photo, {
  int maxSide = attachmentMaxSide,
  int quality = attachmentJpegQuality,
}) {
  try {
    final decoded = img.decodeImage(photo);
    if (decoded == null) return null;
    var image = img.bakeOrientation(decoded);
    final longSide = math.max(image.width, image.height);
    if (longSide > maxSide) {
      image = image.width >= image.height
          ? img.copyResize(image, width: maxSide)
          : img.copyResize(image, height: maxSide);
    }
    // JPEG has no alpha: flatten onto white, or transparent pixels turn
    // black.
    if (image.hasAlpha) {
      final flat = img.Image(width: image.width, height: image.height)
        ..clear(img.ColorRgb8(255, 255, 255));
      image = img.compositeImage(flat, image);
    }
    return Uint8List.fromList(img.encodeJpg(image, quality: quality));
  } on Object {
    return null;
  }
}

/// Compresses with the `image` package, off the UI thread where the
/// platform has isolates.
class ImagePhotoCompressor implements PhotoCompressor {
  /// Creates the compressor.
  const new();

  @override
  Future<Uint8List?> compress(Uint8List photo) async {
    try {
      return await compute(compressPhotoBytes, photo);
    } on Object {
      return null;
    }
  }
}
