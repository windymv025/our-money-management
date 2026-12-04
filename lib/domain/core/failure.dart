import 'package:meta/meta.dart';

/// Why a use case could not complete.
///
/// The set of kinds is closed; the message shown to the user comes from the
/// ARB files and is chosen by kind in `presentation/common/failure_message`.
/// Two failures of the same kind are equal.
@immutable
sealed class Failure {
  const new();

  /// A stable name of the kind, for logs and tests.
  String get name;

  @override
  bool operator ==(Object other) => other is Failure && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'Failure($name)';
}

/// The action needs an internet connection (for example a Command).
final class NetworkRequiredFailure extends Failure {
  /// Creates the failure.
  const new();

  @override
  String get name => 'network_required';
}

/// The user does not have the role or ownership the action needs.
final class PermissionDeniedFailure extends Failure {
  /// Creates the failure.
  const new();

  @override
  String get name => 'permission_denied';
}

/// The data the action refers to does not exist.
final class NotFoundFailure extends Failure {
  /// Creates the failure.
  const new();

  @override
  String get name => 'not_found';
}

/// The data was changed elsewhere in a way that conflicts with the action.
final class ConflictFailure extends Failure {
  /// Creates the failure.
  const new();

  @override
  String get name => 'conflict';
}

/// The server rejected a change while syncing.
final class SyncRejectedFailure extends Failure {
  /// Creates the failure.
  const new();

  @override
  String get name => 'sync_rejected';
}

/// The input or stored data is not valid.
final class InvalidDataFailure extends Failure {
  /// Creates the failure.
  const new();

  @override
  String get name => 'invalid_data';
}

/// The terms changed and the user must accept them again before writing.
final class ConsentRequiredFailure extends Failure {
  /// Creates the failure.
  const new();

  @override
  String get name => 'consent_required';
}

/// The invite is past its end (`created_at` plus `inviteLifetime`).
final class InviteExpiredFailure extends Failure {
  /// Creates the failure.
  const new();

  @override
  String get name => 'invite_expired';
}

/// The invite was used already: it works only once.
final class InviteUsedFailure extends Failure {
  /// Creates the failure.
  const new();

  @override
  String get name => 'invite_used';
}

/// The owner revoked the invite.
final class InviteRevokedFailure extends Failure {
  /// Creates the failure.
  const new();

  @override
  String get name => 'invite_revoked';
}

/// Too many wrong attempts: the user is blocked for a while.
final class TooManyAttemptsFailure extends Failure {
  /// Creates the failure.
  const new();

  @override
  String get name => 'too_many_attempts';
}

/// The action needs a recent sign-in (within the last 5 minutes, AD-5): the
/// user must sign in again first, for example to delete a household.
final class RecentSignInRequiredFailure extends Failure {
  /// Creates the failure.
  const new();

  @override
  String get name => 'recent_sign_in_required';
}
