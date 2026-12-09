import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:our_money/services/photo_compressor.dart';
import 'package:our_money/services/photo_picker.dart';
import 'package:our_money/services/photo_saver.dart';

/// A small valid image (a PNG of [size] by [size] pixels), so a thumbnail has
/// something to decode.
Uint8List testPhotoBytes({int size = 8, int shade = 120}) {
  final image = img.Image(width: size, height: size);
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      image.setPixelRgb(x, y, shade, (x * 20) % 256, (y * 20) % 256);
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

/// A [PhotoPicker] for tests: gives what is set in [camera] and [gallery].
class FakePhotoPicker implements PhotoPicker {
  /// Creates a picker that gives nothing until set.
  new({this.camera, this.gallery = const []});

  /// What the camera takes, or `null` for a cancelled camera.
  Uint8List? camera;

  /// What the gallery gives.
  List<Uint8List> gallery;

  /// How many times each source was opened.
  int cameraOpened = 0;

  /// How many times the gallery was opened.
  int galleryOpened = 0;

  @override
  Future<Uint8List?> takePhoto() async {
    cameraOpened++;
    return camera;
  }

  @override
  Future<List<Uint8List>> pickPhotos() async {
    galleryOpened++;
    return gallery;
  }
}

/// A [PhotoCompressor] for tests: gives the bytes back, except for a file
/// listed in [unreadable], which is not an image.
class FakePhotoCompressor implements PhotoCompressor {
  /// Creates a compressor that takes every file.
  new({this.unreadable = const []});

  /// The files that cannot be read as photos.
  final List<Uint8List> unreadable;

  @override
  Future<Uint8List?> compress(Uint8List photo) async =>
      unreadable.contains(photo) ? null : photo;
}

/// A [PhotoSaver] for tests: records what it was asked to save.
class FakePhotoSaver implements PhotoSaver {
  /// Creates a saver that works.
  new({this.works = true});

  /// Whether a save succeeds.
  bool works;

  /// The names saved, in order.
  final List<String> saved = [];

  @override
  Future<bool> save(String fileName, Uint8List bytes) async {
    saved.add(fileName);
    return works;
  }
}
