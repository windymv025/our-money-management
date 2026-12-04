import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/core/result.dart';

/// Signs the user in and tells who is signed in (FR-1).
///
/// The Firebase adapter lives in `services/impl/firebase/`; presentation only
/// sees this interface through `authServiceProvider`. No method throws:
/// failures come back as an [Err] with an [AuthError].
///
/// `sharedDevice` (web only, ignored elsewhere) keeps nothing on the device:
/// the session ends when the page is reloaded or closed, and the Firestore
/// cache stays in memory.
abstract interface class AuthService {
  /// The signed-in user, then every change: a [AuthUser] when signed in,
  /// `null` when signed out.
  Stream<AuthUser?> authStateChanges();

  /// Signs in with Google: a popup on web, the browser flow on Android.
  Future<Result<AuthUser, AuthError>> signInWithGoogle({
    required bool sharedDevice,
  });

  /// Signs in with an email and a password.
  Future<Result<AuthUser, AuthError>> signInWithEmail({
    required String email,
    required String password,
    required bool sharedDevice,
  });

  /// Creates an account with an email and a password, signs it in and sends
  /// a verification email (a failure to send is ignored).
  Future<Result<AuthUser, AuthError>> createAccountWithEmail({
    required String email,
    required String password,
    required bool sharedDevice,
  });

  /// Sends a password reset link to [email].
  ///
  /// Never tells whether [email] has an account: only
  /// [AuthError.networkRequired] and [AuthError.tooManyRequests] are errors
  /// (and [AuthError.unknown] when the backend could not start).
  Future<Result<void, AuthError>> sendPasswordReset(String email);

  /// Signs the user out on this device.
  ///
  /// Only ends the session: removing the data kept on the device is the
  /// caller's next step. On failure the user stays signed in
  /// ([AuthError.networkRequired] or [AuthError.unknown]).
  Future<Result<void, AuthError>> signOut();

  /// When the signed-in user last signed in (the `auth_time` of the ID
  /// token), or `null` when nobody is signed in or it cannot be read. The
  /// `deleteHousehold` Command needs it within the last 5 minutes (AD-5).
  Future<DateTime?> lastSignInAt();

  /// How the signed-in account signs in: [SignInMethod.google] when it has
  /// a Google sign-in, [SignInMethod.email] when it has a password only,
  /// `null` when nobody is signed in or neither applies.
  SignInMethod? signInMethod();

  /// Signs the signed-in Google account in again (a popup on web, the
  /// browser flow on Android), then refreshes the ID token, so its sign-in
  /// counts as recent. A closed popup is [AuthError.cancelled].
  Future<Result<void, AuthError>> reauthenticateWithGoogle();

  /// Signs the signed-in email account in again with [password], then
  /// refreshes the ID token. A wrong password is
  /// [AuthError.wrongCredentials].
  Future<Result<void, AuthError>> reauthenticateWithEmail(String password);

  /// Writes the verification and password reset emails sent from now on in
  /// [languageCode] (`vi` or `en`), the language the app is shown in.
  void useLanguage(String languageCode);
}
