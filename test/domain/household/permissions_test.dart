import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/permissions.dart';

/// The FR-5 table shared with the Commands and the rules tests: the
/// permission codes in order, and the permissions of each effective role.
({List<String> permissions, Map<String, Set<String>> access}) _loadFixture() {
  final json = jsonDecode(
    File('test/fixtures/role_permissions.json').readAsStringSync(),
  ) as Map<String, Object?>;
  final access = json['access']! as Map<String, Object?>;
  return (
    permissions: (json['permissions']! as List<Object?>).cast<String>(),
    access: {
      for (final MapEntry(:key, :value) in access.entries)
        key: (value! as List<Object?>).cast<String>().toSet(),
    },
  );
}

void main() {
  final fixture = _loadFixture();

  group('permissionsOf', () {
    test('the fixture lists every permission and effective role', () {
      expect(
        fixture.permissions,
        HouseholdPermission.values.map((p) => p.wireName).toList(),
      );
      expect(
        fixture.access.keys.toSet(),
        HouseholdAccess.values.map((a) => a.wireName).toSet(),
      );
    });

    for (final access in HouseholdAccess.values) {
      for (final permission in HouseholdPermission.values) {
        final expected = fixture.access[access.wireName]!.contains(
          permission.wireName,
        );
        test('${access.wireName} × ${permission.wireName}: $expected', () {
          expect(permissionsOf(access).contains(permission), expected);
        });
      }
    }

    test('an editor does not manage categories', () {
      expect(
        permissionsOf(HouseholdAccess.editor)
            .contains(HouseholdPermission.manageAccountsAndCategories),
        isFalse,
      );
    });
  });

  group('householdAccessOf', () {
    test('write_locked only locks an editor', () {
      for (final (role, writeLocked, access) in [
        (HouseholdRole.owner, false, HouseholdAccess.owner),
        (HouseholdRole.owner, true, HouseholdAccess.owner),
        (HouseholdRole.editor, false, HouseholdAccess.editor),
        (HouseholdRole.editor, true, HouseholdAccess.lockedEditor),
        (HouseholdRole.viewer, false, HouseholdAccess.viewer),
        (HouseholdRole.viewer, true, HouseholdAccess.viewer),
      ]) {
        expect(
          householdAccessOf(role, writeLocked: writeLocked),
          access,
          reason: '${role.wireName}, write_locked: $writeLocked',
        );
      }
    });
  });

  group('householdCan', () {
    test('follows the table for every role and lock', () {
      for (final role in HouseholdRole.values) {
        for (final writeLocked in [false, true]) {
          final access = householdAccessOf(role, writeLocked: writeLocked);
          for (final permission in HouseholdPermission.values) {
            expect(
              householdCan(role, permission, writeLocked: writeLocked),
              fixture.access[access.wireName]!.contains(permission.wireName),
              reason:
                  '${role.wireName}, write_locked: $writeLocked, '
                  '${permission.wireName}',
            );
          }
        }
      }
    });

    test('the role comes from the member document, not owner_uid', () {
      final household = currentHouseholdFrom(
        householdId: 'h1',
        household: const {'name': 'Nhà Minh', 'owner_uid': 'me'},
        member: const {'uid': 'me', 'role': 'viewer', 'status': 'active'},
      )!;
      expect(household.access, HouseholdAccess.viewer);
      for (final permission in HouseholdPermission.values) {
        expect(
          household.can(permission),
          permission == HouseholdPermission.readBook,
          reason: permission.wireName,
        );
      }
    });

    test('a locked editor and a viewer may not record transactions', () {
      expect(
        householdCan(
          HouseholdRole.editor,
          HouseholdPermission.recordTransactions,
          writeLocked: true,
        ),
        isFalse,
      );
      expect(
        householdCan(
          HouseholdRole.viewer,
          HouseholdPermission.recordTransactions,
          writeLocked: false,
        ),
        isFalse,
      );
      expect(
        householdCan(
          HouseholdRole.editor,
          HouseholdPermission.recordTransactions,
          writeLocked: false,
        ),
        isTrue,
      );
    });
  });
}
