// Joins the PNG screenshots of an automation test run into one animated GIF,
// in file name order, so the pull request can show the run inline.
//
// Usage: dart run tool/make_e2e_gif.dart <screenshot_dir> <output.gif>
// Exits with code 1 when the folder has no PNG files.

import 'dart:io';

import 'package:image/image.dart' as img;

/// Width of the GIF in pixels; frames are scaled to it.
const int gifWidth = 390;

/// How long each screenshot stays on screen, in 1/100 s.
const int frameDelay = 150;

/// Returns the GIF bytes for [pngFiles], shown in the given order.
List<int> buildGif(List<File> pngFiles) {
  final encoder = img.GifEncoder(); // repeat: 0 = loop forever
  for (final file in pngFiles) {
    final frame = img.decodePng(file.readAsBytesSync());
    if (frame == null) {
      throw FormatException('Not a PNG file: ${file.path}');
    }
    final scaled = frame.width > gifWidth
        ? img.copyResize(frame, width: gifWidth)
        : frame;
    encoder.addFrame(scaled, duration: frameDelay);
  }
  return encoder.finish()!;
}

/// Writes the GIF for the PNG files in [screenshotDir] to [output] and
/// returns the exit code.
int run(Directory screenshotDir, File output, StringSink out) {
  final pngFiles = screenshotDir.existsSync()
      ? (screenshotDir
            .listSync()
            .whereType<File>()
            .where((file) => file.path.toLowerCase().endsWith('.png'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path)))
      : <File>[];
  if (pngFiles.isEmpty) {
    out.writeln('make_e2e_gif: no PNG files in ${screenshotDir.path}');
    return 1;
  }
  output
    ..createSync(recursive: true)
    ..writeAsBytesSync(buildGif(pngFiles));
  out.writeln(
    'make_e2e_gif: wrote ${output.path} from ${pngFiles.length} screenshot(s)',
  );
  return 0;
}

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln(
      'Usage: dart run tool/make_e2e_gif.dart <screenshot_dir> <output.gif>',
    );
    exitCode = 64;
    return;
  }
  exitCode = run(Directory(args[0]), File(args[1]), stdout);
}
