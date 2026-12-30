import 'dart:async';
import 'dart:ui' show ErrorCallback, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart' show SemanticsBinding;
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/bootstrap.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/licenses.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/web_semantics.dart';
import 'package:our_money/data/device/shared_preferences_collapsed_groups_repository.dart';
import 'package:our_money/data/device/shared_preferences_record_draft_repository.dart';
import 'package:our_money/data/firestore/firestore_consent_repository.dart';
import 'package:our_money/data/firestore/firestore_household_repository.dart';
import 'package:our_money/data/firestore/firestore_household_settings_repository.dart';
import 'package:our_money/data/firestore/firestore_local_data_repository.dart';
import 'package:our_money/data/firestore/firestore_members_repository.dart';
import 'package:our_money/data/firestore/firestore_note_suggestion_repository.dart';
import 'package:our_money/data/firestore/firestore_private_receiving_publisher.dart';
import 'package:our_money/data/firestore/firestore_user_settings_repository.dart';
import 'package:our_money/data/firestore/outbox/ledger_outbox.dart';
import 'package:our_money/data/firestore/outbox/outbox_storage.dart';
import 'package:our_money/data/firestore/sync/firestore_ledger_backend.dart';
import 'package:our_money/data/memory/memory_app_lock_repository.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/sync/background_tasks.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/applock/app_lock_controller.dart';
import 'package:our_money/presentation/auth/sign_in_screen.dart';
import 'package:our_money/presentation/shell/app_shell.dart';
import 'package:our_money/presentation/update/update_required_screen.dart';
import 'package:our_money/services/backend_initializer.dart';
import 'package:our_money/services/backend_target.dart';
import 'package:our_money/services/feature_flags.dart';
import 'package:our_money/services/home_screen_hint_service.dart';
import 'package:our_money/services/impl/connectivity/connectivity_plus_service.dart';
import 'package:our_money/services/impl/consent_gated_error_reporter.dart';
import 'package:our_money/services/impl/firebase/firebase_analytics_service.dart';
import 'package:our_money/services/impl/firebase/firebase_auth_service.dart';
import 'package:our_money/services/impl/firebase/firebase_feature_flags.dart';
import 'package:our_money/services/impl/push/device_push_service.dart';
import 'package:our_money/services/impl/secure_window/method_channel_secure_window.dart';

import '../support/auth_harness.dart' show setDeviceLocales;
import '../support/fake_analytics_service.dart';
import '../support/fake_app_lock.dart';
import '../support/fake_auth_service.dart';
import '../support/fake_connectivity_service.dart';
import '../support/fake_consent_repository.dart';
import '../support/fake_error_reporter.dart';
import '../support/fake_feature_flags.dart';
import '../support/fake_household_repository.dart';
import '../support/fake_local_data_repository.dart';
import '../support/fake_members_repository.dart';
import '../support/fake_user_settings_repository.dart';

FlutterErrorDetails _details(Object error) => FlutterErrorDetails(
  exception: error,
  stack: StackTrace.current,
  library: 'bootstrap_test',
  context: ErrorDescription('while testing'),
);

class _FakeBackend implements BackendInitializer {
  new({this.error, this.hang = false, this.log});

  final Error? error;
  final bool hang;
  final List<BackendTarget> targets = [];

  /// A list shared with other fakes, to check the order of calls.
  final List<String>? log;

  @override
  Future<void> initialize(BackendTarget target) {
    targets.add(target);
    log?.add('initialize');
    if (hang) return Completer<void>().future;
    final failure = error;
    if (failure != null) return Future.error(failure);
    return Future.value();
  }
}

/// A memory ledger backend that records the scope of every source made.
final class _RecordingLedgerBackend implements LedgerBackend {
  final MemoryLedgerBackend _inner = MemoryLedgerBackend(MemoryLedgerServer());
  final List<LedgerScope> sources = [];

  @override
  LedgerSource source(LedgerScope scope) {
    sources.add(scope);
    return _inner.source(scope);
  }

  @override
  LedgerWriter writer(LedgerScope scope, AccountLookup accounts) =>
      _inner.writer(scope, accounts);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FlutterExceptionHandler? originalFlutterOnError;
  late ErrorCallback? originalPlatformOnError;

  setUp(() {
    originalFlutterOnError = FlutterError.onError;
    originalPlatformOnError = PlatformDispatcher.instance.onError;
  });

  tearDown(() {
    FlutterError.onError = originalFlutterOnError;
    PlatformDispatcher.instance.onError = originalPlatformOnError;
  });

  testWidgets('bootstrap wires the error handlers and the providers', (
    tester,
  ) async {
    final reporter = RecordingErrorReporter();
    final backend = _FakeBackend();
    const target = BackendTarget.emulator(emulatorHost: 'localhost');
    // Restored inside the test: the test binding checks FlutterError.onError
    // before tearDown runs.
    final flutterOnError = FlutterError.onError;
    final platformOnError = PlatformDispatcher.instance.onError;
    try {
      final consent = FakeConsentRepository.accepted();
      final analytics = FakeAnalyticsService();
      final settings = FakeUserSettingsRepository();
      final localData = FakeLocalDataRepository();
      final households = FakeHouseholdRepository.owner();
      final members = FakeMembersRepository();
      final connectivity = FakeConnectivityService();
      final reloads = FakePageReloader();
      final ledger = _RecordingLedgerBackend();
      bootstrap(
        Flavor.dev,
        target: target,
        backend: backend,
        reporter: reporter,
        auth: FakeAuthService.signedIn(),
        households: households,
        members: members,
        consent: consent,
        analytics: analytics,
        settings: settings,
        localData: localData,
        ledger: ledger,
        connectivity: connectivity,
        reload: reloads.call,
      );
      await tester.pumpAndSettle();

      // The root widget alone started the sync of the household shown,
      // before this test read any ledger provider.
      expect(ledger.sources, [
        const LedgerScope(
          householdId: testHouseholdId,
          uid: 'test-uid',
          membershipId: 'm-$testHouseholdId',
        ),
      ]);

      // Nothing was left to clear: the app runs, without a reload.
      expect(localData.leftoverClears, 1);
      expect(reloads.reloads, 0);

      expect(backend.targets, [target]);
      expect(reporter.recorded, isEmpty);
      expect(find.byType(AppShell), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AppShell)),
      );
      expect(container.read(flavorProvider), Flavor.dev);
      expect(container.read(backendTargetProvider), target);
      expect(container.read(errorReporterProvider), same(reporter));
      expect(container.read(consentRepositoryProvider), same(consent));
      expect(container.read(analyticsServiceProvider), same(analytics));
      expect(container.read(userSettingsRepositoryProvider), same(settings));
      expect(container.read(localDataRepositoryProvider), same(localData));
      expect(container.read(householdRepositoryProvider), same(households));
      // Household settings (S23) write through the Firestore adapter.
      expect(
        container.read(householdSettingsRepositoryProvider),
        isA<FirestoreHouseholdSettingsRepository>(),
      );
      expect(container.read(membersRepositoryProvider), same(members));
      expect(container.read(connectivityServiceProvider), same(connectivity));
      // One ledger store for the household shown, on the backend given.
      expect(container.read(ledgerBackendProvider), same(ledger));
      expect(container.read(ledgerStoreProvider), isNotNull);
      expect(ledger.sources, hasLength(1));
      // Story 6.1: the receiving fields of the member of the open ledger.
      final publisher = container.read(privateReceivingPublisherProvider)!;
      expect(publisher, isA<FirestorePrivateReceivingPublisher>());
      publisher as FirestorePrivateReceivingPublisher;
      expect(publisher.householdId, testHouseholdId);
      expect(publisher.uid, 'test-uid');
      expect(publisher.reporter, same(reporter));
      expect(container.read(deviceLockProvider), isA<InProcessDeviceLock>());
      // On the Emulator, Remote Config is never read: the bundled defaults.
      expect(container.read(featureFlagsProvider), isA<BundledFeatureFlags>());
      addTearDown(LicenseRegistry.reset);
      final licenses = await tester.runAsync(
        () => LicenseRegistry.licenses.toList(),
      );
      expect(
        licenses!.expand((entry) => entry.packages),
        contains(fontLicensePackage),
      );

      final flutterError = StateError('flutter');
      FlutterError.onError!(_details(flutterError));
      final platformError = StateError('platform');
      final handled = PlatformDispatcher.instance.onError!(
        platformError,
        StackTrace.current,
      );

      expect(handled, isTrue);
      expect(
        reporter.recorded.map((r) => r.error),
        containsAll(<Object>[flutterError, platformError]),
      );
    } finally {
      FlutterError.onError = flutterOnError;
      PlatformDispatcher.instance.onError = platformOnError;
    }
  });

  testWidgets('bootstrap reads the saved app lock before the first frame', (
    tester,
  ) async {
    final flutterOnError = FlutterError.onError;
    final platformOnError = PlatformDispatcher.instance.onError;
    try {
      bootstrap(
        Flavor.dev,
        target: const BackendTarget.emulator(emulatorHost: 'localhost'),
        backend: _FakeBackend(),
        reporter: RecordingErrorReporter(),
        auth: FakeAuthService.signedIn(),
        households: FakeHouseholdRepository.owner(),
        members: FakeMembersRepository(),
        consent: FakeConsentRepository.accepted(),
        analytics: FakeAnalyticsService(),
        settings: FakeUserSettingsRepository(),
        localData: FakeLocalDataRepository(),
        ledger: MemoryLedgerBackend(MemoryLedgerServer()),
        appLock: MemoryAppLockRepository(lockedConfig()),
        biometrics: FakeBiometricAuthenticator(),
        isWeb: false,
      );
      await tester.pumpAndSettle();

      // The app starts locked: S6 covers it and shows no financial screen.
      expect(find.byKey(const ValueKey('lock-screen')), findsOneWidget);
      expect(find.byType(AppShell), findsNothing);
      final container = ProviderScope.containerOf(
        tester.element(find.byKey(const ValueKey('lock-screen'))),
      );
      expect(container.read(appLockControllerProvider).locked, isTrue);
      // Off the web the Android window is protected.
      expect(
        container.read(secureWindowProvider),
        isA<MethodChannelSecureWindow>(),
      );
    } finally {
      FlutterError.onError = flutterOnError;
      PlatformDispatcher.instance.onError = platformOnError;
    }
  });

  testWidgets('bootstrap puts the app in an AppRestartScope: a restart '
      'clears while stopped and builds a new container', (tester) async {
    final flutterOnError = FlutterError.onError;
    final platformOnError = PlatformDispatcher.instance.onError;
    try {
      final localData = FakeLocalDataRepository();
      bootstrap(
        Flavor.dev,
        target: const BackendTarget.emulator(emulatorHost: 'localhost'),
        backend: _FakeBackend(),
        reporter: RecordingErrorReporter(),
        auth: FakeAuthService.signedIn(),
        households: FakeHouseholdRepository.owner(),
        members: FakeMembersRepository(),
        consent: FakeConsentRepository.accepted(),
        analytics: FakeAnalyticsService(),
        settings: FakeUserSettingsRepository(),
        localData: localData,
        ledger: MemoryLedgerBackend(MemoryLedgerServer()),
        isWeb: false,
      );
      await tester.pumpAndSettle();
      final before = ProviderScope.containerOf(
        tester.element(find.byType(AppShell)),
      );

      final restart = before.read(appRestarterProvider)(localData.clear);
      await tester.pump();
      await tester.pump();
      await restart;
      await tester.pumpAndSettle();

      expect(localData.clears, 1);
      expect(find.byType(AppShell), findsOneWidget);
      final after = ProviderScope.containerOf(
        tester.element(find.byType(AppShell)),
      );
      expect(after, isNot(same(before)));
      expect(after.read(localDataRepositoryProvider), same(localData));
    } finally {
      FlutterError.onError = flutterOnError;
      PlatformDispatcher.instance.onError = platformOnError;
    }
  });

  testWidgets('when leftovers of an earlier clearing were just removed, '
      'bootstrap reloads the page instead of running the app', (tester) async {
    final flutterOnError = FlutterError.onError;
    final platformOnError = PlatformDispatcher.instance.onError;
    try {
      final log = <String>[];
      final localData = FakeLocalDataRepository(log: log)..leftovers = true;
      final reloads = FakePageReloader(log: log);
      final backend = _FakeBackend(log: log);
      bootstrap(
        Flavor.dev,
        target: const BackendTarget.emulator(emulatorHost: 'localhost'),
        backend: backend,
        reporter: RecordingErrorReporter(),
        auth: FakeAuthService.signedIn(),
        households: FakeHouseholdRepository.owner(),
        consent: FakeConsentRepository.accepted(),
        analytics: FakeAnalyticsService(),
        localData: localData,
        ledger: MemoryLedgerBackend(MemoryLedgerServer()),
        connectivity: FakeConnectivityService(),
        reload: reloads.call,
        isWeb: true,
      );
      await tester.pumpAndSettle();

      // After the backend started (the settings are set), before any read.
      expect(backend.targets, hasLength(1));
      expect(log, ['initialize', 'clearLeftovers', 'reload']);
      expect(find.byType(AppShell), findsNothing);
      expect(find.byType(ProviderScope), findsNothing);
    } finally {
      releaseSemanticsForTest();
      FlutterError.onError = flutterOnError;
      PlatformDispatcher.instance.onError = platformOnError;
    }
  });

  testWidgets('without auth, bootstrap installs the Firebase adapter with '
      'its reporter and the app language', (tester) async {
    final reporter = RecordingErrorReporter();
    final flutterOnError = FlutterError.onError;
    final platformOnError = PlatformDispatcher.instance.onError;
    try {
      // An English device: S1 in English, and the Auth emails follow it
      // (not the Vietnamese default of the adapter).
      setDeviceLocales(tester, const [Locale('en', 'US')]);
      // No Firebase app exists in widget tests: the adapter sees `no-app`,
      // so nobody is signed in and S1 shows.
      bootstrap(
        Flavor.dev,
        target: const BackendTarget.emulator(emulatorHost: 'localhost'),
        backend: _FakeBackend(),
        reporter: reporter,
      );
      await tester.pumpAndSettle();

      expect(find.byType(SignInScreen), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SignInScreen)),
      );
      final auth = container.read(authServiceProvider);
      expect(auth, isA<FirebaseAuthService>());
      auth as FirebaseAuthService;
      expect(auth.reporter, same(reporter));
      expect(auth.languageCode, 'en');
      final settings = container.read(userSettingsRepositoryProvider);
      expect(settings, isA<FirestoreUserSettingsRepository>());
      settings as FirestoreUserSettingsRepository;
      expect(settings.reporter, same(reporter));
      final consent = container.read(consentRepositoryProvider);
      expect(consent, isA<FirestoreConsentRepository>());
      consent as FirestoreConsentRepository;
      expect(consent.reporter, same(reporter));
      expect(consent.isWeb, kIsWeb);
      final localData = container.read(localDataRepositoryProvider);
      expect(localData, isA<FirestoreLocalDataRepository>());
      localData as FirestoreLocalDataRepository;
      expect(localData.reporter, same(reporter));
      // The note suggestions are kept in `users/{uid}/note_suggestions`
      // (Story 3.15).
      final noteSuggestions = container.read(noteSuggestionRepositoryProvider);
      expect(noteSuggestions, isA<FirestoreNoteSuggestionRepository>());
      noteSuggestions as FirestoreNoteSuggestionRepository;
      expect(noteSuggestions.reporter, same(reporter));
      // Nobody signed in, so no ledger scope: nothing to publish to.
      expect(container.read(privateReceivingPublisherProvider), isNull);
      // The ledger syncs on Firestore, its marks cleared with the cache.
      final ledger = container.read(ledgerBackendProvider)!;
      expect(ledger, isA<FirestoreLedgerBackend>());
      ledger as FirestoreLedgerBackend;
      expect(ledger.reporter, same(reporter));
      expect(ledger.marks, isNotNull);
      expect(ledger.marks, same(localData.marks));
      // One cache epoch, moved on by the local data and the sources, and
      // one outbox: the writers' and the pending-change count's.
      expect(ledger.epoch, isNotNull);
      expect(ledger.epoch, same(localData.epoch));
      final outbox = container.read(pendingChangesRepositoryProvider);
      expect(outbox, isA<LedgerOutbox>());
      expect(ledger.outbox, same(outbox));
      // The same outbox keeps the refused changes (Story 3.12).
      expect(container.read(syncIssuesRepositoryProvider), same(outbox));
      // Kept in memory only on a shared computer (AD-15).
      expect(
        (outbox as LedgerOutbox).storage,
        isA<SessionAwareOutboxStorage>(),
      );
      // It settles under the app's device lock, only while online.
      expect(outbox.lock, same(container.read(deviceLockProvider)));
      expect(
        outbox.isOnline,
        container.read(connectivityServiceProvider).isOnline,
      );
      // The collapsed account groups stay on this device, in memory only
      // on a shared computer (Story 3.4).
      expect(
        container.read(collapsedGroupsRepositoryProvider),
        isA<SessionAwareCollapsedGroupsRepository>(),
      );
      expect(
        container.read(recordDraftRepositoryProvider),
        isA<SessionAwareRecordDraftRepository>(),
      );
      final households = container.read(householdRepositoryProvider);
      expect(households, isA<FirestoreHouseholdRepository>());
      households as FirestoreHouseholdRepository;
      expect(households.reporter, same(reporter));
      expect(households.isWeb, kIsWeb);
      final members = container.read(membersRepositoryProvider);
      expect(members, isA<FirestoreMembersRepository>());
      members as FirestoreMembersRepository;
      expect(members.reporter, same(reporter));
      // One connectivity adapter, which the Command adapters check too.
      final connectivity = container.read(connectivityServiceProvider);
      expect(connectivity, isA<ConnectivityPlusService>());
      expect(households.connectivity, same(connectivity));
      expect(members.connectivity, same(connectivity));
      expect(consent.connectivity, same(connectivity));
      // S5 never shows outside the web.
      expect(
        container.read(homeScreenHintServiceProvider),
        isA<NoHomeScreenHintService>(),
      );
      // Sign-out removes the Web Push token of the reminder, if any.
      expect(container.read(pushServiceProvider), isA<DevicePushService>());
      // Tests run on the VM, as Android does; web gets the no-op service.
      expect(
        container.read(analyticsServiceProvider),
        kIsWeb ? isA<NoopAnalyticsService>() : isA<FirebaseAnalyticsService>(),
      );
      // Nobody is signed in, so nothing turned collection on.
      expect(reporter.isCollectionEnabled, isFalse);

      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      await tester.tap(find.text(l10n.authContinueWithGoogle));
      await tester.pumpAndSettle();

      expect(reporter.recorded.map((r) => '${r.error}'), [
        'SignInFailedError(google, no-app)',
      ]);
    } finally {
      FlutterError.onError = flutterOnError;
      PlatformDispatcher.instance.onError = platformOnError;
    }
  });

  testWidgets('when the backend fails to start, the error is reported and '
      'the app still opens', (tester) async {
    final reporter = RecordingErrorReporter();
    final failure = StateError('no network');
    final flutterOnError = FlutterError.onError;
    final platformOnError = PlatformDispatcher.instance.onError;
    try {
      bootstrap(
        Flavor.prod,
        target: const BackendTarget.project(Flavor.prod),
        backend: _FakeBackend(error: failure),
        reporter: reporter,
        auth: FakeAuthService.signedIn(),
        households: FakeHouseholdRepository.owner(),
        consent: FakeConsentRepository.accepted(),
        analytics: FakeAnalyticsService(),
        featureFlags: const BundledFeatureFlags(),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppShell), findsOneWidget);
      expect(reporter.recorded.single.error, same(failure));
      expect(reporter.recorded.single.fatal, isFalse);
    } finally {
      FlutterError.onError = flutterOnError;
      PlatformDispatcher.instance.onError = platformOnError;
    }
  });

  testWidgets('on a real project, bootstrap reads Remote Config through the '
      'Firebase adapter without waiting for it', (tester) async {
    final reporter = RecordingErrorReporter();
    final flutterOnError = FlutterError.onError;
    final platformOnError = PlatformDispatcher.instance.onError;
    try {
      bootstrap(
        Flavor.prod,
        target: const BackendTarget.project(Flavor.prod),
        backend: _FakeBackend(),
        reporter: reporter,
        auth: FakeAuthService.signedIn(),
        households: FakeHouseholdRepository.owner(),
        consent: FakeConsentRepository.accepted(),
        analytics: FakeAnalyticsService(),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppShell), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AppShell)),
      );
      final flags = container.read(featureFlagsProvider);
      expect(flags, isA<FirebaseFeatureFlags>());
      flags as FirebaseFeatureFlags;
      expect(flags.reporter, same(reporter));
      expect(flags.flavor, Flavor.prod);
      // No Firebase app exists in widget tests: the start failure is
      // reported and the app runs on the bundled defaults.
      expect(reporter.recorded.map((r) => r.reason), [
        remoteConfigFailedReason,
      ]);
      expect(
        container.read(currentFeatureFlagsProvider),
        FeatureFlagValues.defaults,
      );
    } finally {
      FlutterError.onError = flutterOnError;
      PlatformDispatcher.instance.onError = platformOnError;
    }
  });

  testWidgets('bootstrap uses the FeatureFlags it is given, and S7 replaces '
      'the app when this build is too old', (tester) async {
    final flutterOnError = FlutterError.onError;
    final platformOnError = PlatformDispatcher.instance.onError;
    try {
      final flags = FakeFeatureFlags.withMinVersion('99.0.0');
      bootstrap(
        Flavor.dev,
        target: const BackendTarget.emulator(emulatorHost: 'localhost'),
        backend: _FakeBackend(),
        reporter: RecordingErrorReporter(),
        auth: FakeAuthService.signedIn(),
        households: FakeHouseholdRepository.owner(),
        consent: FakeConsentRepository.accepted(),
        analytics: FakeAnalyticsService(),
        featureFlags: flags,
      );
      await tester.pumpAndSettle();

      expect(find.byType(UpdateRequiredScreen), findsOneWidget);
      expect(find.byType(AppShell), findsNothing);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(UpdateRequiredScreen)),
      );
      expect(container.read(featureFlagsProvider), same(flags));
    } finally {
      FlutterError.onError = flutterOnError;
      PlatformDispatcher.instance.onError = platformOnError;
    }
  });

  for (final isWeb in [true, false]) {
    testWidgets(
      isWeb
          ? 'on web on a computer, bootstrap turns the semantics tree on at '
                'start'
          : 'outside the web, bootstrap leaves semantics to the platform',
      (tester) async {
        final flutterOnError = FlutterError.onError;
        final platformOnError = PlatformDispatcher.instance.onError;
        try {
          expect(SemanticsBinding.instance.semanticsEnabled, isFalse);
          debugDefaultTargetPlatformOverride = TargetPlatform.windows;

          bootstrap(
            Flavor.dev,
            target: const BackendTarget.emulator(emulatorHost: 'localhost'),
            backend: _FakeBackend(),
            reporter: RecordingErrorReporter(),
            auth: FakeAuthService.signedIn(),
            households: FakeHouseholdRepository.owner(),
            consent: FakeConsentRepository.accepted(),
            analytics: FakeAnalyticsService(),
            isWeb: isWeb,
          );
          await tester.pumpAndSettle();

          expect(find.byType(AppShell), findsOneWidget);
          expect(SemanticsBinding.instance.semanticsEnabled, isWeb);
        } finally {
          debugDefaultTargetPlatformOverride = null;
          // Before the end-of-test check for open semantics handles.
          releaseSemanticsForTest();
          FlutterError.onError = flutterOnError;
          PlatformDispatcher.instance.onError = platformOnError;
        }
      },
      // The test binding turns semantics on by default.
      semanticsEnabled: false,
    );
  }

  group('initializeBackend', () {
    test('initializes the backend for the target', () async {
      final backend = _FakeBackend();
      final reporter = RecordingErrorReporter();

      await initializeBackend(
        backend,
        const BackendTarget.project(Flavor.dev),
        reporter,
      );

      expect(backend.targets, [const BackendTarget.project(Flavor.dev)]);
      expect(reporter.recorded, isEmpty);
    });

    test('reports an error instead of throwing', () async {
      final reporter = RecordingErrorReporter();
      final failure = UnsupportedError('bad config');

      await expectLater(
        initializeBackend(
          _FakeBackend(error: failure),
          const BackendTarget.project(Flavor.dev),
          reporter,
        ),
        completes,
      );

      expect(reporter.recorded.single.error, same(failure));
    });

    test('reports a timeout when the backend never answers', () async {
      final reporter = RecordingErrorReporter();

      await initializeBackend(
        _FakeBackend(hang: true),
        const BackendTarget.project(Flavor.dev),
        reporter,
        timeout: const Duration(milliseconds: 10),
      );

      expect(reporter.recorded.single.error, isA<TimeoutException>());
    });
  });

  group('installErrorHandlers', () {
    test('routes Flutter framework errors to the reporter', () {
      final reporter = RecordingErrorReporter();
      installErrorHandlers(reporter);
      final error = StateError('build failed');

      FlutterError.onError!(_details(error));

      expect(reporter.recorded.single.error, same(error));
      expect(reporter.recorded.single.fatal, isFalse);
      expect(reporter.recorded.single.reason, contains('while testing'));
    });

    test('routes PlatformDispatcher errors to the reporter as handled', () {
      final reporter = RecordingErrorReporter();
      installErrorHandlers(reporter);
      final error = StateError('platform');

      final handled = PlatformDispatcher.instance.onError!(
        error,
        StackTrace.current,
      );

      expect(handled, isTrue);
      expect(reporter.recorded.single.error, same(error));
      expect(reporter.recorded.single.fatal, isTrue);
    });
  });

  test('zoneErrorHandler reports uncaught zone errors', () async {
    final reporter = RecordingErrorReporter();
    final done = Completer<void>();

    runZonedGuarded(() {
      scheduleMicrotask(() => throw StateError('zone'));
      scheduleMicrotask(done.complete);
    }, zoneErrorHandler(reporter));
    await done.future;

    expect(reporter.recorded.single.error, isA<StateError>());
    expect(reporter.recorded.single.fatal, isTrue);
  });

  test('before consent, errors from all three sources stay on the device '
      'and the app keeps running', () async {
    final sink = RecordingErrorSink();
    final local = <Object>[];
    final reporter = ConsentGatedErrorReporter(
      sink: sink,
      localLog: (error, stack, {required fatal}) => local.add(error),
    );
    installErrorHandlers(reporter);

    FlutterError.onError!(_details(StateError('flutter')));
    PlatformDispatcher.instance.onError!(
      StateError('platform'),
      StackTrace.current,
    );
    final done = Completer<void>();
    runZonedGuarded(() {
      scheduleMicrotask(() => throw StateError('zone'));
      scheduleMicrotask(done.complete);
    }, zoneErrorHandler(reporter));
    await done.future;
    await pumpEventQueue();

    expect(local, hasLength(3));
    expect(sink.sent, isEmpty);
  });
}
