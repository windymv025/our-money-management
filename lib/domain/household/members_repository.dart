import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/domain/household/invite.dart';

/// Reads a household's members and invites, lets the owner make and revoke
/// invites (FR-4), change roles, hand the household over and remove
/// members, and lets a member leave (FR-6).
///
/// The Firestore adapter lives in `data/firestore/`. Invites are written by
/// the client through the rules (only the owner); no Command makes them.
/// Members are written only by Commands.
abstract interface class HouseholdMembersRepository {
  /// Every member of household [householdId], whatever their status, then
  /// every change. A failure to read comes as a stream error.
  Stream<List<HouseholdMember>> watchMembers(String householdId);

  /// Every invite of household [householdId], whatever its state, then
  /// every change. Only the owner may read them. A failure to read comes as
  /// a stream error.
  Stream<List<Invite>> watchInvites(String householdId);

  /// Writes [invite] and waits for the server to confirm it, for at most
  /// [inviteAckTimeout].
  ///
  /// Never throws. Fails with [NetworkRequiredFailure] when the server did
  /// not confirm in time (the invite is then revoked as soon as the
  /// connection is back, so it never works without the owner knowing),
  /// [PermissionDeniedFailure] when the rules refuse it, and
  /// [SyncRejectedFailure] otherwise.
  Future<Result<void, Failure>> createInvite(NewInvite invite);

  /// Revokes invite [inviteId] of household [householdId] and waits for the
  /// server to confirm it, for at most [inviteAckTimeout]:
  /// [WriteAck.confirmed], or [WriteAck.queued] when it is still on its
  /// way (it goes up once there is a connection).
  ///
  /// Never throws. Fails with [PermissionDeniedFailure] when the rules
  /// refuse it, [NetworkRequiredFailure] when the network fails it, and
  /// [SyncRejectedFailure] otherwise.
  Future<Result<WriteAck, Failure>> revokeInvite({
    required String householdId,
    required String inviteId,
  });

  /// Gives member [memberUid] of household [householdId] the [role]
  /// ([HouseholdRole.editor] or [HouseholdRole.viewer]) through the
  /// `changeRole` Command (FR-6), which needs the network.
  ///
  /// Never throws. Fails with [NetworkRequiredFailure] when the Command
  /// cannot be reached, [PermissionDeniedFailure] when the user may not
  /// manage members, [NotFoundFailure] when the member is not active,
  /// [ConflictFailure] when the member is the user or the owner, and
  /// [SyncRejectedFailure] otherwise.
  Future<Result<void, Failure>> changeRole({
    required String householdId,
    required String memberUid,
    required HouseholdRole role,
  });

  /// Hands household [householdId] over to member [memberUid], who becomes
  /// the owner while the user becomes an editor, through the
  /// `transferOwnership` Command (FR-6), which needs the network.
  ///
  /// Never throws. Fails like [changeRole].
  Future<Result<void, Failure>> transferOwnership({
    required String householdId,
    required String memberUid,
  });

  /// Removes member [memberUid] from household [householdId] through the
  /// `removeMember` Command (FR-6), which needs the network: their
  /// membership ends as `removed` and their private zone is deleted for
  /// good.
  ///
  /// Never throws. Fails like [changeRole].
  Future<Result<void, Failure>> removeMember({
    required String householdId,
    required String memberUid,
  });

  /// Takes the user out of household [householdId] through the
  /// `leaveHousehold` Command (FR-6), which needs the network: their
  /// membership ends as `left` and their private zone is deleted for good.
  ///
  /// Never throws. Fails with [NetworkRequiredFailure] when the Command
  /// cannot be reached, [PermissionDeniedFailure] when the user is not an
  /// active member, [ConflictFailure] when the user is the owner, and
  /// [SyncRejectedFailure] otherwise.
  Future<Result<void, Failure>> leaveHousehold(String householdId);

  /// Deletes household [householdId] and all its data for good through the
  /// `deleteHousehold` Command (FR-31), which needs the network and a sign-in
  /// within the last 5 minutes. Calling it again continues a deletion that
  /// was interrupted.
  ///
  /// Never throws. Fails with [NetworkRequiredFailure] when the Command
  /// cannot be reached, [RecentSignInRequiredFailure] when the sign-in is
  /// too old, [PermissionDeniedFailure] when the user is not the owner, and
  /// [SyncRejectedFailure] otherwise.
  Future<Result<void, Failure>> deleteHousehold(String householdId);
}

/// Tells the other members whether the signed-in member takes transfers
/// into their private funds, and in which currency (Story 6.1; AD-23): the
/// self-written fields `accepts_private_transfers` and
/// `private_receiving_currency` of their member document.
///
/// The adapter is bound to one household and one member.
abstract interface class PrivateReceivingPublisher {
  /// Writes [accepts] and, when not `null`, [currency] (an ISO 4217 code),
  /// without waiting for the server (it goes up once there is a
  /// connection). Never throws: a failure is only reported.
  ///
  /// `private_receiving_currency` means something only while
  /// `accepts_private_transfers` is true: when [accepts] becomes false it is
  /// left as it was (the rules never let it be cleared), so readers ignore
  /// it then.
  Future<void> publish({required bool accepts, String? currency});
}
