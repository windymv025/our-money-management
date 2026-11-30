import 'dart:async';

/// The tests of `services/impl` draw no widgets, and
/// `device_lock_web_test.dart` runs in a browser
/// (`flutter test --platform chrome`), where the fonts and the golden
/// comparator of `test/flutter_test_config.dart` (which needs `dart:io`)
/// cannot load. Flutter uses only the nearest config file, so this one
/// runs the tests as they are.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await testMain();
}
