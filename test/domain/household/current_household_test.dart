import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/household/current_household.dart';
import 'package:our_money/domain/household/household.dart';

HouseholdMembership _membership(
  String householdId, {
  MemberStatus status = MemberStatus.active,
}) => HouseholdMembership(
  householdId: householdId,
  uid: 'u1',
  role: HouseholdRole.owner,
  status: status,
  membershipId: 'm-$householdId',
);

void main() {
  test('no membership gives no household', () {
    expect(currentHouseholdIdOf(const []), isNull);
  });

  test('only memberships that ended give no household', () {
    expect(
      currentHouseholdIdOf([
        _membership(
          '019a0000-0000-7000-8000-000000000001',
          status: MemberStatus.left,
        ),
        _membership(
          '019a0000-0000-7000-8000-000000000002',
          status: MemberStatus.removed,
        ),
      ]),
      isNull,
    );
  });

  test('the newest active household wins (largest UUID v7)', () {
    const older = '019a0000-0000-7000-8000-000000000001';
    const newer = '019b0000-0000-7000-8000-000000000001';
    const newestLeft = '019c0000-0000-7000-8000-000000000001';
    expect(
      currentHouseholdIdOf([
        _membership(newer),
        _membership(newestLeft, status: MemberStatus.left),
        _membership(older),
      ]),
      newer,
    );
  });

  group('preferred', () {
    const older = '019a0000-0000-7000-8000-000000000001';
    const newer = '019b0000-0000-7000-8000-000000000001';

    test('an active preferred household wins over a newer one', () {
      expect(
        currentHouseholdIdOf([
          _membership(newer),
          _membership(older),
        ], preferred: older),
        older,
      );
    });

    test('a preferred household whose membership ended is skipped', () {
      expect(
        currentHouseholdIdOf([
          _membership(newer),
          _membership(older, status: MemberStatus.left),
        ], preferred: older),
        newer,
      );
    });

    test('a preferred household without a membership is skipped', () {
      expect(
        currentHouseholdIdOf([_membership(older)], preferred: newer),
        older,
      );
      expect(currentHouseholdIdOf(const [], preferred: newer), isNull);
    });

    test('no preferred household keeps the newest one', () {
      expect(
        currentHouseholdIdOf([_membership(older), _membership(newer)]),
        newer,
      );
    });
  });
}
