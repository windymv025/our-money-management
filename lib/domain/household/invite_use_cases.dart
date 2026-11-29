import 'dart:math';

import 'package:meta/meta.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart' as ids;
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/invite.dart';
import 'package:our_money/domain/household/members_repository.dart';

/// An invite the server confirmed: what S21 shows and shares.
@immutable
final class CreatedInvite {
  /// Creates the value.
  const new({required this.id, required this.code, required this.role});

  /// The invite's ID.
  final String id;

  /// The code, in its stored form (no dashes). A secret: never logged.
  final String code;

  /// The role the invited person gets.
  final HouseholdRole role;

  @override
  bool operator ==(Object other) =>
      other is CreatedInvite &&
      other.id == id &&
      other.code == code &&
      other.role == role;

  @override
  int get hashCode => Object.hash(id, code, role);

  // The code is a secret: kept out of logs.
  @override
  String toString() => 'CreatedInvite($id, ${role.wireName})';
}

/// Makes an invite to household `householdId` for [HouseholdRole.editor]
/// or [HouseholdRole.viewer] (FR-4): a new UUID v7 and a new random code,
/// written through the [HouseholdMembersRepository], which waits for the
/// server to confirm.
///
/// Fails with [InvalidDataFailure] for [HouseholdRole.owner] (nobody is
/// invited as owner), and with the repository's failure otherwise.
class CreateInvite {
  /// Creates the use case. [newId] (by default the app's UUID v7) and
  /// [random] (by default `Random.secure()`) can be replaced in tests.
  new(this._repository, {String Function()? newId, Random? random})
    : _newId = newId ?? ids.newId,
      _random = random ?? Random.secure();

  final HouseholdMembersRepository _repository;
  final String Function() _newId;
  final Random _random;

  /// Makes the invite for [role], by [createdBy] (the owner's uid).
  Future<Result<CreatedInvite, Failure>> call({
    required String householdId,
    required HouseholdRole role,
    required String createdBy,
  }) async {
    if (role == HouseholdRole.owner) return const Err(InvalidDataFailure());
    final invite = NewInvite(
      householdId: householdId,
      id: _newId(),
      code: generateInviteCode(_random),
      role: role,
      createdBy: createdBy,
    );
    final result = await _repository.createInvite(invite);
    return result.map(
      (_) => CreatedInvite(id: invite.id, code: invite.code, role: role),
    );
  }
}

/// Revokes an invite (FR-4): [WriteAck.confirmed] once the server took it,
/// [WriteAck.queued] while it waits for a connection.
class RevokeInvite {
  /// Creates the use case.
  const new(this._repository);

  final HouseholdMembersRepository _repository;

  /// Revokes invite [inviteId] of household [householdId].
  Future<Result<WriteAck, Failure>> call({
    required String householdId,
    required String inviteId,
  }) => _repository.revokeInvite(householdId: householdId, inviteId: inviteId);
}
