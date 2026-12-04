import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';

/// The signed-in user's own account (Story 5.4, FR-31, CR-1): whether it
/// carries the tombstone of `deleteAccount`, and deleting it.
///
/// The Firestore adapter lives in `data/firestore/`. Only the
/// `deleteAccount` Command deletes an account; nothing is deleted from the
/// client.
abstract interface class AccountRepository {
  /// Whether the account of [uid] carries the `deleteAccount` tombstone
  /// (`users/{uid}.deleted_at` holds a value), then every change. A
  /// failure to read comes as a stream error.
  Stream<bool> watchAccountDeleted(String uid);

  /// Deletes the signed-in user's account and its data for good through
  /// the `deleteAccount` Command, which needs the network and a sign-in
  /// within the last 5 minutes. [newOwners] maps the ID of a household the
  /// user owns with other members to the uid of its new owner; a household
  /// left out gets one chosen by the server. Calling it again continues a
  /// deletion that was interrupted.
  ///
  /// Never throws. Fails with [NetworkRequiredFailure] when the Command
  /// cannot be reached, [RecentSignInRequiredFailure] when the sign-in is
  /// too old, [ConflictFailure] when a new owner cannot be one,
  /// [PermissionDeniedFailure] when the account was deleted some other way,
  /// and [SyncRejectedFailure] otherwise.
  Future<Result<void, Failure>> deleteAccount(Map<String, String> newOwners);
}
