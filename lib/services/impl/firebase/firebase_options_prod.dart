// Firebase client configuration for the `prod` flavor
// (project `ourmoney-prod`).
//
// These values identify the Firebase project; they are not secrets. Access is
// protected by App Check, Security Rules and API key restrictions.
// Registered with the Firebase MCP on 2026-11-28; regenerate with
// `flutterfire configure` if the apps change.

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Options for project `ourmoney-prod`.
abstract final class ProdFirebaseOptions {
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
    apiKey: 'AIzaSyBKyOhZF76FSUTTAUNH-j7ylxB42shltsM',
    appId: '1:1029321711137:web:b013f1efb20404befc4d60',
    messagingSenderId: '1029321711137',
    projectId: 'ourmoney-prod',
    // The app's own address, not firebaseapp.com, which some networks block:
    // worker/firebase_auth_proxy.js serves the sign-in pages there. Keep it
    // when regenerating this file.
    authDomain: 'ourmoney.wmv.io.vn',
    storageBucket: 'ourmoney-prod.firebasestorage.app',
  );

  /// Android app.
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBgoC3pHvKRA8eI1iW_z-yNF0pQc3BMBpA',
    appId: '1:1029321711137:android:1b71eac7a45993d1fc4d60',
    messagingSenderId: '1029321711137',
    projectId: 'ourmoney-prod',
    storageBucket: 'ourmoney-prod.firebasestorage.app',
  );
}
