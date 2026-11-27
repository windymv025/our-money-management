import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Share of pixels that may differ before a golden test fails.
///
/// Small, so real changes still fail, but large enough for anti-aliasing
/// differences between Windows (local) and Linux (CI) rendering.
const double goldenDiffTolerance = 0.005;

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final comparator = goldenFileComparator;
  if (comparator is LocalFileComparator) {
    goldenFileComparator = TolerantGoldenFileComparator(
      Uri.parse('${comparator.basedir}test.dart'),
      tolerance: goldenDiffTolerance,
    );
  }
  await testMain();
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
