import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/member_role_use_cases.dart';

import '../../support/fake_members_repository.dart';

void main() {
  late FakeMembersRepository repository;

  setUp(() => repository = FakeMembersRepository());
  tearDown(() => repository.dispose());

  group('ChangeMemberRole', () {
    for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
      test('asks the repository for ${role.wireName}', () async {
        final result = await ChangeMemberRole(repository)(
          householdId: 'h1',
          memberUid: 'uid-lan',
          role: role,
        );

        expect(result, const Ok<void, Failure>(null));
        expect(repository.roleChanges, [
          (householdId: 'h1', memberUid: 'uid-lan', role: role),
        ]);
      });
    }

    test('refuses the owner role without calling the repository', () async {
      final result = await ChangeMemberRole(repository)(
        householdId: 'h1',
        memberUid: 'uid-lan',
        role: HouseholdRole.owner,
      );

      expect(result, const Err<void, Failure>(InvalidDataFailure()));
      expect(repository.roleChanges, isEmpty);
      expect(repository.transfers, isEmpty);
    });

    for (final failure in const <Failure>[
      NetworkRequiredFailure(),
      PermissionDeniedFailure(),
      NotFoundFailure(),
      ConflictFailure(),
      SyncRejectedFailure(),
    ]) {
      test('passes on ${failure.name}', () async {
        repository.changeRoleResult = Err(failure);
        final result = await ChangeMemberRole(repository)(
          householdId: 'h1',
          memberUid: 'uid-lan',
          role: HouseholdRole.viewer,
        );
        expect(result, Err<void, Failure>(failure));
      });
    }
  });

  group('TransferOwnership', () {
    test('asks the repository', () async {
      final result = await TransferOwnership(repository)(
        householdId: 'h1',
        memberUid: 'uid-lan',
      );

      expect(result, const Ok<void, Failure>(null));
      expect(repository.transfers, [(householdId: 'h1', memberUid: 'uid-lan')]);
      expect(repository.roleChanges, isEmpty);
    });

    for (final failure in const <Failure>[
      NetworkRequiredFailure(),
      PermissionDeniedFailure(),
      NotFoundFailure(),
      ConflictFailure(),
      SyncRejectedFailure(),
    ]) {
      test('passes on ${failure.name}', () async {
        repository.transferResult = Err(failure);
        final result = await TransferOwnership(repository)(
          householdId: 'h1',
          memberUid: 'uid-lan',
        );
        expect(result, Err<void, Failure>(failure));
      });
    }
  });
}
