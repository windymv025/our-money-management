import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/create_household.dart';
import 'package:our_money/domain/household/household.dart';

/// Reads the signed-in user's households and creates new ones (FR-3).
///
/// The Firestore adapter lives in `data/firestore/`. Households, members,
/// memberships, settings and the default categories are written only by the
/// `createHousehold` Command, never by the client.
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
}
