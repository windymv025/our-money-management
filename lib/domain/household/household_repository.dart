import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/create_household.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/join_household.dart';

/// Reads the signed-in user's households, creates new ones (FR-3) and joins
/// one with an invite (FR-4).
///
/// The Firestore adapter lives in `data/firestore/`. Households, members,
/// memberships, settings and the default categories are written only by the
/// `createHousehold` and `redeemInvite` Commands, never by the client.
abstract interface class HouseholdRepository {
  /// Every household membership of [uid], whatever its status, then every
  /// change.
  ///
  /// The first list comes only once the server answered: an empty list
  /// read from the device cache alone is never given. A failure to read
  /// comes as a stream error.
  Stream<List<HouseholdMembership>> watchMemberships(String uid);

  /// The household [householdId] as [uid] sees it, then every change;
  /// `null` while it cannot be shown (for example the user is no longer an
  /// active member). A failure to read comes as a stream error.
  Stream<CurrentHousehold?> watchHousehold(String householdId, String uid);

  /// Creates the household of [request], with the signed-in user as its
  /// owner. Calling it again with the same `householdId` creates nothing
  /// more.
  ///
  /// Needs a connection. Never throws: fails with [NetworkRequiredFailure]
  /// when offline, [ConflictFailure] when the ID belongs to another
  /// household, [InvalidDataFailure] when the server refuses the data, and
  /// [SyncRejectedFailure] otherwise.
  Future<Result<void, Failure>> create(CreateHouseholdRequest request);

  /// Checks the invite [code] (its stored form, `normalizeInviteCode`)
  /// without joining: [JoinStatus.invited] with the household and the role
  /// it gives, or [JoinStatus.alreadyMember] when the user is in that
  /// household already.
  ///
  /// Needs a connection. Never throws; the failures are those of
  /// [redeemInvite].
  Future<Result<JoinAnswer, Failure>> checkInvite(String code);

  /// Joins the household of the invite [code] with the invite's role:
  /// [JoinStatus.joined], or [JoinStatus.alreadyMember] when the user is in
  /// that household already (nothing is joined then).
  ///
  /// Needs a connection. Never throws: fails with [NetworkRequiredFailure]
  /// when offline, [NotFoundFailure] for a wrong code,
  /// [InviteExpiredFailure], [InviteUsedFailure] or [InviteRevokedFailure]
  /// for an invite that cannot be used, [TooManyAttemptsFailure] while the
  /// user is blocked after too many wrong codes, and [SyncRejectedFailure]
  /// otherwise.
  Future<Result<JoinAnswer, Failure>> redeemInvite(String code);
}
