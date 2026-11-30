import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/member_exit.dart';

import '../../support/fake_members_repository.dart';

HouseholdMembership _membership(
  String householdId, [
  MemberStatus status = MemberStatus.active,
]) => HouseholdMembership(
  householdId: householdId,
  uid: 'u1',
  role: HouseholdRole.editor,
  status: status,
  membershipId: 'm-$householdId',
);

void main() {
  group('endedHouseholdIdsOf', () {
    for (final status in [MemberStatus.left, MemberStatus.removed]) {
      test('active to ${status.wireName}: that household', () {
        expect(
          endedHouseholdIdsOf(
            [_membership('h1'), _membership('h2')],
            [_membership('h1', status), _membership('h2')],
          ),
          {'h1'},
        );
      });
    }

    test('two that end at once: both', () {
      expect(
        endedHouseholdIdsOf(
          [_membership('h1'), _membership('h2')],
          [
            _membership('h1', MemberStatus.left),
            _membership('h2', MemberStatus.removed),
          ],
        ),
        {'h1', 'h2'},
      );
    });

    test('still active, or a role change: nothing', () {
      expect(
        endedHouseholdIdsOf(
          [_membership('h1')],
          [
            const HouseholdMembership(
              householdId: 'h1',
              uid: 'u1',
              role: HouseholdRole.viewer,
              status: MemberStatus.active,
              membershipId: 'm-h1',
            ),
          ],
        ),
        isEmpty,
      );
    });

    test('a household that is new in next, ended or not: nothing', () {
      expect(
        endedHouseholdIdsOf(
          [_membership('h1')],
          [
            _membership('h1'),
            _membership('h2', MemberStatus.left),
            _membership('h3'),
          ],
        ),
        isEmpty,
      );
    });

    test('ended before already: nothing', () {
      expect(
        endedHouseholdIdsOf(
          [_membership('h1', MemberStatus.left)],
          [_membership('h1', MemberStatus.removed)],
        ),
        isEmpty,
      );
    });

    test('joined again (ended to active): nothing', () {
      expect(
        endedHouseholdIdsOf(
          [_membership('h1', MemberStatus.removed)],
          [_membership('h1')],
        ),
        isEmpty,
      );
    });

    test('a household missing from next (switching, an unreadable one): '
        'nothing', () {
      expect(
        endedHouseholdIdsOf(
          [_membership('h1'), _membership('h2')],
          [_membership('h2')],
        ),
        isEmpty,
      );
    });

    test('null on either side (signed out, first load): nothing', () {
      expect(endedHouseholdIdsOf(null, [_membership('h1')]), isEmpty);
      expect(endedHouseholdIdsOf([_membership('h1')], null), isEmpty);
      expect(endedHouseholdIdsOf(null, null), isEmpty);
    });
  });

  group('leaveOptionOf', () {
    for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
      test('${role.wireName}: leave, alone or not', () {
        expect(leaveOptionOf(role, 3), LeaveOption.leave);
        expect(leaveOptionOf(role, 2), LeaveOption.leave);
        expect(leaveOptionOf(role, 1), LeaveOption.leave);
      });
    }

    test('the owner with others: transfer first', () {
      expect(leaveOptionOf(HouseholdRole.owner, 2), LeaveOption.transferFirst);
      expect(leaveOptionOf(HouseholdRole.owner, 5), LeaveOption.transferFirst);
    });

    test('the owner alone: none', () {
      expect(leaveOptionOf(HouseholdRole.owner, 1), LeaveOption.none);
      expect(leaveOptionOf(HouseholdRole.owner, 0), LeaveOption.none);
    });
  });

  group('use cases', () {
    late FakeMembersRepository repository;

    setUp(() => repository = FakeMembersRepository());
    tearDown(() => repository.dispose());

    test('RemoveMember asks the repository', () async {
      final result = await RemoveMember(repository)(
        householdId: 'h1',
        memberUid: 'uid-lan',
      );

      expect(result, const Ok<void, Failure>(null));
      expect(repository.removals, [(householdId: 'h1', memberUid: 'uid-lan')]);
    });

    test('LeaveHousehold asks the repository', () async {
      final result = await LeaveHousehold(repository)('h1');

      expect(result, const Ok<void, Failure>(null));
      expect(repository.leaves, ['h1']);
    });

    for (final failure in const <Failure>[
      NetworkRequiredFailure(),
      PermissionDeniedFailure(),
      NotFoundFailure(),
      ConflictFailure(),
      SyncRejectedFailure(),
    ]) {
      test('both pass on ${failure.name}', () async {
        repository
          ..removeResult = Err(failure)
          ..leaveResult = Err(failure);
        expect(
          await RemoveMember(repository)(householdId: 'h1', memberUid: 'u2'),
          Err<void, Failure>(failure),
        );
        expect(
          await LeaveHousehold(repository)('h1'),
          Err<void, Failure>(failure),
        );
      });
    }
  });
}
