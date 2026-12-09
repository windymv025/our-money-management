import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:our_money/services/impl/photo/image_photo_compressor.dart';

Uint8List _png(int width, int height) {
  final image = img.Image(width: width, height: height);
  for (var y = 0; y < height; y += 7) {
    for (var x = 0; x < width; x += 5) {
      image.setPixelRgb(x, y, x % 256, y % 256, (x + y) % 256);
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  test('shrinks a wide photo to 1600 px on the long side and keeps its '
      'proportions', () {
    final out = compressPhotoBytes(_png(3200, 1200))!;
    final decoded = img.decodeJpg(out)!;
    expect(decoded.width, 1600);
    expect(decoded.height, 600);
    // A JPEG (the start-of-image marker).
    expect(out.sublist(0, 2), [0xFF, 0xD8]);
  });

  test('shrinks a tall photo by its height', () {
    final decoded = img.decodeJpg(compressPhotoBytes(_png(900, 2400))!)!;
    expect(decoded.height, 1600);
    expect(decoded.width, 600);
  });

  test('keeps the size of a photo that is small enough', () {
    final decoded = img.decodeJpg(compressPhotoBytes(_png(800, 600))!)!;
    expect(decoded.width, 800);
    expect(decoded.height, 600);
  });

  test('is null for bytes that are not an image', () {
    expect(compressPhotoBytes(Uint8List.fromList([1, 2, 3, 4])), isNull);
    expect(compressPhotoBytes(Uint8List(0)), isNull);
  });

  test('the service gives the same result and null for a bad file', () async {
    const compressor = ImagePhotoCompressor();
    final source = _png(1800, 900);
    expect(await compressor.compress(source), compressPhotoBytes(source));
    expect(await compressor.compress(Uint8List.fromList([9, 9])), isNull);
  });

  test('a transparent PNG becomes white, not black', () {
    final image = img.Image(width: 20, height: 20, numChannels: 4);
    for (var y = 0; y < 20; y++) {
      for (var x = 0; x < 20; x++) {
        image.setPixelRgba(x, y, 0, 0, 0, 0);
      }
    }
    final png = Uint8List.fromList(img.encodePng(image));
    final out = img.decodeJpg(compressPhotoBytes(png)!)!;
    final pixel = out.getPixel(10, 10);
    expect(pixel.r, greaterThan(240));
    expect(pixel.g, greaterThan(240));
    expect(pixel.b, greaterThan(240));
  });
}
