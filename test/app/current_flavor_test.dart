import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/flavor.dart';

const String _flavorDefine = String.fromEnvironment('FLAVOR');

void main() {
  // Covers the web path: run with --dart-define=FLAVOR=dev|prod (CI does).
  test(
    'currentFlavor reads the FLAVOR dart-define',
    () {
      expect(currentFlavor().name, _flavorDefine);
    },
    skip: _flavorDefine.isEmpty
        ? 'Run with --dart-define=FLAVOR=dev|prod to cover this path.'
        : false,
  );
}
