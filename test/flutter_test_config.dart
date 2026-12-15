import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Share of pixels that may differ before a golden test fails.
///
/// Small, so real changes still fail, but large enough for anti-aliasing
/// differences between Windows (local) and Linux (CI) rendering.
const double goldenDiffTolerance = 0.005;

/// The bundled font files, loaded for every test so text and goldens use
/// the real font instead of the test font.
const List<String> appFontAssets = [
  'assets/fonts/Inter-Regular.ttf',
  'assets/fonts/Inter-Medium.ttf',
  'assets/fonts/Inter-SemiBold.ttf',
  'assets/fonts/Inter-Bold.ttf',
  'assets/fonts/Inter-ExtraBold.ttf',
];

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await loadAppFonts();
  await loadMaterialIcons();
  final comparator = goldenFileComparator;
  if (comparator is LocalFileComparator) {
    goldenFileComparator = TolerantGoldenFileComparator(
      Uri.parse('${comparator.basedir}test.dart'),
      tolerance: goldenDiffTolerance,
    );
  }
  await testMain();
}

/// Loads [appFontAssets] as the [appFontFamily] family.
Future<void> loadAppFonts() async {
  final loader = FontLoader(appFontFamily);
  for (final asset in appFontAssets) {
    loader.addFont(rootBundle.load(asset));
  }
  await loader.load();
}

/// Loads the bundled Material Icons font, so icons in goldens are drawn
/// instead of the test font's boxes.
Future<void> loadMaterialIcons() async {
  final loader = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await loader.load();
}

/// A [LocalFileComparator] that passes when at most [tolerance] of the
/// pixels differ.
class TolerantGoldenFileComparator extends LocalFileComparator {
  /// Creates a comparator for the test file at [testFile].
  new(super.testFile, {required this.tolerance});

  /// Share of pixels (0..1) that may differ.
  final double tolerance;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (result.passed || result.diffPercent <= tolerance) {
      result.dispose();
      return true;
    }
    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }
}
