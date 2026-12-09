import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Checks the main Android manifest for the collection settings of AD-17:
/// Analytics and Crashlytics start off, no Advertising ID.
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml')
      .readAsStringSync();

  /// The `android:value` of the `<meta-data>` named [name], or `null`.
  String? metaData(String name) {
    final match = RegExp(
      r'<meta-data\s+android:name="' +
          RegExp.escape(name) +
          r'"\s+android:value="([^"]*)"\s*/>',
    ).firstMatch(manifest);
    return match?.group(1);
  }

  test('Analytics collects nothing until consent', () {
    expect(metaData('firebase_analytics_collection_enabled'), 'false');
  });

  test('Analytics never collects the Advertising ID or ad signals', () {
    expect(metaData('google_analytics_adid_collection_enabled'), 'false');
    expect(
      metaData('google_analytics_default_allow_ad_personalization_signals'),
      'false',
    );
  });

  test('the AD_ID permission merged in by the SDK is removed', () {
    expect(
      RegExp(
        r'<uses-permission\s+'
        r'android:name="com\.google\.android\.gms\.permission\.AD_ID"\s+'
        r'tools:node="remove"\s*/>',
      ).hasMatch(manifest),
      isTrue,
    );
  });

  test('Crashlytics still collects nothing until consent', () {
    expect(metaData('firebase_crashlytics_collection_enabled'), 'false');
  });

  test(
    'announcements from Firebase Console land in the announcements channel',
    () {
      expect(
        metaData(
          'com.google.firebase.messaging.default_notification_channel_id',
        ),
        'announcements',
      );
      expect(
        RegExp(
          r'default_notification_icon"\s+'
          'android:resource="@drawable/ic_stat_notification"',
        ).hasMatch(manifest),
        isTrue,
      );
    },
  );
}
