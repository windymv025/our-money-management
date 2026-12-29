import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

bool _surfaceConverted = false;

/// When true, [takeScreenshot] takes none: a CI shard of the flow skips the
/// screenshots of the parts another shard already shows.
bool skipScreenshots = false;

/// Takes a screenshot named [name] of the current screen.
///
/// On web (`flutter drive`, headless Chrome in CI) the driver saves it to
/// `build/e2e_screenshots/`, and CI turns those into the GIF it posts on the
/// pull request. On Android the Flutter surface must first be converted to an
/// image, once per test (the binding turns it back when a test ends).
Future<void> takeScreenshot(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
  String name,
) async {
  if (skipScreenshots) return;
  if (!kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      !_surfaceConverted) {
    await binding.convertFlutterSurfaceToImage();
    _surfaceConverted = true;
    addTearDown(() => _surfaceConverted = false);
    await tester.pumpAndSettle();
  }
  // On Android the plugin retries until it gets a new Flutter image, and
  // asks for a frame only once; when no new image comes, it waits forever.
  // Keep asking for a repainted frame until the screenshot is taken.
  final frames = Timer.periodic(const Duration(milliseconds: 100), (_) {
    for (final view in binding.renderViews) {
      view.markNeedsPaint();
    }
    binding.scheduleFrame();
  });
  try {
    final shot = binding.takeScreenshot(name);
    if (kIsWeb) {
      await shot;
    } else {
      // Android screenshots are not part of the CI GIF (web): a stuck one
      // must not hang the whole run, and one the device fails to copy
      // ("Could not copy the pixels", a PixelCopy timeout) must not fail it.
      try {
        await shot.timeout(
          androidScreenshotTimeout,
          onTimeout: () {
            debugPrint('Screenshot "$name" timed out; continuing without it.');
            return const <int>[];
          },
        );
      } on PlatformException catch (error) {
        debugPrint(
          'Screenshot "$name" failed (${error.message}); continuing '
          'without it.',
        );
      }
    }
  } finally {
    frames.cancel();
  }
}

/// How long an Android screenshot may take before the run goes on without
/// it.
const Duration androidScreenshotTimeout = Duration(seconds: 30);
