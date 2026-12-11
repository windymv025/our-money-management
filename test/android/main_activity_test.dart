import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/services/impl/secure_window/method_channel_secure_window.dart';

/// Checks the Android side of the app lock (Story 12.1, AD-15): the window
/// protection `MainActivity` switches on the Dart channel, and the
/// biometric permission.
void main() {
  final activity = File(
    'android/app/src/main/kotlin/com/ourmoney/app/MainActivity.kt',
  ).readAsStringSync();
  final manifest = File('android/app/src/main/AndroidManifest.xml')
      .readAsStringSync();

  test('MainActivity listens on the channel the app sends on', () {
    expect(activity, contains('"${secureWindowChannel.name}"'));
    expect(activity, contains('"setSecure"'));
  });

  test('MainActivity sets and clears FLAG_SECURE', () {
    expect(
      activity,
      contains('addFlags(WindowManager.LayoutParams.FLAG_SECURE)'),
    );
    expect(
      activity,
      contains('clearFlags(WindowManager.LayoutParams.FLAG_SECURE)'),
    );
  });

  test('MainActivity is a FragmentActivity, as the biometric prompt needs', () {
    expect(activity, contains('FlutterFragmentActivity'));
  });

  test('the manifest asks for the biometric permission', () {
    expect(manifest, contains('android.permission.USE_BIOMETRIC'));
  });
}
