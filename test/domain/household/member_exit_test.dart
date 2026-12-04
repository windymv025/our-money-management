import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/member_exit.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';

import '../../support/fake_members_repository.dart';
import '../../support/ledger_fixtures.dart';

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

/// The membership of [householdId] whose household was deleted (Story 5.3).
HouseholdMembership _deleted(String householdId) => HouseholdMembership(
  householdId: householdId,
  uid: 'u1',
  role: HouseholdRole.editor,
  status: MemberStatus.active,
  membershipId: 'm-$householdId',
  householdDeleted: true,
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

    test('a household deleted (Story 5.3): that household', () {
      expect(
        endedHouseholdIdsOf(
          [_membership('h1'), _membership('h2')],
          [_deleted('h1'), _membership('h2')],
        ),
        {'h1'},
      );
    });
  });

  group('deletedHouseholdIdsOf (Story 5.3)', () {
    test('active, then household_deleted_at on another device: deleted', () {
      expect(
        deletedHouseholdIdsOf(
          [_membership('h1'), _membership('h2')],
          [_deleted('h1'), _membership('h2')],
        ),
        {'h1'},
      );
    });

    test('active, then gone (offline through the deletion): deleted', () {
      expect(
        deletedHouseholdIdsOf(
          [_membership('h1'), _membership('h2')],
          [_membership('h2')],
        ),
        {'h1'},
      );
      expect(deletedHouseholdIdsOf([_membership('h1')], const []), {'h1'});
    });

    test('left or removed: not deleted', () {
      expect(
        deletedHouseholdIdsOf(
          [_membership('h1'), _membership('h2')],
          [
            _membership('h1', MemberStatus.left),
            _membership('h2', MemberStatus.removed),
          ],
        ),
        isEmpty,
      );
    });

    test('ended or deleted before already: nothing', () {
      expect(
        deletedHouseholdIdsOf(
          [_membership('h1', MemberStatus.left), _deleted('h2')],
          [_deleted('h2')],
        ),
        isEmpty,
      );
    });

    test('still active, or new in next: nothing', () {
      expect(
        deletedHouseholdIdsOf(
          [_membership('h1')],
          [_membership('h1'), _deleted('h3')],
        ),
        isEmpty,
      );
    });

    test('first load (previous null) or signed out (next null): nothing', () {
      expect(deletedHouseholdIdsOf(null, [_deleted('h1')]), isEmpty);
      expect(deletedHouseholdIdsOf(null, const []), isEmpty);
      expect(deletedHouseholdIdsOf([_membership('h1')], null), isEmpty);
      expect(deletedHouseholdIdsOf(null, null), isEmpty);
    });
  });

  group('householdDataCountsOf (Story 5.3)', () {
    test('counts the transactions that show and the accounts not deleted', () {
      final deletedAt = DateTime.utc(2026, 11, 30);
      final snapshot = LedgerSnapshot(
        accounts: [
          account('A'),
          account('B'),
          account('C', deletedAt: deletedAt),
        ],
        transactions: [
          expense('t1', amount: vnd(1000)),
          income('t2', amount: vnd(5000)),
          expense('t3', amount: vnd(2000), deletedAt: deletedAt),
          expense('t4', amount: vnd(300), feeOf: 't1'),
          // The fee of a deleted transaction does not show.
          expense('t5', amount: vnd(100), feeOf: 't3'),
          // Its account was deleted: it does not show.
          expense('t6', amount: vnd(700), account: owned('C')),
        ],
      );

      expect(householdDataCountsOf(snapshot), (transactions: 3, accounts: 2));
    });

    test('an empty ledger: zero', () {
      expect(householdDataCountsOf(LedgerSnapshot()), (
        transactions: 0,
        accounts: 0,
      ));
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

    test('the owner alone: leaving is deleting the household', () {
      expect(
        leaveOptionOf(HouseholdRole.owner, 1),
        LeaveOption.deleteHousehold,
      );
      expect(
        leaveOptionOf(HouseholdRole.owner, 0),
        LeaveOption.deleteHousehold,
      );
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

    test('DeleteHousehold asks the repository', () async {
      final result = await DeleteHousehold(repository)('h1');

      expect(result, const Ok<void, Failure>(null));
      expect(repository.deletions, ['h1']);
    });

    test('DeleteHousehold passes on a sign-in that is too old', () async {
      repository.deleteResult = (_) => const Err(RecentSignInRequiredFailure());
      expect(
        await DeleteHousehold(repository)('h1'),
        const Err<void, Failure>(RecentSignInRequiredFailure()),
      );
    });

    for (final failure in const <Failure>[
      NetworkRequiredFailure(),
      PermissionDeniedFailure(),
      NotFoundFailure(),
      ConflictFailure(),
      SyncRejectedFailure(),
    ]) {
      test('all pass on ${failure.name}', () async {
        repository
          ..removeResult = Err(failure)
          ..leaveResult = Err(failure)
          ..deleteResult = (_) => Err(failure);
        expect(
          await DeleteHousehold(repository)('h1'),
          Err<void, Failure>(failure),
        );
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
