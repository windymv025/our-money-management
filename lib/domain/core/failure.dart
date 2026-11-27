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
