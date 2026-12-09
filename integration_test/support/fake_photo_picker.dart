import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:our_money/services/photo_picker.dart';

/// A [PhotoPicker] for the automation tests: the camera and the gallery give
/// a generated image, so no system dialog opens.
class FakePhotoPicker implements PhotoPicker {
  /// Creates the picker.
  new();

  /// A receipt-like image of [width] by [height] pixels with [shade] on it.
  static Uint8List image({
    int width = 1800,
    int height = 1200,
    int shade = 120,
  }) {
    final photo = img.Image(width: width, height: height);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        photo.setPixelRgb(x, y, shade, (x ~/ 8) % 256, (y ~/ 8) % 256);
      }
    }
    return Uint8List.fromList(img.encodePng(photo));
  }

  @override
  Future<Uint8List?> takePhoto() async => image();

  @override
  Future<List<Uint8List>> pickPhotos() async => [
    image(shade: 60),
    image(width: 1200, height: 1800, shade: 180),
  ];
}
