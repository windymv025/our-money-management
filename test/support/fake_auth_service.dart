import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/consent/consent_repository.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/settings/user_settings_repository.dart';
import 'package:our_money/services/analytics_service.dart';
import 'package:our_money/services/auth_service.dart';
import 'package:our_money/services/error_reporter.dart';

import 'fake_analytics_service.dart';
import 'fake_consent_repository.dart';
import 'fake_error_reporter.dart';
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

  /// The error a call answers with, or `null` for success.
  AuthError? Function(FakeAuthCall call) errorFor = (_) => null;

  /// When set, every action waits for it before answering.
  Completer<void>? hold;

  /// Signed in by a successful sign-in or account creation.
  AuthUser userOnSuccess = testUser;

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
    calls.add(call);
    await hold?.future;
    final error = errorFor(call);
    return error == null ? const Ok(null) : Err(error);
  }

  Future<Result<AuthUser, AuthError>> _signIn(FakeAuthCall call) async {
    calls.add(call);
    await hold?.future;
    final error = errorFor(call);
    if (error != null) return Err(error);
    emit(userOnSuccess);
    return Ok(userOnSuccess);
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
/// the device) as the [UserSettingsRepository], and [isWeb] for the web-only
/// parts.
Widget appWithAuth(
  AuthService auth, {
  ErrorReporter? reporter,
  ConsentRepository? consent,
  AnalyticsService? analytics,
  UserSettingsRepository? settings,
  LinkOpener? linkOpener,
  bool isWeb = false,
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
    if (linkOpener != null) linkOpenerProvider.overrideWithValue(linkOpener),
    isWebProvider.overrideWithValue(isWeb),
  ],
  child: child,
);
