import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/domain/household/invite.dart';

/// Reads a household's members and invites, and lets the owner make and
/// revoke invites (FR-4).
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
}
