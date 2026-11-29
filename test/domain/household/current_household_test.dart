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

  group('lastUsed', () {
    const oldest = '019a0000-0000-7000-8000-000000000001';
    const middle = '019b0000-0000-7000-8000-000000000001';
    const newest = '019c0000-0000-7000-8000-000000000001';
    final all = [_membership(oldest), _membership(middle), _membership(newest)];

    test('an active household used last wins over the newest one', () {
      expect(currentHouseholdIdOf(all, lastUsed: oldest), oldest);
      expect(currentHouseholdIdOf(all.reversed, lastUsed: middle), middle);
    });

    test('the preferred household wins over the one used last', () {
      expect(
        currentHouseholdIdOf(all, preferred: middle, lastUsed: oldest),
        middle,
      );
      expect(
        currentHouseholdIdOf(all.reversed, preferred: middle, lastUsed: oldest),
        middle,
      );
    });

    test('the one used last wins when the preferred one is not active', () {
      expect(
        currentHouseholdIdOf(
          [
            _membership(oldest),
            _membership(middle, status: MemberStatus.removed),
            _membership(newest),
          ],
          preferred: middle,
          lastUsed: oldest,
        ),
        oldest,
      );
    });

    test('a household used last whose membership ended gives the newest', () {
      expect(
        currentHouseholdIdOf([
          _membership(oldest, status: MemberStatus.left),
          _membership(middle),
        ], lastUsed: oldest),
        middle,
      );
    });

    test('an unknown household used last gives the newest', () {
      expect(currentHouseholdIdOf(all, lastUsed: 'not-a-household'), newest);
      expect(currentHouseholdIdOf(const [], lastUsed: oldest), isNull);
    });
  });
}
