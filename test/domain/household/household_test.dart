import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/household/household.dart';

Map<String, Object?> _member({
  Object? uid = 'u1',
  Object? role = 'owner',
  Object? status = 'active',
  Object? membershipId = 'm1',
}) => {
  'uid': uid,
  'role': role,
  'status': status,
  'membership_id': membershipId,
  'display_name': 'Minh',
};

void main() {
  group('HouseholdRole', () {
    test('reads the three wire codes and nothing else', () {
      expect(HouseholdRole.fromWire('owner'), HouseholdRole.owner);
      expect(HouseholdRole.fromWire('editor'), HouseholdRole.editor);
      expect(HouseholdRole.fromWire('viewer'), HouseholdRole.viewer);
      for (final value in [null, '', 'Owner', 'admin', 1, true]) {
        expect(HouseholdRole.fromWire(value), isNull, reason: '$value');
      }
    });
  });

  group('MemberStatus', () {
    test('reads the three wire codes and nothing else', () {
      expect(MemberStatus.fromWire('active'), MemberStatus.active);
      expect(MemberStatus.fromWire('left'), MemberStatus.left);
      expect(MemberStatus.fromWire('removed'), MemberStatus.removed);
      for (final value in [null, '', 'Active', 'deleted', 0]) {
        expect(MemberStatus.fromWire(value), isNull, reason: '$value');
      }
    });
  });

  group('householdMembershipFrom', () {
    test('reads a member document', () {
      final membership = householdMembershipFrom(
        householdId: 'h1',
        data: _member(),
      );
      expect(
        membership,
        const HouseholdMembership(
          householdId: 'h1',
          uid: 'u1',
          role: HouseholdRole.owner,
          status: MemberStatus.active,
          membershipId: 'm1',
        ),
      );
      expect(membership!.isActive, isTrue);
    });

    test('keeps a membership that ended, as not active', () {
      final membership = householdMembershipFrom(
        householdId: 'h1',
        data: _member(role: 'editor', status: 'left'),
      );
      expect(membership!.status, MemberStatus.left);
      expect(membership.isActive, isFalse);
    });

    test('unknown or missing data gives null', () {
      for (final data in [
        _member(uid: null),
        _member(uid: ''),
        _member(uid: 7),
        _member(role: 'admin'),
        _member(role: null),
        _member(status: 'paused'),
        _member(status: null),
        _member(membershipId: null),
        _member(membershipId: ''),
        <String, Object?>{},
      ]) {
        expect(
          householdMembershipFrom(householdId: 'h1', data: data),
          isNull,
          reason: '$data',
        );
      }
      expect(householdMembershipFrom(householdId: '', data: _member()), isNull);
    });
  });

  group('currentHouseholdFrom', () {
    CurrentHousehold? read({
      Map<String, Object?>? household = const {
        'name': 'Nhà Minh',
        'deleted_at': null,
      },
      Map<String, Object?>? member = const {
        'role': 'editor',
        'status': 'active',
      },
      Map<String, Object?>? period = const {'start_day': 5},
      Map<String, Object?>? currency = const {'main_currency': 'USD'},
    }) => currentHouseholdFrom(
      householdId: 'h1',
      household: household,
      member: member,
      period: period,
      currency: currency,
    );

    test('reads the household, the role and both settings', () {
      expect(
        read(),
        const CurrentHousehold(
          id: 'h1',
          name: 'Nhà Minh',
          role: HouseholdRole.editor,
          periodStartDay: 5,
          mainCurrency: 'USD',
        ),
      );
    });

    test('settings that are missing or unknown give the defaults', () {
      for (final (period, currency)
          in <(Map<String, Object?>?, Map<String, Object?>?)>[
            (null, null),
            (const {}, const {}),
            (const {'start_day': 0}, const {'main_currency': 'JPY'}),
            (const {'start_day': 29}, const {'main_currency': null}),
            (const {'start_day': 5.0}, const {'main_currency': 1}),
            (const {'start_day': '5'}, const {'main_currency': 'vnd'}),
          ]) {
        final household = read(period: period, currency: currency)!;
        expect(household.periodStartDay, 1, reason: '$period');
        expect(household.mainCurrency, 'VND', reason: '$currency');
      }
    });

    test('a household that cannot be shown gives null', () {
      expect(read(household: null), isNull);
      expect(read(member: null), isNull);
      expect(read(household: const {'name': ''}), isNull);
      expect(read(household: const {'name': '   '}), isNull);
      expect(read(household: const {'name': 3}), isNull);
      expect(
        read(household: const {'name': 'Nhà Minh', 'deleted_at': 1}),
        isNull,
      );
      expect(read(member: const {'role': 'boss', 'status': 'active'}), isNull);
      expect(read(member: const {'role': 'owner', 'status': 'left'}), isNull);
      expect(read(member: const {'role': 'owner'}), isNull);
    });

    test('the name stays out of logs', () {
      expect(read().toString(), isNot(contains('Nhà Minh')));
    });
  });
}
