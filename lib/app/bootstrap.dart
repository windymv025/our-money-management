import 'dart:async';
import 'dart:ui' show ErrorCallback, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/app_restart_scope.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/licenses.dart';
import 'package:our_money/app/page_reload.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/web_semantics.dart';
import 'package:our_money/data/device/shared_preferences_ads_state_store.dart';
import 'package:our_money/data/device/shared_preferences_announcement_stores.dart';
import 'package:our_money/data/device/shared_preferences_app_lock_repository.dart';
import 'package:our_money/data/device/shared_preferences_collapsed_groups_repository.dart';
import 'package:our_money/data/device/shared_preferences_device_id_store.dart';
import 'package:our_money/data/device/shared_preferences_nutrition_seen_store.dart';
import 'package:our_money/data/device/shared_preferences_record_draft_repository.dart';
import 'package:our_money/data/device/shared_preferences_usage_marker_store.dart';
import 'package:our_money/data/firestore/firestore_account_repository.dart';
import 'package:our_money/data/firestore/firestore_ai_connections_repository.dart';
import 'package:our_money/data/firestore/firestore_consent_repository.dart';
import 'package:our_money/data/firestore/firestore_currency_rates_repository.dart';
import 'package:our_money/data/firestore/firestore_gold_type_repository.dart';
import 'package:our_money/data/firestore/firestore_household_repository.dart';
import 'package:our_money/data/firestore/firestore_household_settings_repository.dart';
import 'package:our_money/data/firestore/firestore_local_data_repository.dart';
import 'package:our_money/data/firestore/firestore_market_prices_repository.dart';
import 'package:our_money/data/firestore/firestore_members_repository.dart';
import 'package:our_money/data/firestore/firestore_note_suggestion_repository.dart';
import 'package:our_money/data/firestore/firestore_plan_entitlements_repository.dart';
import 'package:our_money/data/firestore/firestore_private_receiving_publisher.dart';
import 'package:our_money/data/firestore/firestore_proposal_repository.dart';
import 'package:our_money/data/firestore/firestore_reminder_settings_repository.dart';
import 'package:our_money/data/firestore/firestore_usage_marker_repository.dart';
import 'package:our_money/data/firestore/firestore_user_settings_repository.dart';
import 'package:our_money/data/firestore/functions_account_purger.dart';
import 'package:our_money/data/firestore/nutrition/firestore_nutrition_backend.dart';
import 'package:our_money/data/firestore/outbox/cache_epoch.dart';
import 'package:our_money/data/firestore/outbox/firestore_outbox_server.dart';
import 'package:our_money/data/firestore/outbox/ledger_outbox.dart';
import 'package:our_money/data/firestore/outbox/outbox_storage.dart';
import 'package:our_money/data/firestore/sync/firestore_ledger_backend.dart';
import 'package:our_money/data/firestore/sync/sync_marks.dart';
import 'package:our_money/domain/applock/app_lock_repository.dart';
import 'package:our_money/domain/consent/consent_repository.dart';
import 'package:our_money/domain/household/household_repository.dart';
import 'package:our_money/domain/household/household_settings_repository.dart';
import 'package:our_money/domain/household/members_repository.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/gold_type_repository.dart';
import 'package:our_money/domain/settings/user_settings_repository.dart';
import 'package:our_money/domain/sync/local_data_repository.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/presentation/announcements/announcement_controller.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart'
    show nutritionSeenStoreProvider;
import 'package:our_money/services/analytics_service.dart';
import 'package:our_money/services/announcement_messaging.dart';
import 'package:our_money/services/app_shortcuts.dart';
import 'package:our_money/services/auth_service.dart';
import 'package:our_money/services/backend_initializer.dart';
import 'package:our_money/services/backend_target.dart';
import 'package:our_money/services/biometric_authenticator.dart';
import 'package:our_money/services/connectivity_service.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/feature_flags.dart';
import 'package:our_money/services/impl/admin/functions_admin_api.dart';
import 'package:our_money/services/impl/ads/create_ads_service.dart';
import 'package:our_money/services/impl/ads/firestore_web_ads_check.dart';
import 'package:our_money/services/impl/attachment_storage/firebase_attachment_storage.dart';
import 'package:our_money/services/impl/biometric/biometric_authenticator.dart';
import 'package:our_money/services/impl/connectivity/connectivity_plus_service.dart';
import 'package:our_money/services/impl/consent_gated_error_reporter.dart';
import 'package:our_money/services/impl/device_lock/device_lock.dart';
import 'package:our_money/services/impl/firebase/firebase_analytics_service.dart';
import 'package:our_money/services/impl/firebase/firebase_auth_service.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart';
import 'package:our_money/services/impl/firebase/firebase_feature_flags.dart';
import 'package:our_money/services/impl/home_screen_hint/home_screen_hint_service.dart';
import 'package:our_money/services/impl/notifications/flutter_local_notification_plugin.dart';
import 'package:our_money/services/impl/notifications/local_reminder_scheduler.dart';
import 'package:our_money/services/impl/notifications/method_channel_quick_notification.dart';
import 'package:our_money/services/impl/platform_error_sink.dart';
import 'package:our_money/services/impl/push/firebase_announcement_messaging.dart';
import 'package:our_money/services/impl/push/functions_announcement_topic_command.dart';
import 'package:our_money/services/impl/push/web_reminder_scheduler.dart';
import 'package:our_money/services/impl/secure_window/method_channel_secure_window.dart';
import 'package:our_money/services/impl/shortcuts/quick_actions_app_shortcuts.dart';
import 'package:our_money/services/impl/widgets/method_channel_quick_record_surface.dart';
import 'package:our_money/services/quick_notification.dart';
import 'package:our_money/services/quick_record_surface.dart';
import 'package:our_money/services/reminder_scheduler.dart';
import 'package:our_money/services/secure_window.dart';

/// How long startup waits for the backend before opening the app anyway.
const Duration backendInitTimeout = Duration(seconds: 15);

/// The `--dart-define=WEB_PUSH_VAPID_KEY=…` value: the public Web Push key
/// of the Firebase project (Cloud Messaging settings). Without it the web
/// build has no bookkeeping reminder (Story 12.3).
const String _webPushVapidKey = String.fromEnvironment('WEB_PUSH_VAPID_KEY');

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
/// same [ErrorReporter] and sign-out goes on. Before the app runs,
/// `LocalDataRepository.clearLeftovers` removes what an earlier clearing
/// could not (on web, a cache another tab held); when it did, the page is
/// reloaded through [reload] (by default [reloadPage]) instead of running
/// the app, so the shared-computer choice can still pick a memory cache.
/// When that clearing fails again (another tab of the app still holds the
/// cache), the app runs on the instance it created, with the persistent
/// cache, and in that session the choice cannot switch to a memory cache.
///
/// The app lock (FR-2, Story 12.1) is kept by [appLock], by default
/// `shared_preferences`, and read before the first frame so a locked app
/// never shows its content; [biometrics] unlocks it, by default WebAuthn on
/// web and `local_auth` elsewhere.
///
/// The daily reminder (Story 12.2) is scheduled by [reminders], by default
/// local notifications on Android and none elsewhere. The Android widget
/// (Story 12.4) reads the store [quickRecord] writes, by default over the
/// channel to `MainActivity` on Android and none elsewhere.
///
/// Whether the device is online comes from [connectivity], by default the
/// `connectivity_plus` adapter, created before the app runs. The three
/// default Firestore repositories that call Commands get it too, so a
/// Command fails at once offline (AD-5).
///
/// On web ([isWeb], by default `kIsWeb`) the semantics tree is on from the
/// start, so screen readers find the app without Flutter's "Enable
/// accessibility" button.
///
/// The open household's ledger is read and written through [ledger], by
/// default the Firestore adapter (delta listeners, AD-21), created after the
/// backend is initialized; it reports unreadable documents and failed
/// listeners to the same [ErrorReporter]. Its sync marks are kept in
/// `shared_preferences`, in the same [SharedPreferencesSyncMarks] the
/// default [localData] clears with the cache. Background tasks lock with
/// `createDeviceLock()` (Web Locks on web).
///
/// The outbox of the ledger (AD-20), a [LedgerOutbox] in `shared_preferences`
/// on Firestore, keeps every batch of the default [ledger] writer until the
/// server answers (in memory only on a shared computer, where the
/// Firestore cache is in memory too), and is the app's
/// `PendingChangesRepository`: it counts
/// the changes waiting to sync. One [SharedPreferencesCacheEpoch] is moved
/// on by the default [localData] when it clears the cache and by the
/// default [ledger] sources when they find it lost. The outbox settles
/// under the same device lock, only while [connectivity] says online, and
/// reports to the same [ErrorReporter].
///
/// The app's `ProviderScope` sits in an [AppRestartScope], which can drop
/// and build it again (on web, reload the page) to clear the Firestore
/// cache once a membership ended (AD-15).
///
/// S5 ("Thêm vào màn hình chính") uses `createHomeScreenHintService()`,
/// chosen when compiling (not by [isWeb]): in a browser it asks whether it
/// runs in a Safari tab on an iPhone; elsewhere S5 never shows.
///
/// The announcements from OurMoney (Story 12.9) subscribe the Android device
/// to its topic through [announcements], by default `firebase_messaging` on
/// Android and none elsewhere; the web uses the `setAnnouncementTopic`
/// Command.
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
  HouseholdSettingsRepository? householdSettings,
  CurrencyRatesRepository? currencyRates,
  GoldTypeRepository? goldTypes,
  HouseholdMembersRepository? members,
  LocalDataRepository? localData,
  LedgerBackend? ledger,
  FeatureFlags? featureFlags,
  ConnectivityService? connectivity,
  AppLockRepository? appLock,
  BiometricAuthenticator? biometrics,
  ReminderScheduler? reminders,
  QuickRecordSurface? quickRecord,
  QuickNotification? quickNotification,
  AppShortcuts? shortcuts,
  AnnouncementMessaging? announcements,
  void Function() reload = reloadPage,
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
      final syncMarks = SharedPreferencesSyncMarks();
      final cacheEpoch = SharedPreferencesCacheEpoch();
      final localDataRepository =
          localData ??
          FirestoreLocalDataRepository(
            reporter: errorReporter,
            marks: syncMarks,
            epoch: cacheEpoch,
          );
      if (await clearLeftovers(localDataRepository)) {
        reload();
        return;
      }
      final connectivityService = connectivity ?? ConnectivityPlusService();
      final appLockRepository = appLock ?? SharedPreferencesAppLockRepository();
      final savedAppLock = await appLockRepository.read();
      final deviceLock = createDeviceLock();
      final outbox = LedgerOutbox(
        storage: SessionAwareOutboxStorage(
          SharedPreferencesOutboxStorage(reporter: errorReporter),
          keepOnDevice: firestoreKeepsDataOnDevice,
        ),
        epoch: cacheEpoch,
        server: FirestoreOutboxServer(),
        lock: deviceLock,
        reporter: errorReporter,
        isOnline: connectivityService.isOnline,
      );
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
            connectivityServiceProvider.overrideWithValue(connectivityService),
            attachmentStorageProvider.overrideWithValue(
              FirebaseAttachmentStorage(),
            ),
            consentRepositoryProvider.overrideWithValue(
              consent ??
                  FirestoreConsentRepository(
                    reporter: errorReporter,
                    connectivity: connectivityService,
                  ),
            ),
            userSettingsRepositoryProvider.overrideWithValue(
              settings ??
                  FirestoreUserSettingsRepository(reporter: errorReporter),
            ),
            noteSuggestionRepositoryProvider.overrideWithValue(
              FirestoreNoteSuggestionRepository(reporter: errorReporter),
            ),
            reminderSettingsRepositoryProvider.overrideWithValue(
              FirestoreReminderSettingsRepository(reporter: errorReporter),
            ),
            householdRepositoryProvider.overrideWithValue(
              households ??
                  FirestoreHouseholdRepository(
                    reporter: errorReporter,
                    connectivity: connectivityService,
                  ),
            ),
            householdSettingsRepositoryProvider.overrideWithValue(
              householdSettings ??
                  FirestoreHouseholdSettingsRepository(reporter: errorReporter),
            ),
            aiConnectionsRepositoryProvider.overrideWithValue(
              FirestoreAiConnectionsRepository(
                reporter: errorReporter,
                connectivity: connectivityService,
              ),
            ),
            planEntitlementsRepositoryProvider.overrideWithValue(
              FirestorePlanEntitlementsRepository(
                reporter: errorReporter,
                connectivity: connectivityService,
              ),
            ),
            proposalRepositoryProvider.overrideWithValue(
              FirestoreProposalRepository(reporter: errorReporter),
            ),
            currencyRatesRepositoryProvider.overrideWithValue(
              currencyRates ??
                  FirestoreCurrencyRatesRepository(reporter: errorReporter),
            ),
            goldTypeRepositoryProvider.overrideWithValue(
              goldTypes ?? FirestoreGoldTypeRepository(reporter: errorReporter),
            ),
            marketPricesRepositoryProvider.overrideWithValue(
              FirestoreMarketPricesRepository(),
            ),
            membersRepositoryProvider.overrideWithValue(
              members ??
                  FirestoreMembersRepository(
                    reporter: errorReporter,
                    connectivity: connectivityService,
                  ),
            ),
            accountRepositoryProvider.overrideWithValue(
              FirestoreAccountRepository(
                reporter: errorReporter,
                connectivity: connectivityService,
              ),
            ),
            localDataRepositoryProvider.overrideWithValue(localDataRepository),
            ledgerBackendProvider.overrideWithValue(
              ledger ??
                  FirestoreLedgerBackend(
                    marks: syncMarks,
                    reporter: errorReporter,
                    outbox: outbox,
                    epoch: cacheEpoch,
                  ),
            ),
            accountPrivatizerProvider.overrideWith((ref) {
              final scope = ref.watch(ledgerScopeProvider);
              return scope == null
                  ? null
                  : FunctionsAccountPrivatizer(
                      householdId: scope.householdId,
                      connectivity: connectivityService,
                    );
            }),
            accountPurgerProvider.overrideWith((ref) {
              final scope = ref.watch(ledgerScopeProvider);
              return scope == null
                  ? null
                  : FunctionsAccountPurger(
                      householdId: scope.householdId,
                      connectivity: connectivityService,
                    );
            }),
            nutritionBackendProvider.overrideWithValue(
              FirestoreNutritionBackend(
                marks: syncMarks,
                reporter: errorReporter,
                connectivity: connectivityService,
              ),
            ),
            nutritionSeenStoreProvider.overrideWithValue(
              SharedPreferencesNutritionSeenStore(),
            ),
            privateReceivingPublisherProvider.overrideWith((ref) {
              final scope = ref.watch(ledgerScopeProvider);
              return scope == null
                  ? null
                  : FirestorePrivateReceivingPublisher(
                      householdId: scope.householdId,
                      uid: scope.uid,
                      reporter: errorReporter,
                    );
            }),
            pendingChangesRepositoryProvider.overrideWithValue(outbox),
            syncIssuesRepositoryProvider.overrideWithValue(outbox),
            collapsedGroupsRepositoryProvider.overrideWithValue(
              SessionAwareCollapsedGroupsRepository(
                SharedPreferencesCollapsedGroupsRepository(),
                keepOnDevice: firestoreKeepsDataOnDevice,
              ),
            ),
            recordDraftRepositoryProvider.overrideWithValue(
              SessionAwareRecordDraftRepository(
                SharedPreferencesRecordDraftRepository(),
                keepOnDevice: firestoreKeepsDataOnDevice,
              ),
            ),
            deviceLockProvider.overrideWithValue(deviceLock),
            appLockRepositoryProvider.overrideWithValue(appLockRepository),
            initialAppLockProvider.overrideWithValue(savedAppLock),
            biometricAuthenticatorProvider.overrideWithValue(
              biometrics ?? createBiometricAuthenticator(),
            ),
            reminderSchedulerProvider.overrideWithValue(
              reminders ??
                  (kIsWeb
                      ? createWebReminderScheduler(vapidKey: _webPushVapidKey)
                      : !isWeb &&
                            defaultTargetPlatform == TargetPlatform.android
                      ? LocalReminderScheduler(FlutterLocalNotificationPlugin())
                      : const NoReminderScheduler()),
            ),
            quickRecordSurfaceProvider.overrideWithValue(
              quickRecord ??
                  (!isWeb && defaultTargetPlatform == TargetPlatform.android
                      ? MethodChannelQuickRecordSurface()
                      : const NoQuickRecordSurface()),
            ),
            appShortcutsProvider.overrideWithValue(
              shortcuts ??
                  (!isWeb && defaultTargetPlatform == TargetPlatform.android
                      ? QuickActionsAppShortcuts()
                      : const NoAppShortcuts()),
            ),
            quickNotificationProvider.overrideWithValue(
              quickNotification ??
                  (!isWeb && defaultTargetPlatform == TargetPlatform.android
                      ? const MethodChannelQuickNotification()
                      : const NoQuickNotification()),
            ),
            announcementMessagingProvider.overrideWithValue(
              announcements ??
                  (!isWeb && defaultTargetPlatform == TargetPlatform.android
                      ? FirebaseAnnouncementMessaging()
                      : const NoAnnouncementMessaging()),
            ),
            announcementTopicCommandProvider.overrideWithValue(
              isWeb
                  ? FunctionsAnnouncementTopicCommand()
                  : const NoAnnouncementTopicCommand(),
            ),
            dismissedAnnouncementStoreProvider.overrideWithValue(
              SharedPreferencesDismissedAnnouncementStore(),
            ),
            announcementPreferenceStoreProvider.overrideWithValue(
              SharedPreferencesAnnouncementPreferenceStore(),
            ),
            adminApiProvider.overrideWithValue(FunctionsAdminApi()),
            usageMarkerStoreProvider.overrideWithValue(
              SharedPreferencesUsageMarkerStore(),
            ),
            usageMarkerRepositoryProvider.overrideWithValue(
              FirestoreUsageMarkerRepository(),
            ),
            adsServiceProvider.overrideWithValue(
              createAdsService(useTestUnits: flavor == Flavor.dev),
            ),
            if (isWeb)
              webAdsCheckProvider.overrideWithValue(FirestoreWebAdsCheck()),
            adsStateStoreProvider.overrideWithValue(
              SharedPreferencesAdsStateStore(),
            ),
            deviceIdStoreProvider.overrideWithValue(
              SharedPreferencesDeviceIdStore(),
            ),
            secureWindowProvider.overrideWithValue(
              isWeb
                  ? const NoSecureWindow()
                  : const MethodChannelSecureWindow(),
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

/// Runs [LocalDataRepository.clearLeftovers] of [localData]; `false` when
/// it throws (it never does by contract), so the app still opens.
Future<bool> clearLeftovers(LocalDataRepository localData) async {
  try {
    return await localData.clearLeftovers();
  } on Object {
    return false;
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
