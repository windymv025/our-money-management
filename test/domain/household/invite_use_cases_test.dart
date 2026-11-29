import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/invite.dart';
import 'package:our_money/domain/household/invite_use_cases.dart';

import '../../support/fake_members_repository.dart';

void main() {
  late FakeMembersRepository repository;

  setUp(() => repository = FakeMembersRepository());
  tearDown(() => repository.dispose());

  CreateInvite createInvite() =>
      CreateInvite(repository, newId: () => 'invite-id', random: Random(3));

  group('CreateInvite', () {
    for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
      test('writes a new ${role.wireName} invite and returns it', () async {
        final result = await createInvite()(
          householdId: 'h1',
          role: role,
          createdBy: 'owner-uid',
        );
        final expectedCode = generateInviteCode(Random(3));
        expect(repository.created, [
          NewInvite(
            householdId: 'h1',
            id: 'invite-id',
            code: expectedCode,
            role: role,
            createdBy: 'owner-uid',
          ),
        ]);
        expect(
          result,
          Ok<CreatedInvite, Failure>(
            CreatedInvite(id: 'invite-id', code: expectedCode, role: role),
          ),
        );
      });
    }

    test('refuses the owner role without writing', () async {
      final result = await createInvite()(
        householdId: 'h1',
        role: HouseholdRole.owner,
        createdBy: 'owner-uid',
      );
      expect(result, const Err<CreatedInvite, Failure>(InvalidDataFailure()));
      expect(repository.created, isEmpty);
    });

    for (final failure in const <Failure>[
      NetworkRequiredFailure(),
      PermissionDeniedFailure(),
      SyncRejectedFailure(),
    ]) {
      test('passes on ${failure.name}', () async {
        repository.createResult = (_) => Err(failure);
        final result = await createInvite()(
          householdId: 'h1',
          role: HouseholdRole.editor,
          createdBy: 'owner-uid',
        );
        expect(result, Err<CreatedInvite, Failure>(failure));
      });
    }

    test('by default makes a UUID v7 and a new code every time', () async {
      final useCase = CreateInvite(repository);
      for (var i = 0; i < 2; i++) {
        await useCase(
          householdId: 'h1',
          role: HouseholdRole.viewer,
          createdBy: 'owner-uid',
        );
      }
      final [first, second] = repository.created;
      expect(first.id, matches(RegExp('^[0-9a-f-]{14}7')));
      expect(first.id, isNot(second.id));
      expect(first.code, isNot(second.code));
      expect(first.code, hasLength(inviteCodeLength));
    });
  });

  group('RevokeInvite', () {
    test('revokes the invite and returns the acknowledgement', () async {
      repository.revokeResult = const Ok(WriteAck.queued);
      final result = await RevokeInvite(repository)(
        householdId: 'h1',
        inviteId: 'i1',
      );
      expect(result, const Ok<WriteAck, Failure>(WriteAck.queued));
      expect(repository.revoked, [(householdId: 'h1', inviteId: 'i1')]);
    });

    test('passes on a failure', () async {
      repository.revokeResult = const Err(PermissionDeniedFailure());
      final result = await RevokeInvite(repository)(
        householdId: 'h1',
        inviteId: 'i1',
      );
      expect(result, const Err<WriteAck, Failure>(PermissionDeniedFailure()));
    });
  });

  test('CreatedInvite keeps its code out of logs', () {
    const invite = CreatedInvite(
      id: 'i1',
      code: 'ABCDEFGHJKMNPQRSTVWXYZ012345',
      role: HouseholdRole.editor,
    );
    expect(invite.toString(), isNot(contains('ABCD')));
  });
}
