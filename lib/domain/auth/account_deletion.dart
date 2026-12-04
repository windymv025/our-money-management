import 'package:meta/meta.dart';
import 'package:our_money/domain/auth/account_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';

/// Deletes the signed-in user's account and its data for good (FR-31,
/// CR-1), through the `deleteAccount` Command of the [AccountRepository].
/// Withdrawing consent to the core purpose leads here too.
class DeleteAccount {
  /// Creates the use case.
  const new(this._repository);

  final AccountRepository _repository;

  /// Deletes the account, or continues its deletion; [newOwners] maps a
  /// household the user owns with others to its new owner's uid.
  Future<Result<void, Failure>> call(Map<String, String> newOwners) =>
      _repository.deleteAccount(newOwners);
}

/// A household the user owns with other active members: deleting the
/// account hands it to a new owner, one of [candidates] (the other active
/// members) or, when the user picks none, the one the server picks.
@immutable
final class OwnerChange {
  /// Creates the change for household [householdId].
  const new({required this.householdId, required this.candidates});

  /// The household (`hid`).
  final String householdId;

  /// The other active members, as S21 lists them ([membersForDisplay]).
  /// The server refuses a child, which the app cannot tell apart.
  final List<HouseholdMember> candidates;

  @override
  bool operator ==(Object other) =>
      other is OwnerChange &&
      other.householdId == householdId &&
      _sameList(other.candidates, candidates);

  @override
  int get hashCode => Object.hash(householdId, Object.hashAll(candidates));

  @override
  String toString() => 'OwnerChange($householdId, ${candidates.length})';
}

/// What deleting the account does to each household where the user is an
/// active member, as step 1 of S37 says it.
@immutable
final class AccountDeletionPlan {
  /// Creates a plan.
  const new({
    this.deletedHouseholdIds = const [],
    this.ownerChanges = const [],
    this.leftHouseholdIds = const [],
  });

  /// The households where the user is the only active member: deleted with
  /// all their data.
  final List<String> deletedHouseholdIds;

  /// The households the user owns with other active members: they need a
  /// new owner.
  final List<OwnerChange> ownerChanges;

  /// The households the user is in, with others, without owning them: the
  /// user only leaves them.
  final List<String> leftHouseholdIds;

  @override
  bool operator ==(Object other) =>
      other is AccountDeletionPlan &&
      _sameList(other.deletedHouseholdIds, deletedHouseholdIds) &&
      _sameList(other.ownerChanges, ownerChanges) &&
      _sameList(other.leftHouseholdIds, leftHouseholdIds);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(deletedHouseholdIds),
    Object.hashAll(ownerChanges),
    Object.hashAll(leftHouseholdIds),
  );

  @override
  String toString() =>
      'AccountDeletionPlan(deleted: $deletedHouseholdIds, '
      'newOwner: $ownerChanges, left: $leftHouseholdIds)';
}

/// The [AccountDeletionPlan] of user [uid] from their [memberships] and the
/// members of each household ([membersByHousehold], every status, by
/// household ID), the way the `deleteAccount` Command decides it: for each
/// active membership, a household without another active member is
/// deleted; one the user owns needs a new owner among the other active
/// members; any other is only left. Households keep the order of
/// [memberships], each once.
///
/// `null` while the members of an active household are not known yet (not
/// in [membersByHousehold]).
AccountDeletionPlan? accountDeletionPlanOf({
  required String uid,
  required Iterable<HouseholdMembership> memberships,
  required Map<String, List<HouseholdMember>> membersByHousehold,
}) {
  final deleted = <String>[];
  final ownerChanges = <OwnerChange>[];
  final left = <String>[];
  final seen = <String>{};
  for (final membership in memberships) {
    final id = membership.householdId;
    if (!membership.isActive || !seen.add(id)) continue;
    final members = membersByHousehold[id];
    if (members == null) return null;
    final others = membersForDisplay([
      for (final member in members)
        if (member.uid != uid) member,
    ]);
    if (others.isEmpty) {
      deleted.add(id);
    } else if (membership.role == HouseholdRole.owner) {
      ownerChanges.add(OwnerChange(householdId: id, candidates: others));
    } else {
      left.add(id);
    }
  }
  return AccountDeletionPlan(
    deletedHouseholdIds: deleted,
    ownerChanges: ownerChanges,
    leftHouseholdIds: left,
  );
}

bool _sameList<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
