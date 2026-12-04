import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show immutable, kIsWeb;
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/services/auth_service.dart';
import 'package:our_money/services/error_reporter.dart';

/// Maps a Firebase Auth error [code] to the [AuthError] the user sees.
///
/// Wrong password, unknown email and a disabled account all map to
/// [AuthError.wrongCredentials], so the app never tells whether an email has
/// an account. A closed popup or browser tab is [AuthError.cancelled].
AuthError authErrorFromCode(String code) => switch (code) {
  'invalid-credential' ||
  'wrong-password' ||
  'user-not-found' ||
  'user-disabled' => AuthError.wrongCredentials,
  'invalid-email' => AuthError.invalidEmail,
  'too-many-requests' => AuthError.tooManyRequests,
  'email-already-in-use' => AuthError.emailAlreadyInUse,
  'weak-password' => AuthError.weakPassword,
  // The second is the Android Google browser flow without a connection.
  'network-request-failed' ||
  'web-network-request-failed' => AuthError.networkRequired,
  'popup-closed-by-user' ||
  'cancelled-popup-request' ||
  'web-context-canceled' => AuthError.cancelled,
  'user-mismatch' => AuthError.wrongAccount,
  _ => AuthError.unknown,
};

/// Fixed `reason` of every [SignInFailedError] report.
const String signInFailedReason = 'sign-in failed';

/// Reported to the `ErrorReporter` when Google sign-in, email sign-in or
/// account creation fails for an unexpected reason ([AuthError.unknown]).
///
/// Holds only the [method] and the Firebase error [code], never the error
/// message, the email or the password (AD-15). The code tells, for example, a
/// blocked popup (`popup-blocked`), a domain missing from the authorized
/// domains (`unauthorized-domain`) or a missing SHA on Android
/// (`internal-error`) apart.
@immutable
final class SignInFailedError implements Exception {
  /// Creates the report for [method] with [code].
  const new(this.method, this.code);

  /// The action that failed: `google`, `email`, `create`, `reauth-google`
  /// or `reauth-email`.
  final String method;

  /// The `FirebaseException.code`, or [unexpectedCode] for any other error.
  final String code;

  /// The [code] of an error that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  @override
  String toString() => 'SignInFailedError($method, $code)';
}

/// Fixed `reason` of every [SignOutFailedError] report.
const String signOutFailedReason = 'sign-out failed';

/// Reported to the `ErrorReporter` when signing out fails for an unexpected
/// reason ([AuthError.unknown]). Holds only the Firebase error [code]
/// (AD-15).
@immutable
final class SignOutFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The `FirebaseException.code`, or [unexpectedCode] for any other error.
  final String code;

  /// The [code] of an error that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  @override
  String toString() => 'SignOutFailedError($code)';
}

/// [AuthService] on Firebase Auth.
///
/// - Google: `signInWithPopup` on web (AD-18, no redirect),
///   `signInWithProvider` on Android (the Firebase browser flow, no extra
///   package).
/// - Shared device (web only): before signing in, Auth persistence is set to
///   [Persistence.NONE] and the Firestore cache to memory. Both must happen
///   before the first Firestore use, so nothing reads Firestore before
///   sign-in.
/// - Errors never escape: every exception becomes an [AuthError]. When
///   Firebase did not start (`no-app`), the state stream gives `null` and
///   every action fails with [AuthError.unknown].
/// - An [AuthError.unknown] from Google sign-in, email sign-in or account
///   creation goes to [reporter] as a [SignInFailedError] with the Firebase
///   error code only.
/// - Signing in again ([reauthenticateWithGoogle], with a popup on web and
///   no await before it; [reauthenticateWithEmail]) refreshes the ID token
///   afterwards, so a Command sees the new `auth_time`; [lastSignInAt]
///   reads that `auth_time`.
/// - [signOut] only ends the Firebase session; an [AuthError.unknown] goes
///   to [reporter] as a [SignOutFailedError] with the error code only.
/// - Verification and password reset emails use [languageCode], which
///   follows the app's language through [useLanguage].
/// - The [AuthUser] of a sign-in action says whether it created the account
///   (`additionalUserInfo.isNewUser`, [AuthUser.isNewAccount]); the state
///   stream never does.
class FirebaseAuthService implements AuthService {
  /// Creates the service. [auth] and [firestore] default to the instances of
  /// the default Firebase app, read only when needed; [isWeb] defaults to
  /// [kIsWeb]; [languageCode] is the email language until [useLanguage]
  /// changes it.
  new({
    this._languageCode = defaultLanguageCode,
    this.reporter,
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    this.isWeb = kIsWeb,
  }) : _authOverride = auth,
       _firestoreOverride = firestore;

  /// The email language until the app tells its own: Vietnamese.
  static const String defaultLanguageCode = 'vi';

  final FirebaseAuth? _authOverride;
  final FirebaseFirestore? _firestoreOverride;

  /// Whether the app runs on web, where Google uses a popup and the
  /// shared-device choice applies.
  final bool isWeb;

  String _languageCode;

  /// Language of the verification and password reset emails, for example
  /// `vi`: the language the app is shown in.
  String get languageCode => _languageCode;

  /// Receives a [SignInFailedError] for every unexpected sign-in failure
  /// and a [SignOutFailedError] for every unexpected sign-out failure.
  /// Nothing is reported when `null`.
  final ErrorReporter? reporter;

  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  @override
  void useLanguage(String languageCode) => _languageCode = languageCode;

  @override
  Stream<AuthUser?> authStateChanges() async* {
    final Stream<User?> source;
    try {
      source = _auth.authStateChanges();
    } on Object {
      // Firebase did not start (`no-app`): nobody can be signed in.
      yield null;
      return;
    }
    yield* source
        .map((user) => user == null ? null : _toAuthUser(user))
        .transform(
          StreamTransformer<AuthUser?, AuthUser?>.fromHandlers(
            handleError: (_, _, sink) => sink.add(null),
          ),
        );
  }

  @override
  Future<Result<AuthUser, AuthError>> signInWithGoogle({
    required bool sharedDevice,
  }) => _signIn(method: 'google', sharedDevice: sharedDevice, () {
    final provider = GoogleAuthProvider();
    return isWeb
        ? _auth.signInWithPopup(provider)
        : _auth.signInWithProvider(provider);
  });

  @override
  Future<Result<AuthUser, AuthError>> signInWithEmail({
    required String email,
    required String password,
    required bool sharedDevice,
  }) async {
    final result = await _signIn(
      method: 'email',
      sharedDevice: sharedDevice,
      () => _auth.signInWithEmailAndPassword(email: email, password: password),
    );
    // A malformed email is just another wrong credential when signing in.
    return switch (result) {
      Err(error: AuthError.invalidEmail) => const Err(
        AuthError.wrongCredentials,
      ),
      _ => result,
    };
  }

  @override
  Future<Result<AuthUser, AuthError>> createAccountWithEmail({
    required String email,
    required String password,
    required bool sharedDevice,
  }) => _signIn(method: 'create', sharedDevice: sharedDevice, () async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user;
    if (user != null) unawaited(_sendVerification(user));
    return credential;
  });

  @override
  Future<Result<void, AuthError>> sendPasswordReset(String email) async {
    try {
      await _setLanguage();
      await _auth.sendPasswordResetEmail(email: email);
      return const Ok(null);
    } on FirebaseAuthException catch (error) {
      return switch (authErrorFromCode(error.code)) {
        final AuthError e
            when e == AuthError.networkRequired ||
                e == AuthError.tooManyRequests =>
          Err(e),
        // Unknown email, malformed email and the rest: the same answer, so
        // the app never tells whether an email has an account.
        _ => const Ok(null),
      };
    } on Object {
      // Firebase did not start, or the SDK failed in an unexpected way.
      return const Err(AuthError.unknown);
    }
  }

  @override
  Future<Result<void, AuthError>> signOut() async {
    try {
      await _auth.signOut();
      return const Ok(null);
    } on FirebaseException catch (error) {
      final authError = authErrorFromCode(error.code);
      if (authError == AuthError.unknown) _reportSignOut(error.code);
      return Err(authError);
    } on Object {
      _reportSignOut(SignOutFailedError.unexpectedCode);
      return const Err(AuthError.unknown);
    }
  }

  Future<Result<AuthUser, AuthError>> _signIn(
    Future<UserCredential> Function() action, {
    required String method,
    required bool sharedDevice,
  }) async {
    try {
      // Apart from the shared-device settings, no await may come before the
      // action: a popup must open while the browser still counts the tap.
      if (isWeb && sharedDevice) await _useSharedDeviceSettings();
      final credential = await action();
      final user = credential.user;
      if (user == null) {
        _report(method, SignInFailedError.unexpectedCode);
        return const Err(AuthError.unknown);
      }
      return Ok(
        _toAuthUser(
          user,
          isNewAccount: credential.additionalUserInfo?.isNewUser ?? false,
        ),
      );
    } on FirebaseException catch (error) {
      final authError = authErrorFromCode(error.code);
      if (authError == AuthError.unknown) _report(method, error.code);
      return Err(authError);
    } on Object {
      _report(method, SignInFailedError.unexpectedCode);
      return const Err(AuthError.unknown);
    }
  }

  @override
  Future<DateTime?> lastSignInAt() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return null;
      return (await user.getIdTokenResult()).authTime;
    } on Object {
      return null;
    }
  }

  @override
  SignInMethod? signInMethod() {
    final List<UserInfo> providers;
    try {
      providers = _auth.currentUser?.providerData ?? const [];
    } on Object {
      return null;
    }
    final ids = {for (final provider in providers) provider.providerId};
    if (ids.contains(GoogleAuthProvider.PROVIDER_ID)) {
      return SignInMethod.google;
    }
    if (ids.contains(EmailAuthProvider.PROVIDER_ID)) {
      return SignInMethod.email;
    }
    return null;
  }

  @override
  Future<Result<void, AuthError>> reauthenticateWithGoogle() =>
      _reauthenticate(method: 'reauth-google', (user) {
        // No await before this: a popup must open while the browser still
        // counts the tap.
        final provider = GoogleAuthProvider();
        return isWeb
            ? user.reauthenticateWithPopup(provider)
            : user.reauthenticateWithProvider(provider);
      });

  @override
  Future<Result<void, AuthError>> reauthenticateWithEmail(
    String password,
  ) async {
    final result = await _reauthenticate(method: 'reauth-email', (user) {
      final email = user.email;
      if (email == null) {
        throw FirebaseAuthException(code: 'invalid-credential');
      }
      return user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: password),
      );
    });
    return switch (result) {
      Err(error: AuthError.invalidEmail) => const Err(
        AuthError.wrongCredentials,
      ),
      _ => result,
    };
  }

  /// Runs [action] on the signed-in user, then refreshes the ID token so
  /// the server sees the new `auth_time`. Errors map like [_signIn]'s.
  Future<Result<void, AuthError>> _reauthenticate(
    Future<UserCredential> Function(User user) action, {
    required String method,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        _report(method, SignInFailedError.unexpectedCode);
        return const Err(AuthError.unknown);
      }
      await action(user);
      await user.getIdToken(true);
      return const Ok(null);
    } on FirebaseException catch (error) {
      final authError = authErrorFromCode(error.code);
      if (authError == AuthError.unknown) _report(method, error.code);
      return Err(authError);
    } on Object {
      _report(method, SignInFailedError.unexpectedCode);
      return const Err(AuthError.unknown);
    }
  }

  /// Reports an unexpected failure of [method] with the error [code] only:
  /// never the exception, its message or what the user typed (AD-15).
  void _report(String method, String code) =>
      _send(SignInFailedError(method, code), signInFailedReason);

  /// Reports an unexpected sign-out failure with the error [code] only.
  void _reportSignOut(String code) =>
      _send(SignOutFailedError(code), signOutFailedReason);

  void _send(Exception error, String reason) {
    final sink = reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(error, StackTrace.current, reason: reason)
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break sign-in or sign-out.
    }
  }

  /// Makes Firebase write its emails in [languageCode]. A failure only means
  /// the email comes in the console's default language.
  Future<void> _setLanguage() async {
    try {
      await _auth.setLanguageCode(languageCode);
    } on Object {
      // Ignored: the email is still sent.
    }
  }

  /// Keeps nothing on a shared computer: the Auth session lives in memory
  /// only, and the Firestore cache too. The Firestore setting only takes
  /// effect before the first Firestore use. The settings setter merges it
  /// into the persistent ones set at start (`firestoreCacheSettings`), so
  /// only `persistenceEnabled` changes.
  Future<void> _useSharedDeviceSettings() async {
    await _auth.setPersistence(Persistence.NONE);
    _firestore.settings = const Settings(persistenceEnabled: false);
  }

  Future<void> _sendVerification(User user) async {
    try {
      await _setLanguage();
      await user.sendEmailVerification();
    } on Object {
      // Not blocking and not shown: the user can use the app unverified.
    }
  }

  /// The [AuthUser] of [user]; [isNewAccount] only from a sign-in action.
  AuthUser _toAuthUser(User user, {bool isNewAccount = false}) => AuthUser(
    uid: user.uid,
    email: user.email,
    displayName: user.displayName,
    emailVerified: user.emailVerified,
    isNewAccount: isNewAccount,
  );
}
