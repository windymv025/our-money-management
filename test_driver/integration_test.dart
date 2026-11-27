// Driver for running `integration_test/` with `flutter drive`, used for the
// web run in CI (headless Chrome). Saves every screenshot the tests take to
// build/e2e_screenshots/<name>.png.

import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() => integrationDriver(
  onScreenshot: (name, bytes, [args]) async {
    final file = File('build/e2e_screenshots/$name.png');
    await file.create(recursive: true);
    await file.writeAsBytes(bytes);
    return true;
  },
);
