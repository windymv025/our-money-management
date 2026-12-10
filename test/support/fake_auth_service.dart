import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/domain/applock/app_lock.dart';
import 'package:our_money/domain/applock/app_lock_repository.dart';
import 'package:our_money/domain/auth/account_repository.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/consent/consent_repository.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household_repository.dart';
import 'package:our_money/domain/household/members_repository.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/reminders/reminder_settings_repository.dart';
import 'package:our_money/domain/settings/user_settings_repository.dart';
import 'package:our_money/domain/sync/local_data_repository.dart';
import 'package:our_money/domain/sync/pending_changes_repository.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/domain/transactions/record_draft.dart';
import 'package:our_money/services/analytics_service.dart';
import 'package:our_money/services/app_shortcuts.dart';
import 'package:our_money/services/auth_service.dart';
import 'package:our_money/services/biometric_authenticator.dart';
import 'package:our_money/services/connectivity_service.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/feature_flags.dart';
import 'package:our_money/services/file_sharer.dart';
import 'package:our_money/services/home_screen_hint_service.dart';
import 'package:our_money/services/push_service.dart';
import 'package:our_money/services/quick_notification.dart';
import 'package:our_money/services/quick_record_surface.dart';
import 'package:our_money/services/reminder_scheduler.dart';
import 'package:our_money/services/secure_window.dart';

import 'fake_account_repository.dart';
import 'fake_analytics_service.dart';
import 'fake_consent_repository.dart';
import 'fake_error_reporter.dart';
import 'fake_file_sharer.dart';
import 'fake_household_repository.dart';
import 'fake_local_data_repository.dart';
import 'fake_members_repository.dart';
import 'fake_push_service.dart';
import 'fake_user_settings_repository.dart';

/// The user a [FakeAuthService] signs in by default.
const AuthUser testUser = AuthUser(
  uid: 'test-uid',
  email: 'lan@example.com',
  displayName: 'Lan',
  emailVerified: true,
);

/// Which [AuthService] method a [FakeAuthCall] went to.
enum FakeAuthMethod {
  /// [AuthService.signInWithGoogle].
  google,

  /// [AuthService.signInWithEmail].
  email,

  /// [AuthService.createAccountWithEmail].
  create,

  /// [AuthService.sendPasswordReset].
  reset,

  /// [AuthService.signOut].
  signOut,

  /// [AuthService.reauthenticateWithGoogle].
  reauthGoogle,

  /// [AuthService.reauthenticateWithEmail].
  reauthEmail,
}

/// One call to a [FakeAuthService].
typedef FakeAuthCall = ({
  FakeAuthMethod method,
  String? email,
  String? password,
  bool? sharedDevice,
});

/// An [AuthService] for tests: the sign-in state is set by hand, actions
/// answer with [errorFor] (success when it gives `null`), optionally wait
/// for [hold], and every call is kept in [calls].
///
/// A successful sign-in or account creation signs [userOnSuccess] in, as
/// Firebase does.
class FakeAuthService implements AuthService {
  /// A service whose state stream has not answered yet (loading), until
  /// [emit] is called.
  new loading();

  /// A service with [user] signed in.
  new signedIn([AuthUser user = testUser]) {
    emit(user);
  }

  /// A service with nobody signed in.
  new signedOut() {
    emit(null);
  }

  final StreamController<AuthUser?> _states =
      StreamController<AuthUser?>.broadcast();
  bool _hasState = false;
  AuthUser? _user;

  /// The user signed in now.
  AuthUser? get user => _user;

  /// Every call, in order.
  final List<FakeAuthCall> calls = [];

  /// When set, every call also adds its method name here, so one list can
  /// hold the calls of several fakes in order.
  List<String>? log;

  /// The error a call answers with, or `null` for success.
  AuthError? Function(FakeAuthCall call) errorFor = (_) => null;

  /// When set, every action waits for it before answering.
  Completer<void>? hold;

  /// Whether a successful [signOut] tells the listeners nobody is signed
  /// in. Off, it stands for a state stream that answers late.
  bool emitOnSignOut = true;

  /// Signed in by a successful sign-in or account creation.
  AuthUser userOnSuccess = testUser;

  /// Whether a successful sign-in action created the account: its answer
  /// then carries [AuthUser.isNewAccount], while the state stream, as with
  /// Firebase, never does.
  bool Function(FakeAuthCall call) createsAccount = (_) => false;

  /// Sets the sign-in state and tells the listeners.
  void emit(AuthUser? user) {
    _hasState = true;
    _user = user;
    _states.add(user);
  }

  @override
  Stream<AuthUser?> authStateChanges() async* {
    if (_hasState) yield _user;
    yield* _states.stream;
  }

  @override
  Future<Result<AuthUser, AuthError>> signInWithGoogle({
    required bool sharedDevice,
  }) => _signIn((
    method: FakeAuthMethod.google,
    email: null,
    password: null,
    sharedDevice: sharedDevice,
  ));

  @override
  Future<Result<AuthUser, AuthError>> signInWithEmail({
    required String email,
    required String password,
    required bool sharedDevice,
  }) => _signIn((
    method: FakeAuthMethod.email,
    email: email,
    password: password,
    sharedDevice: sharedDevice,
  ));

  @override
  Future<Result<AuthUser, AuthError>> createAccountWithEmail({
    required String email,
    required String password,
    required bool sharedDevice,
  }) => _signIn((
    method: FakeAuthMethod.create,
    email: email,
    password: password,
    sharedDevice: sharedDevice,
  ));

  @override
  Future<Result<void, AuthError>> sendPasswordReset(String email) async {
    final call = (
      method: FakeAuthMethod.reset,
      email: email,
      password: null,
      sharedDevice: null,
    );
    _record(call);
    await hold?.future;
    final error = errorFor(call);
    return error == null ? const Ok(null) : Err(error);
  }

  /// Signs out: on success nobody is signed in any more, as with Firebase.
  @override
  Future<Result<void, AuthError>> signOut() async {
    const call = (
      method: FakeAuthMethod.signOut,
      email: null,
      password: null,
      sharedDevice: null,
    );
    _record(call);
    await hold?.future;
    final error = errorFor(call);
    if (error != null) return Err(error);
    if (emitOnSignOut) emit(null);
    return const Ok(null);
  }

  void _record(FakeAuthCall call) {
    calls.add(call);
    log?.add(call.method.name);
  }

  Future<Result<AuthUser, AuthError>> _signIn(FakeAuthCall call) async {
    _record(call);
    await hold?.future;
    final error = errorFor(call);
    if (error != null) return Err(error);
    emit(userOnSuccess);
    if (!createsAccount(call)) return Ok(userOnSuccess);
    final user = userOnSuccess;
    return Ok(
      AuthUser(
        uid: user.uid,
        email: user.email,
        displayName: user.displayName,
        emailVerified: user.emailVerified,
        isNewAccount: true,
      ),
    );
  }

  /// What [lastSignInAt] answers, [testNow] (a recent sign-in) by default;
  /// a successful reauthentication sets it to [reauthenticatedAt].
  DateTime? lastSignIn = testNow;

  /// The time a successful reauthentication records in [lastSignIn].
  DateTime reauthenticatedAt = testNow;

  /// What [signInMethod] answers.
  SignInMethod? method = SignInMethod.google;

  @override
  Future<DateTime?> lastSignInAt() async => lastSignIn;

  @override
  SignInMethod? signInMethod() => method;

  @override
  Future<Result<void, AuthError>> reauthenticateWithGoogle() =>
      _reauthenticate(const (
        method: FakeAuthMethod.reauthGoogle,
        email: null,
        password: null,
        sharedDevice: null,
      ));

  @override
  Future<Result<void, AuthError>> reauthenticateWithEmail(String password) =>
      _reauthenticate((
        method: FakeAuthMethod.reauthEmail,
        email: null,
        password: password,
        sharedDevice: null,
      ));

  Future<Result<void, AuthError>> _reauthenticate(FakeAuthCall call) async {
    _record(call);
    await hold?.future;
    final error = errorFor(call);
    if (error != null) return Err(error);
    lastSignIn = reauthenticatedAt;
    return const Ok(null);
  }

  /// Every language [useLanguage] was given, in order.
  final List<String> emailLanguages = [];

  /// The email language now: the last one given, `vi` before any.
  String get emailLanguage =>
      emailLanguages.isEmpty ? 'vi' : emailLanguages.last;

  @override
  void useLanguage(String languageCode) => emailLanguages.add(languageCode);

  /// Closes the state stream.
  Future<void> dispose() => _states.close();
}

/// [OurMoneyApp] in a [ProviderScope] with [auth] as the [AuthService],
/// [reporter] (by default a [RecordingErrorReporter]) as the
/// [ErrorReporter], [consent] (by default a user who consented) as the
/// [ConsentRepository], [analytics] (by default a [FakeAnalyticsService])
/// as the [AnalyticsService], [settings] (by default settings that follow
/// the device) as the [UserSettingsRepository], [households] (by default
/// the owner of [testHousehold]) as the [HouseholdRepository], [members]
/// (by default a [FakeMembersRepository]) as the
/// [HouseholdMembersRepository], [sharer] (by default one that opens) as
/// the [TextSharer] with invite links (and the default privacy policy) at
/// [testInviteOrigin] (none unless [withInviteOrigin]), [fileSharer]
/// (by default a [FakeFileSharer]) for exported files, and [isWeb] for the
/// web-only parts. The clock is at [testNow] unless [clock] is
/// given.
///
/// For sign-out: [localData] (by default a [FakeLocalDataRepository]),
/// [pendingChanges] (by default a count of 0), [push] (by default a
/// [FakePushService]) and [pageReloader] (by default one that does
/// nothing).
///
/// [homeScreenHint] decides whether S5 shows; by default it never does.
///
/// For S7: [featureFlags] (by default the bundled defaults, which never
/// block), [runningVersion] (by default the build's `appVersion`),
/// [appUpdateLauncher] (by default the app's, which opens the Play page of
/// [flavor] through the link opener, or updates the web page) and [flavor]
/// (`dev` by default).
///
/// [connectivity] (by default always online) says whether the device is
/// online. With [ledger], the open household's ledger syncs on it; the
/// record drafts are kept in [recordDrafts] (by default in memory). The
/// user's own account is [account] (by default a [FakeAccountRepository]
/// without the tombstone). [overrides] are applied last, for a provider
/// no parameter covers.
Widget appWithAuth(
  AuthService auth, {
  AccountRepository? account,
  ErrorReporter? reporter,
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
  AppClock? clock,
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
  Widget child = const OurMoneyApp(),
}) => ProviderScope(
  overrides: [
    authServiceProvider.overrideWithValue(auth),
    errorReporterProvider.overrideWithValue(
      reporter ?? RecordingErrorReporter(),
    ),
    consentRepositoryProvider.overrideWithValue(
      consent ?? FakeConsentRepository.accepted(),
    ),
    userSettingsRepositoryProvider.overrideWithValue(
      settings ?? FakeUserSettingsRepository(),
    ),
    analyticsServiceProvider.overrideWithValue(
      analytics ?? FakeAnalyticsService(),
    ),
    householdRepositoryProvider.overrideWithValue(
      households ?? FakeHouseholdRepository.owner(),
    ),
    appClockProvider.overrideWithValue(clock ?? testClock),
    membersRepositoryProvider.overrideWithValue(
      members ?? FakeMembersRepository(),
    ),
    accountRepositoryProvider.overrideWithValue(
      account ?? FakeAccountRepository(),
    ),
    textSharerProvider.overrideWithValue(sharer ?? FakeTextSharer().call),
    fileSharerProvider.overrideWithValue(fileSharer ?? FakeFileSharer()),
    inviteLinkOriginProvider.overrideWithValue(
      withInviteOrigin ? testInviteOrigin : null,
    ),
    localDataRepositoryProvider.overrideWithValue(
      localData ?? FakeLocalDataRepository(),
    ),
    pendingChangesRepositoryProvider.overrideWithValue(
      pendingChanges ?? MemoryPendingChangesRepository(),
    ),
    if (syncIssues != null)
      syncIssuesRepositoryProvider.overrideWithValue(syncIssues),
    pushServiceProvider.overrideWithValue(push ?? FakePushService()),
    pageReloaderProvider.overrideWithValue(
      pageReloader ?? FakePageReloader().call,
    ),
    if (linkOpener != null) linkOpenerProvider.overrideWithValue(linkOpener),
    homeScreenHintServiceProvider.overrideWithValue(
      homeScreenHint ?? const NoHomeScreenHintService(),
    ),
    isWebProvider.overrideWithValue(isWeb),
    if (connectivity != null)
      connectivityServiceProvider.overrideWithValue(connectivity),
    if (ledger != null) ledgerBackendProvider.overrideWithValue(ledger),
    if (recordDrafts != null)
      recordDraftRepositoryProvider.overrideWithValue(recordDrafts),
    if (appLock != null) initialAppLockProvider.overrideWithValue(appLock),
    if (appLockRepository != null)
      appLockRepositoryProvider.overrideWithValue(appLockRepository),
    if (biometrics != null)
      biometricAuthenticatorProvider.overrideWithValue(biometrics),
    if (secureWindow != null)
      secureWindowProvider.overrideWithValue(secureWindow),
    if (reminders != null)
      reminderSchedulerProvider.overrideWithValue(reminders),
    if (quickRecord != null)
      quickRecordSurfaceProvider.overrideWithValue(quickRecord),
    if (shortcuts != null) appShortcutsProvider.overrideWithValue(shortcuts),
    if (quickNotification != null)
      quickNotificationProvider.overrideWithValue(quickNotification),
    if (reminderSettings != null)
      reminderSettingsRepositoryProvider.overrideWithValue(reminderSettings),
    flavorProvider.overrideWithValue(flavor),
    if (featureFlags != null)
      featureFlagsProvider.overrideWithValue(featureFlags),
    if (runningVersion != null)
      runningAppVersionProvider.overrideWithValue(runningVersion),
    if (appUpdateLauncher != null)
      appUpdateLauncherProvider.overrideWithValue(appUpdateLauncher),
    ...overrides,
  ],
  child: child,
);
