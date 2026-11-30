import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:our_money/app/flavor.dart';
import 'package:our_money/services/backend_initializer.dart';
import 'package:our_money/services/backend_target.dart';
import 'package:our_money/services/impl/firebase/firebase_options_dev.dart';
import 'package:our_money/services/impl/firebase/firebase_options_prod.dart';

/// Region of the Cloud Functions, the same as Firestore and Storage (AD-16).
const String functionsRegion = 'asia-southeast1';

/// A made-up API key for the Emulator. It is not a key of any project; it
/// only has the shape of one (`A` and 38 more characters), because the
/// Android Functions SDK refuses to call even the Emulator without a
/// well-formed key.
const String emulatorApiKey = 'AIzaDemoKeyForTheOurMoneyEmulatorOnly00';

/// Options for the Emulator Suite: project `demo-ourmoney`, which does not
/// exist, so no request can reach a real project.
FirebaseOptions get emulatorFirebaseOptions => const FirebaseOptions(
  apiKey: emulatorApiKey,
  appId: kIsWeb
      ? '1:000000000000:web:0000000000000000000000'
      : '1:000000000000:android:0000000000000000000000',
  messagingSenderId: '000000000000',
  projectId: emulatorProjectId,
  authDomain: '$emulatorProjectId.firebaseapp.com',
  storageBucket: '$emulatorProjectId.appspot.com',
);

/// Options of the real Firebase project of [flavor], for web ([isWeb]) or
/// Android.
FirebaseOptions projectOptionsFor(Flavor flavor, {required bool isWeb}) =>
    switch (flavor) {
      Flavor.dev => isWeb ? DevFirebaseOptions.web : DevFirebaseOptions.android,
      Flavor.prod =>
        isWeb ? ProdFirebaseOptions.web : ProdFirebaseOptions.android,
    };

/// The Firestore cache of every platform (AD-2): persistent and without a
/// size limit, so nothing the reports need is ever evicted; on web shared
/// by every tab of the app.
///
/// The `cloud_firestore` settings setter merges new settings into these,
/// so the shared-computer choice (AD-15) can still switch to a memory cache
/// while the instance has not been created (nothing reads Firestore before
/// sign-in). On the Emulator on web, `useFirestoreEmulator` creates the
/// instance at start, so there the choice cannot change the cache. Nor can
/// it in a web session that starts while another tab of the app still
/// holds the cache left by a failed clear: the retried `clearPersistence`
/// at start creates the instance with these settings
/// (`LocalDataRepository.clearLeftovers`).
const Settings firestoreCacheSettings = Settings(
  persistenceEnabled: true,
  cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  webPersistentTabManager: WebPersistentMultipleTabManager(),
);

/// The `--dart-define=RECAPTCHA_SITE_KEY=…` value: the reCAPTCHA Enterprise
/// site key App Check uses on web.
const String _recaptchaSiteKeyDefine = String.fromEnvironment(
  'RECAPTCHA_SITE_KEY',
);

/// [BackendInitializer] for Firebase.
///
/// - Real project: initializes the project of the flavor and activates App
///   Check (Android: debug provider on `dev`, Play Integrity on `prod`; web:
///   reCAPTCHA Enterprise when a site key is given, otherwise the debug
///   provider on `dev`; web `prod` without a site key throws a
///   [StateError], because `prod` enforces App Check).
/// - Emulator: initializes project `demo-ourmoney` and points Auth,
///   Firestore, Functions and Storage at the Emulator; App Check stays off.
///
/// Both set [firestoreCacheSettings] right after `Firebase.initializeApp`.
///
/// On Android, Crashlytics and Analytics collection are turned off at every
/// start (AD-17): both SDKs keep the last setting across launches, and that
/// kept setting overrides the manifest flag. Only the consent state turns
/// them on again (`ErrorReporter.setCollectionEnabled(true)`,
/// `AnalyticsService.setCollectionEnabled(true)`).
class FirebaseBackendInitializer implements BackendInitializer {
  /// Creates the initializer. `recaptchaSiteKey` defaults to the
  /// `RECAPTCHA_SITE_KEY` dart-define.
  const new({this._recaptchaSiteKey = _recaptchaSiteKeyDefine});

  final String _recaptchaSiteKey;

  @override
  Future<void> initialize(BackendTarget target) async {
    final host = target.emulatorHost;
    if (host != null) {
      await Firebase.initializeApp(options: emulatorFirebaseOptions);
      // Before `_useEmulator`: on web `useFirestoreEmulator` creates the
      // Firestore instance, whose settings cannot change afterwards.
      _useCacheSettings();
      await _useEmulator(host);
    } else {
      await Firebase.initializeApp(
        options: projectOptionsFor(target.flavor, isWeb: kIsWeb),
      );
      _useCacheSettings();
      await _activateAppCheck(target.flavor);
    }
    if (!kIsWeb) {
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(false);
      await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(false);
    }
  }

  /// Sets [firestoreCacheSettings] on the default Firestore instance.
  void _useCacheSettings() =>
      FirebaseFirestore.instance.settings = firestoreCacheSettings;

  Future<void> _useEmulator(String host) async {
    // The host is chosen by resolveBackendTarget; the SDKs must not remap it.
    await FirebaseAuth.instance.useAuthEmulator(
      host,
      EmulatorPorts.auth,
      automaticHostMapping: false,
    );
    FirebaseFirestore.instance.useFirestoreEmulator(
      host,
      EmulatorPorts.firestore,
      automaticHostMapping: false,
    );
    FirebaseFunctions.instanceFor(region: functionsRegion).useFunctionsEmulator(
      host,
      EmulatorPorts.functions,
      automaticHostMapping: false,
    );
    await FirebaseStorage.instance.useStorageEmulator(
      host,
      EmulatorPorts.storage,
      automaticHostMapping: false,
    );
  }

  Future<void> _activateAppCheck(Flavor flavor) async {
    final choice = appCheckProviderFor(
      flavor: flavor,
      isWeb: kIsWeb,
      recaptchaSiteKey: _recaptchaSiteKey,
    );
    switch (choice) {
      case AppCheckChoice.webRecaptchaEnterprise:
        await FirebaseAppCheck.instance.activate(
          providerWeb: ReCaptchaEnterpriseProvider(_recaptchaSiteKey.trim()),
        );
      case AppCheckChoice.webDebug:
        await FirebaseAppCheck.instance.activate(
          providerWeb: WebDebugProvider(),
        );
      case AppCheckChoice.androidDebug:
        await FirebaseAppCheck.instance.activate(
          providerAndroid: const AndroidDebugProvider(),
        );
      case AppCheckChoice.androidPlayIntegrity:
        // Play Integrity is the SDK's default Android provider.
        await FirebaseAppCheck.instance.activate();
    }
  }
}

/// Which App Check provider a real-project build activates.
enum AppCheckChoice {
  /// reCAPTCHA Enterprise on web.
  webRecaptchaEnterprise,

  /// Debug provider on web `dev` without a site key.
  webDebug,

  /// Debug provider on Android `dev`.
  androidDebug,

  /// Play Integrity on Android `prod`.
  androidPlayIntegrity,
}

/// Picks the App Check provider for [flavor] on Android or web ([isWeb]).
///
/// Throws a [StateError] for web `prod` without [recaptchaSiteKey]: `prod`
/// enforces App Check, so such a build would have every request rejected.
AppCheckChoice appCheckProviderFor({
  required Flavor flavor,
  required bool isWeb,
  required String recaptchaSiteKey,
}) {
  if (!isWeb) {
    return switch (flavor) {
      Flavor.dev => AppCheckChoice.androidDebug,
      Flavor.prod => AppCheckChoice.androidPlayIntegrity,
    };
  }
  if (recaptchaSiteKey.trim().isNotEmpty) {
    return AppCheckChoice.webRecaptchaEnterprise;
  }
  if (flavor == Flavor.dev) return AppCheckChoice.webDebug;
  throw StateError(
    'RECAPTCHA_SITE_KEY is missing: web prod builds need '
    '--dart-define=RECAPTCHA_SITE_KEY=<key> for App Check.',
  );
}
