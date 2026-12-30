// Firebase client configuration for the `dev` flavor (project `ourmoney-dev`).
//
// These values identify the Firebase project; they are not secrets. Access is
// protected by App Check, Security Rules and API key restrictions.
// Registered with the Firebase MCP on 2026-11-28; regenerate with
// `flutterfire configure` if the apps change.

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Options for project `ourmoney-dev`.
abstract final class DevFirebaseOptions {
  /// Options for the current platform.
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => android,
      _ => throw UnsupportedError(
        'OurMoney is built for Android and web only.',
      ),
    };
  }

  /// Web app.
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBIMLKKvDYfAkfjRod_r2x-r1OFuhBEDmo',
    appId: '1:1082539481188:web:8d2ff6aee0e36c3d47a771',
    messagingSenderId: '1082539481188',
    projectId: 'ourmoney-dev',
    // The app's own address, not firebaseapp.com, which some networks block:
    // worker/firebase_auth_proxy.js serves the sign-in pages there. Keep it
    // when regenerating this file.
    authDomain: 'ourmoney-dev.wmv.io.vn',
    storageBucket: 'ourmoney-dev.firebasestorage.app',
  );

  /// Android app.
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCzFykTopOwpKsyemix035EIWl99DRdds4',
    appId: '1:1082539481188:android:d31bd826c9ab106147a771',
    messagingSenderId: '1082539481188',
    projectId: 'ourmoney-dev',
    storageBucket: 'ourmoney-dev.firebasestorage.app',
  );
}
