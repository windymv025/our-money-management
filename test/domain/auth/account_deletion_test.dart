import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/auth/account_deletion.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';

import '../../support/fake_account_repository.dart';

const String _me = 'uid-me';

HouseholdMembership _membership(
  String householdId, {
  HouseholdRole role = HouseholdRole.owner,
  MemberStatus status = MemberStatus.active,
  bool householdDeleted = false,
}) => HouseholdMembership(
  householdId: householdId,
  uid: _me,
  role: role,
  status: status,
  membershipId: 'm-$householdId',
  householdDeleted: householdDeleted,
);

HouseholdMember _member(
  String uid,
  HouseholdRole role, {
  MemberStatus status = MemberStatus.active,
  String? name,
}) => HouseholdMember(uid: uid, role: role, status: status, displayName: name);

void main() {
  group('accountDeletionPlanOf', () {
    final me = _member(_me, HouseholdRole.owner);
    final lan = _member('uid-lan', HouseholdRole.editor, name: 'Lan');
    final viewer = _member('uid-viewer', HouseholdRole.viewer);
    final gone = _member(
      'uid-gone',
      HouseholdRole.editor,
      status: MemberStatus.left,
      name: 'Hùng',
    );

    test('alone: deleted; owner with others: a new owner among the other '
        'active members; editor: only left', () {
      final plan = accountDeletionPlanOf(
        uid: _me,
        memberships: [
          _membership('alone'),
          _membership('owned'),
          _membership('member', role: HouseholdRole.editor),
        ],
        membersByHousehold: {
          'alone': [me, gone],
          'owned': [me, viewer, lan, gone],
          'member': [_member(_me, HouseholdRole.editor), lan],
        },
      );

      expect(
        plan,
        AccountDeletionPlan(
          deletedHouseholdIds: const ['alone'],
          ownerChanges: [
            // As S21 lists them: the editor before the viewer.
            OwnerChange(householdId: 'owned', candidates: [lan, viewer]),
          ],
          leftHouseholdIds: const ['member'],
        ),
      );
    });

    test('an editor alone in a household deletes it too', () {
      final plan = accountDeletionPlanOf(
        uid: _me,
        memberships: [_membership('h', role: HouseholdRole.editor)],
        membersByHousehold: {
          'h': [_member(_me, HouseholdRole.editor), gone],
        },
      );

      expect(plan?.deletedHouseholdIds, ['h']);
    });

    test('ended or deleted memberships are left out, and so are their '
        'members', () {
      final plan = accountDeletionPlanOf(
        uid: _me,
        memberships: [
          _membership('left', status: MemberStatus.left),
          _membership('deleted', householdDeleted: true),
        ],
        membersByHousehold: const {},
      );

      expect(plan, const AccountDeletionPlan());
    });

    test('null while the members of an active household are not known', () {
      expect(
        accountDeletionPlanOf(
          uid: _me,
          memberships: [_membership('a'), _membership('b')],
          membersByHousehold: {
            'a': [me],
          },
        ),
        isNull,
      );
    });

    test('a household listed twice counts once', () {
      final plan = accountDeletionPlanOf(
        uid: _me,
        memberships: [_membership('a'), _membership('a')],
        membersByHousehold: {
          'a': [me],
        },
      );

      expect(plan?.deletedHouseholdIds, ['a']);
    });

    test('toString keeps names out', () {
      final change = OwnerChange(householdId: 'h', candidates: [lan]);
      expect(change.toString(), isNot(contains('Lan')));
      expect(
        AccountDeletionPlan(ownerChanges: [change]).toString(),
        isNot(contains('Lan')),
      );
    });
  });

  group('DeleteAccount', () {
    test(
      'sends the new owners to the repository, and its answer back',
      () async {
        final repository = FakeAccountRepository()
          ..result = (_) => const Err(NetworkRequiredFailure());

        final result = await DeleteAccount(repository)({'h': 'uid-lan'});

        expect(repository.calls, [
          {'h': 'uid-lan'},
        ]);
        expect(result, const Err<void, Failure>(NetworkRequiredFailure()));
      },
    );
  });
}
