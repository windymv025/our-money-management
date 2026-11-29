import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

bool _surfaceConverted = false;

/// Takes a screenshot named [name] of the current screen.
///
/// On web (`flutter drive`, headless Chrome in CI) the driver saves it to
/// `build/e2e_screenshots/`, and CI turns those into the GIF it posts on the
/// pull request. On Android the Flutter surface must first be converted to an
/// image, once per run.
Future<void> takeScreenshot(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
  String name,
) async {
  if (!kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      !_surfaceConverted) {
    await binding.convertFlutterSurfaceToImage();
    _surfaceConverted = true;
    await tester.pumpAndSettle();
  }
  // On Android the plugin waits for a new Flutter frame and asks for one
  // only once; when that frame is drawn before the plugin looks, it waits
  // forever. Keep asking until the screenshot is taken.
  final frames = Timer.periodic(
    const Duration(milliseconds: 100),
    (_) => binding.scheduleFrame(),
  );
  try {
    await binding.takeScreenshot(name);
  } finally {
    frames.cancel();
  }
}
