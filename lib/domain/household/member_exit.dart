import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/members_repository.dart';

/// Removes another member from a household (FR-6), through the
/// `removeMember` Command of the [HouseholdMembersRepository]. Their
/// transactions stay with their name; their private zone is deleted for
/// good.
class RemoveMember {
  /// Creates the use case.
  const new(this._repository);

  final HouseholdMembersRepository _repository;

  /// Removes member [memberUid] from household [householdId].
  Future<Result<void, Failure>> call({
    required String householdId,
    required String memberUid,
  }) =>
      _repository.removeMember(householdId: householdId, memberUid: memberUid);
}

/// Takes the user out of a household (FR-6), through the `leaveHousehold`
/// Command of the [HouseholdMembersRepository]. Their transactions stay;
/// their private zone is deleted for good.
class LeaveHousehold {
  /// Creates the use case.
  const new(this._repository);

  final HouseholdMembersRepository _repository;

  /// Takes the user out of household [householdId].
  Future<Result<void, Failure>> call(String householdId) =>
      _repository.leaveHousehold(householdId);
}

/// What "Rời Hộ" at the end of S21 offers the user.
enum LeaveOption {
  /// The user can leave: a confirm dialog, then `leaveHousehold`.
  leave,

  /// The user is the owner and others are in the household: ownership must
  /// move first, so "Rời Hộ" leads to choosing the new owner.
  transferFirst,

  /// The user is the owner alone: no "Rời Hộ" (deleting the household
  /// comes with Epic 5).
  none,
}

/// The [LeaveOption] of a user with [role] in a household of
/// [activeMemberCount] active members, the user included.
LeaveOption leaveOptionOf(HouseholdRole role, int activeMemberCount) {
  if (role != HouseholdRole.owner) return LeaveOption.leave;
  return activeMemberCount > 1 ? LeaveOption.transferFirst : LeaveOption.none;
}

/// The IDs of the households whose membership was `active` in [previous]
/// and is still there but no longer `active` in [next]: the memberships
/// that just ended (left or removed), on this device or another one.
///
/// Empty when either list is `null` (signed out, or not known yet). A
/// household that is new in [next], or missing from it, never counts, so
/// signing in, switching households and the first load say nothing.
Set<String> endedHouseholdIdsOf(
  List<HouseholdMembership>? previous,
  List<HouseholdMembership>? next,
) {
  if (previous == null || next == null) return <String>{};
  final wasActive = {
    for (final membership in previous)
      if (membership.isActive) membership.householdId,
  };
  return {
    for (final membership in next)
      if (!membership.isActive && wasActive.contains(membership.householdId))
        membership.householdId,
  };
}
