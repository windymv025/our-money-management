import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/applock/app_lock.dart';
import 'package:our_money/domain/applock/app_lock_repository.dart';
import 'package:our_money/domain/auth/account_repository.dart';
import 'package:our_money/domain/consent/consent_repository.dart';
import 'package:our_money/domain/household/household_repository.dart';
import 'package:our_money/domain/household/members_repository.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/reminders/reminder_settings_repository.dart';
import 'package:our_money/domain/settings/user_settings_repository.dart';
import 'package:our_money/domain/sync/local_data_repository.dart';
import 'package:our_money/domain/sync/pending_changes_repository.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/domain/transactions/record_draft.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/services/analytics_service.dart';
import 'package:our_money/services/app_shortcuts.dart';
import 'package:our_money/services/auth_service.dart';
import 'package:our_money/services/biometric_authenticator.dart';
import 'package:our_money/services/connectivity_service.dart';
import 'package:our_money/services/feature_flags.dart';
import 'package:our_money/services/file_sharer.dart';
import 'package:our_money/services/home_screen_hint_service.dart';
import 'package:our_money/services/push_service.dart';
import 'package:our_money/services/quick_notification.dart';
import 'package:our_money/services/quick_record_surface.dart';
import 'package:our_money/services/reminder_scheduler.dart';
import 'package:our_money/services/secure_window.dart';

import 'fake_auth_service.dart';
import 'fake_error_reporter.dart';
import 'long_text_localizations.dart';
import 'theme_harness.dart';

/// Sets the device languages to [locales] for the rest of the test.
void setDeviceLocales(WidgetTester tester, List<Locale> locales) {
  tester.platformDispatcher.localesTestValue = locales;
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
}

/// Pumps [OurMoneyApp] with [auth] (by default signed out), [consent] (by
/// default a user who consented), [settings] (by default settings that
/// follow the device) and [households] (by default the owner of one
/// household; its members and invites in [members], sharing through
/// [sharer], exported files handed to [fileSharer]) on a view of [size]
/// and a device in [locale], opening [location] like a deep link, and lets
/// it settle. The sign-out ports
/// ([localData], [pendingChanges], [push], [pageReloader]) and
/// [homeScreenHint] (S5 never shows) default as in [appWithAuth], and so do
/// the S7 ports ([featureFlags], [runningVersion], [appUpdateLauncher],
/// [flavor]), and so do [connectivity] (always online), [ledger] and
/// [account] (the user's own account, without the tombstone) and
/// [withInviteOrigin] (the web origin of invite links and of the default
/// privacy policy).
///
/// With [longText], every string is 40% longer ([LongTextLocalizations]).
/// Returns the app's [GoRouter].
Future<GoRouter> pumpAuthApp(
  WidgetTester tester, {
  AuthService? auth,
  AccountRepository? account,
  RecordingErrorReporter? reporter,
  ConsentRepository? consent,
  AnalyticsService? analytics,
  UserSettingsRepository? settings,
  HouseholdRepository? households,
  HouseholdMembersRepository? members,
  TextSharer? sharer,
  FileSharer? fileSharer,
  LocalDataRepository? localData,
  PendingChangesRepository? pendingChanges,
  SyncIssuesRepository? syncIssues,
  PushService? push,
  PageReloader? pageReloader,
  LinkOpener? linkOpener,
  HomeScreenHintService? homeScreenHint,
  FeatureFlags? featureFlags,
  AppVersion? runningVersion,
  AppUpdateLauncher? appUpdateLauncher,
  ConnectivityService? connectivity,
  LedgerBackend? ledger,
  RecordDraftRepository? recordDrafts,
  AppLockConfig? appLock,
  BiometricAuthenticator? biometrics,
  SecureWindow? secureWindow,
  AppLockRepository? appLockRepository,
  ReminderScheduler? reminders,
  QuickRecordSurface? quickRecord,
  QuickNotification? quickNotification,
  AppShortcuts? shortcuts,
  ReminderSettingsRepository? reminderSettings,
  Flavor flavor = Flavor.dev,
  bool isWeb = false,
  bool withInviteOrigin = true,
  List<Override> overrides = const [],
  String? location,
  Locale locale = fallbackLocale,
  Size size = const Size(360, 800),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool longText = false,
  bool settle = true,
}) async {
  setUpTestView(
    tester,
    size: size,
    textScale: textScale,
    brightness: brightness,
    locales: [locale],
  );
  if (location != null) {
    tester.platformDispatcher.defaultRouteNameTestValue = location;
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  }
  await tester.pumpWidget(
    appWithAuth(
      auth ?? FakeAuthService.signedOut(),
      account: account,
      reporter: reporter,
      consent: consent,
      analytics: analytics,
      settings: settings,
      households: households,
      members: members,
      sharer: sharer,
      fileSharer: fileSharer,
      localData: localData,
      pendingChanges: pendingChanges,
      syncIssues: syncIssues,
      push: push,
      pageReloader: pageReloader,
      linkOpener: linkOpener,
      homeScreenHint: homeScreenHint,
      featureFlags: featureFlags,
      runningVersion: runningVersion,
      appUpdateLauncher: appUpdateLauncher,
      connectivity: connectivity,
      ledger: ledger,
      recordDrafts: recordDrafts,
      appLock: appLock,
      biometrics: biometrics,
      secureWindow: secureWindow,
      appLockRepository: appLockRepository,
      reminders: reminders,
      quickRecord: quickRecord,
      quickNotification: quickNotification,
      shortcuts: shortcuts,
      reminderSettings: reminderSettings,
      flavor: flavor,
      isWeb: isWeb,
      withInviteOrigin: withInviteOrigin,
      overrides: overrides,
      child: longText
          ? const OurMoneyApp(
              localizationsDelegates: LongTextLocalizations.delegates,
            )
          : const OurMoneyApp(),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return routerOf(tester);
}

/// The app's [GoRouter], also while S7 hides the navigator.
GoRouter routerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(OurMoneyApp)))
        .read(routerProvider);

/// The current path of the app's router.
String pathOf(WidgetTester tester) => routerOf(tester).state.uri.path;

/// The Vietnamese strings.
Future<AppLocalizations> vi() => AppLocalizations.delegate.load(fallbackLocale);

/// The English strings.
Future<AppLocalizations> en() =>
    AppLocalizations.delegate.load(const Locale('en'));

/// The text field whose label is [label].
Finder fieldLabelled(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(TextField));

/// Types [text] into the field labelled [label].
Future<void> enterField(WidgetTester tester, String label, String text) =>
    tester.enterText(fieldLabelled(label), text);

/// Taps the button whose text is [text] and lets the app settle.
Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}
