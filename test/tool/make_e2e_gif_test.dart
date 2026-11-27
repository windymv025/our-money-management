import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import '../../tool/make_e2e_gif.dart';

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('make_e2e_gif_test');
  });

  tearDown(() {
    root.deleteSync(recursive: true);
  });

  void writePng(String name, {required int width, required int height}) {
    File('${root.path}/shots/$name')
      ..createSync(recursive: true)
      ..writeAsBytesSync(
        img.encodePng(img.Image(width: width, height: height)),
      );
  }

  test('joins the screenshots in name order into a looping GIF', () {
    writePng('02-second.png', width: 780, height: 1688);
    writePng('01-first.png', width: 780, height: 1688);
    final output = File('${root.path}/out/demo.gif');
    final log = StringBuffer();

    expect(run(Directory('${root.path}/shots'), output, log), 0);

    final gif = img.decodeGif(output.readAsBytesSync())!;
    expect(gif.numFrames, 2);
    expect(gif.width, gifWidth);
    expect(gif.height, 844);
    expect(log.toString(), contains('2 screenshot(s)'));
  });

  test('keeps screenshots narrower than the GIF width at their size', () {
    writePng('01.png', width: 200, height: 100);
    final output = File('${root.path}/demo.gif');

    expect(run(Directory('${root.path}/shots'), output, StringBuffer()), 0);

    final gif = img.decodeGif(output.readAsBytesSync())!;
    expect(gif.width, 200);
    expect(gif.numFrames, 1);
  });

  test('fails when there are no screenshots', () {
    final output = File('${root.path}/demo.gif');
    final log = StringBuffer();

    expect(run(Directory('${root.path}/missing'), output, log), 1);
    expect(output.existsSync(), isFalse);
    expect(log.toString(), contains('no PNG files'));
  });
}
