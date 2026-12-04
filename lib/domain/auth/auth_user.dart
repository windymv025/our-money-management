import 'package:meta/meta.dart';

/// The signed-in user, as the app sees it.
///
/// Built by the `AuthService` adapter from the sign-in SDK; it holds no
/// token or secret.
@immutable
final class AuthUser {
  /// Creates a signed-in user.
  const new({
    required this.uid,
    this.email,
    this.displayName,
    this.emailVerified = false,
    this.isNewAccount = false,
  });

  /// The stable ID of the account.
  final String uid;

  /// The email of the account, if it has one.
  final String? email;

  /// The name the account shows, if it has one (Google accounts do).
  final String? displayName;

  /// Whether the email has been verified.
  final bool emailVerified;

  /// Whether the sign-in that gave this user created the account (a Google
  /// account new to the app). Only a sign-in action sets it; the sign-in
  /// state stream always gives `false`. The public deletion page (S8, Story
  /// 5.5) deletes such an account at once.
  final bool isNewAccount;

  @override
  bool operator ==(Object other) =>
      other is AuthUser &&
      other.uid == uid &&
      other.email == email &&
      other.displayName == displayName &&
      other.emailVerified == emailVerified &&
      other.isNewAccount == isNewAccount;

  @override
  int get hashCode =>
      Object.hash(uid, email, displayName, emailVerified, isNewAccount);

  // Never prints the email or the name (AD-15).
  @override
  String toString() => 'AuthUser($uid)';
}

/// Why a sign-in action failed.
///
/// Not a `Failure`: that closed set belongs to the ledger use cases, while
/// sign-in needs finer kinds (wrong credentials, account exists, cancelled).
enum AuthError {
  /// Wrong email or password, unknown email, or a disabled account. The
  /// message never says which part was wrong.
  wrongCredentials,

  /// Too many attempts; try again in a few minutes.
  tooManyRequests,

  /// Creating an account for an email that already has one.
  emailAlreadyInUse,

  /// The email is not well formed (when creating an account).
  invalidEmail,

  /// The password is too weak for the sign-in provider.
  weakPassword,

  /// The device has no connection.
  networkRequired,

  /// The user closed the Google popup or browser tab. Not shown as an error.
  cancelled,

  /// Signing in again with another account than the signed-in one (for
  /// example another Google account picked in the popup).
  wrongAccount,

  /// Anything else.
  unknown,
}

/// How the signed-in account signs in, to ask for the right credential when
/// an action needs a recent sign-in (Story 5.3).
enum SignInMethod {
  /// A Google account.
  google,

  /// An email and a password.
  email,
}
