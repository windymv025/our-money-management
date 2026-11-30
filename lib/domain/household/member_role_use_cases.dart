import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/members_repository.dart';

/// Gives another member of a household the role [HouseholdRole.editor] or
/// [HouseholdRole.viewer] (FR-6), through the `changeRole` Command of the
/// [HouseholdMembersRepository].
///
/// Fails with [InvalidDataFailure] for [HouseholdRole.owner], without
/// calling the repository (ownership moves only with [TransferOwnership]),
/// and with the repository's failure otherwise.
class ChangeMemberRole {
  /// Creates the use case.
  const new(this._repository);

  final HouseholdMembersRepository _repository;

  /// Gives member [memberUid] of household [householdId] the [role].
  Future<Result<void, Failure>> call({
    required String householdId,
    required String memberUid,
    required HouseholdRole role,
  }) {
    if (role == HouseholdRole.owner) {
      return Future.value(const Err(InvalidDataFailure()));
    }
    return _repository.changeRole(
      householdId: householdId,
      memberUid: memberUid,
      role: role,
    );
  }
}

/// Hands a household over to another member (FR-6): they become the owner
/// and the user an editor (a PRD assumption), through the
/// `transferOwnership` Command of the [HouseholdMembersRepository].
class TransferOwnership {
  /// Creates the use case.
  const new(this._repository);

  final HouseholdMembersRepository _repository;

  /// Hands household [householdId] over to member [memberUid].
  Future<Result<void, Failure>> call({
    required String householdId,
    required String memberUid,
  }) => _repository.transferOwnership(
    householdId: householdId,
    memberUid: memberUid,
  );
}
