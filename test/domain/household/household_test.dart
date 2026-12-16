import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/permissions.dart';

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

    test('reads household_deleted_at: deleted and not active (Story 5.3)', () {
      final membership = householdMembershipFrom(
        householdId: 'h1',
        data: {..._member(), 'household_deleted_at': DateTime.utc(2026, 12)},
      );
      expect(membership!.householdDeleted, isTrue);
      expect(membership.status, MemberStatus.active);
      expect(membership.isActive, isFalse);
      expect(membership.toString(), contains('household_deleted'));
      expect(
        membership,
        isNot(householdMembershipFrom(householdId: 'h1', data: _member())),
      );
    });

    test('no household_deleted_at, or null: not deleted', () {
      for (final data in [
        _member(),
        {..._member(), 'household_deleted_at': null},
      ]) {
        final membership = householdMembershipFrom(
          householdId: 'h1',
          data: data,
        );
        expect(membership!.householdDeleted, isFalse, reason: '$data');
        expect(membership.isActive, isTrue);
      }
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
      Map<String, Object?>? display,
    }) => currentHouseholdFrom(
      householdId: 'h1',
      household: household,
      member: member,
      period: period,
      currency: currency,
      display: display,
    );

    test('subcategories are on unless settings/display turns them off '
        '(Story 3.6)', () {
      expect(read()!.subcategoriesEnabled, isTrue);
      for (final display in <Map<String, Object?>>[
        const {},
        const {'subcategories_enabled': null},
        const {'subcategories_enabled': 'false'},
        const {'subcategories_enabled': 0},
        const {'subcategories_enabled': true},
      ]) {
        expect(
          read(display: display)!.subcategoriesEnabled,
          isTrue,
          reason: '$display',
        );
      }
      final off = read(display: const {'subcategories_enabled': false})!;
      expect(off.subcategoriesEnabled, isFalse);
      // Part of equality, so a change reaches the screens.
      expect(off, isNot(read()));
      expect(off.hashCode, isNot(read()!.hashCode));
    });

    test('createdAt is the DateTime of created_at, otherwise null '
        '(Story 17.4)', () {
      final created = DateTime.utc(2026, 12);
      final household = <String, Object?>{
        'name': 'Nhà Minh',
        'created_at': created,
      };
      expect(read(household: household)!.createdAt, created);
      for (final value in <Object?>[null, '2026-12-01', 5]) {
        expect(
          read(household: {...household, 'created_at': value})!.createdAt,
          isNull,
          reason: '$value',
        );
      }
      expect(read(household: household), isNot(read()));
    });

    test('carry-over is off unless settings/display turns it on '
        '(Story 8.4)', () {
      expect(read()!.carryOverEnabled, isFalse);
      for (final display in <Map<String, Object?>>[
        const {},
        const {'carry_over_enabled': null},
        const {'carry_over_enabled': 'true'},
        const {'carry_over_enabled': 1},
        const {'carry_over_enabled': false},
      ]) {
        expect(
          read(display: display)!.carryOverEnabled,
          isFalse,
          reason: '$display',
        );
      }
      final on = read(display: const {'carry_over_enabled': true})!;
      expect(on.carryOverEnabled, isTrue);
      expect(on.subcategoriesEnabled, isTrue);
      expect(on, isNot(read()));
      expect(on.hashCode, isNot(read()!.hashCode));
    });

    test('reads week_start_day from settings/period; Monday when missing or '
        'unknown (Story 4.1)', () {
      expect(read()!.weekStartDay, DateTime.monday);
      for (var day = DateTime.monday; day <= DateTime.sunday; day++) {
        expect(
          read(period: {'start_day': 5, 'week_start_day': day})!.weekStartDay,
          day,
        );
      }
      for (final value in <Object?>[null, 0, 8, -1, 1.0, 7.5, '7', true]) {
        final household = read(
          period: {'start_day': 5, 'week_start_day': value},
        )!;
        expect(household.weekStartDay, DateTime.monday, reason: '$value');
        expect(household.periodStartDay, 5, reason: '$value');
      }
      expect(read(period: null)!.weekStartDay, DateTime.monday);
      // An unknown start_day does not change a known week_start_day.
      expect(
        read(period: const {'start_day': 0, 'week_start_day': 7})!.weekStartDay,
        DateTime.sunday,
      );
      // Part of equality, so a change reaches the screens.
      final sunday = read(period: const {'start_day': 5, 'week_start_day': 7})!;
      expect(sunday, isNot(read()));
      expect(sunday.hashCode, isNot(read()!.hashCode));
    });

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

    test('reads write_locked: on only when it is true', () {
      for (final (value, locked) in <(Object?, bool)>[
        (true, true),
        (false, false),
        (null, false),
        ('true', false),
        (1, false),
      ]) {
        final household = read(
          member: {'role': 'editor', 'status': 'active', 'write_locked': value},
        )!;
        expect(household.writeLocked, locked, reason: '$value');
      }
      expect(read()!.writeLocked, isFalse);
    });

    test('a locked editor reads the book and buys a plan, nothing more', () {
      final household = read(
        member: const {
          'role': 'editor',
          'status': 'active',
          'write_locked': true,
        },
      )!;
      expect(household.access, HouseholdAccess.lockedEditor);
      expect(
        {
          for (final permission in HouseholdPermission.values)
            if (household.can(permission)) permission,
        },
        {HouseholdPermission.readBook, HouseholdPermission.buyPlan},
      );
    });

    test('write_locked on an owner or a viewer changes nothing', () {
      for (final (role, access) in [
        ('owner', HouseholdAccess.owner),
        ('viewer', HouseholdAccess.viewer),
      ]) {
        final household = read(
          member: {'role': role, 'status': 'active', 'write_locked': true},
        )!;
        expect(household.access, access, reason: role);
      }
    });

    test('the role never comes from owner_uid', () {
      final household = read(
        household: const {
          'name': 'Nhà Minh',
          'owner_uid': 'me',
          'deleted_at': null,
        },
        member: const {'uid': 'me', 'role': 'viewer', 'status': 'active'},
      )!;
      expect(household.role, HouseholdRole.viewer);
      expect(household.can(HouseholdPermission.manageMembers), isFalse);
      expect(
        household.can(HouseholdPermission.manageAccountsAndCategories),
        isFalse,
      );
    });

    test('write_locked is part of equality', () {
      const unlocked = CurrentHousehold(
        id: 'h1',
        name: 'Nhà Minh',
        role: HouseholdRole.editor,
      );
      const locked = CurrentHousehold(
        id: 'h1',
        name: 'Nhà Minh',
        role: HouseholdRole.editor,
        writeLocked: true,
      );
      expect(locked, isNot(unlocked));
    });

    test('the name stays out of logs', () {
      expect(read().toString(), isNot(contains('Nhà Minh')));
    });
  });
}
