import 'dart:async';
import 'dart:ui' show ErrorCallback, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/app_restart_scope.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/licenses.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/web_semantics.dart';
import 'package:our_money/data/firestore/firestore_consent_repository.dart';
import 'package:our_money/data/firestore/firestore_household_repository.dart';
import 'package:our_money/data/firestore/firestore_local_data_repository.dart';
import 'package:our_money/data/firestore/firestore_members_repository.dart';
import 'package:our_money/data/firestore/firestore_user_settings_repository.dart';
import 'package:our_money/domain/consent/consent_repository.dart';
import 'package:our_money/domain/household/household_repository.dart';
import 'package:our_money/domain/household/members_repository.dart';
import 'package:our_money/domain/settings/user_settings_repository.dart';
import 'package:our_money/domain/sync/local_data_repository.dart';
import 'package:our_money/services/analytics_service.dart';
import 'package:our_money/services/auth_service.dart';
import 'package:our_money/services/backend_initializer.dart';
import 'package:our_money/services/backend_target.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/feature_flags.dart';
import 'package:our_money/services/impl/consent_gated_error_reporter.dart';
import 'package:our_money/services/impl/firebase/firebase_analytics_service.dart';
import 'package:our_money/services/impl/firebase/firebase_auth_service.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart';
import 'package:our_money/services/impl/firebase/firebase_feature_flags.dart';
import 'package:our_money/services/impl/home_screen_hint/home_screen_hint_service.dart';
import 'package:our_money/services/impl/platform_error_sink.dart';

/// How long startup waits for the backend before opening the app anyway.
const Duration backendInitTimeout = Duration(seconds: 15);

/// Starts the app for [flavor].
///
/// Every uncaught error (Flutter framework, `PlatformDispatcher`, zone) goes
/// to one [ErrorReporter]. Sending reports out of the device stays off until
/// consent (AD-17); the default reporter sends to Crashlytics on Android and
/// Sentry on web once enabled.
///
/// The backend ([backend], Firebase by default) is initialized for [target]
/// (by default from the `USE_EMULATOR` dart-define) before the first frame.
/// If that fails, the error is reported and the app still opens.
///
/// Sign-in goes through [auth], by default the Firebase adapter, created
/// after the backend is initialized. It reports unexpected sign-in failures to
/// the same [ErrorReporter] and sends its emails in the language the app is
/// shown in.
///
/// Consent is read and recorded through [consent], by default the Firestore
/// adapter, and usage statistics go through [analytics], by default Firebase
/// Analytics on Android and nothing on web; both are created after the
/// backend is initialized. Error reports and usage statistics are turned on
/// only once the user consents to them.
///
/// The user's language, light or dark and text size are read and saved
/// through [settings], by default the Firestore adapter (`users/{uid}`),
/// created after the backend is initialized; it reports refused saves to the
/// same [ErrorReporter].
///
/// Households are read and created through [households], by default the
/// Firestore adapter (the `createHousehold` Command), created after the
/// backend is initialized; it reports failed creations to the same
/// [ErrorReporter] with their error code only.
///
/// A household's members and invites are read, and invites made and
/// revoked, through [members], by default the Firestore adapter, created
/// after the backend is initialized; it reports failures to the same
/// [ErrorReporter] with their error code only.
///
/// Sign-out removes the data kept on the device through [localData], by
/// default the Firestore adapter (`terminate` then `clearPersistence`),
/// created after the backend is initialized; it reports a failure to the
/// same [ErrorReporter] and sign-out goes on.
///
/// On web ([isWeb], by default `kIsWeb`) the semantics tree is on from the
/// start, so screen readers find the app without Flutter's "Enable
/// accessibility" button.
///
/// The app's `ProviderScope` sits in an [AppRestartScope], which can drop
/// and build it again (on web, reload the page) to clear the Firestore
/// cache once a membership ended (AD-15).
///
/// S5 ("Thêm vào màn hình chính") uses `createHomeScreenHintService()`,
/// chosen when compiling (not by [isWeb]): in a browser it asks whether it
/// runs in a Safari tab on an iPhone; elsewhere S5 never shows.
///
/// Remote Config values (`min_app_version`, switches, plan limits) come from
/// [featureFlags], by default Firebase Remote Config on a real project and
/// the bundled defaults alone on the Emulator, created after the backend is
/// initialized; it reports start failures and unreadable values to the same
/// [ErrorReporter]. The app starts with the values activated at an earlier
/// start, never waiting for a fetch; S7 replaces the app while this build is
/// below `min_app_version`.
void bootstrap(
  Flavor flavor, {
  BackendTarget? target,
  BackendInitializer? backend,
  ErrorReporter? reporter,
  AuthService? auth,
  ConsentRepository? consent,
  AnalyticsService? analytics,
  UserSettingsRepository? settings,
  HouseholdRepository? households,
  HouseholdMembersRepository? members,
  LocalDataRepository? localData,
  FeatureFlags? featureFlags,
  bool isWeb = kIsWeb,
}) {
  final backendTarget = target ?? currentBackendTarget(flavor);
  final errorReporter =
      reporter ??
      ConsentGatedErrorReporter(sink: createPlatformErrorSink(flavor: flavor));
  final backendInitializer = backend ?? const FirebaseBackendInitializer();

  unawaited(
    runZonedGuarded(() async {
      WidgetsFlutterBinding.ensureInitialized();
      keepSemanticsOn(isWeb: isWeb);
      registerFontLicenses();
      installErrorHandlers(errorReporter);
      await initializeBackend(backendInitializer, backendTarget, errorReporter);
      runApp(
        AppRestartScope(
          isWeb: isWeb,
          overrides: [
            flavorProvider.overrideWithValue(flavor),
            backendTargetProvider.overrideWithValue(backendTarget),
            errorReporterProvider.overrideWithValue(errorReporter),
            authServiceProvider.overrideWithValue(
              auth ?? FirebaseAuthService(reporter: errorReporter),
            ),
            consentRepositoryProvider.overrideWithValue(
              consent ?? FirestoreConsentRepository(reporter: errorReporter),
            ),
            userSettingsRepositoryProvider.overrideWithValue(
              settings ??
                  FirestoreUserSettingsRepository(reporter: errorReporter),
            ),
            householdRepositoryProvider.overrideWithValue(
              households ??
                  FirestoreHouseholdRepository(reporter: errorReporter),
            ),
            membersRepositoryProvider.overrideWithValue(
              members ?? FirestoreMembersRepository(reporter: errorReporter),
            ),
            localDataRepositoryProvider.overrideWithValue(
              localData ??
                  FirestoreLocalDataRepository(reporter: errorReporter),
            ),
            featureFlagsProvider.overrideWithValue(
              featureFlags ??
                  (backendTarget.usesEmulator
                      ? const BundledFeatureFlags()
                      : FirebaseFeatureFlags(
                          reporter: errorReporter,
                          flavor: flavor,
                        )),
            ),
            homeScreenHintServiceProvider.overrideWithValue(
              createHomeScreenHintService(),
            ),
            analyticsServiceProvider.overrideWithValue(
              analytics ??
                  (kIsWeb
                      ? const NoopAnalyticsService()
                      : FirebaseAnalyticsService()),
            ),
          ],
          child: const OurMoneyApp(),
        ),
      );
    }, zoneErrorHandler(errorReporter)),
  );
}

/// Initializes [backend] for [target], reporting any error or a timeout to
/// [reporter] instead of throwing, so the app can still open.
Future<void> initializeBackend(
  BackendInitializer backend,
  BackendTarget target,
  ErrorReporter reporter, {
  Duration timeout = backendInitTimeout,
}) async {
  try {
    await backend.initialize(target).timeout(timeout);
  } on Object catch (error, stack) {
    await reporter.recordError(
      error,
      stack,
      reason: 'while initializing the backend',
    );
  }
}

/// Routes Flutter framework errors and `PlatformDispatcher` errors to
/// [reporter].
void installErrorHandlers(ErrorReporter reporter) {
  FlutterError.onError = flutterErrorHandler(reporter);
  PlatformDispatcher.instance.onError = platformErrorHandler(reporter);
}

/// Handler for [FlutterError.onError]: prints the error as Flutter does by
/// default, then reports it.
FlutterExceptionHandler flutterErrorHandler(ErrorReporter reporter) {
  return (details) {
    FlutterError.presentError(details);
    unawaited(
      reporter.recordError(
        details.exception,
        details.stack ?? StackTrace.empty,
        reason: details.context?.toDescription(),
      ),
    );
  };
}

/// Handler for [PlatformDispatcher.onError]. Returns `true` so the engine
/// treats the error as handled.
ErrorCallback platformErrorHandler(ErrorReporter reporter) {
  return (error, stack) {
    unawaited(reporter.recordError(error, stack, fatal: true));
    return true;
  };
}

/// Handler for errors that escape the root zone.
void Function(Object, StackTrace) zoneErrorHandler(ErrorReporter reporter) {
  return (error, stack) {
    unawaited(reporter.recordError(error, stack, fatal: true));
  };
}
