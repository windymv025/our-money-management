import 'package:our_money/domain/household/household.dart';

/// What a member may do in a household (FR-5). The UI asks
/// `CurrentHousehold.can`, built on [householdCan];
/// the server applies the same table in `firestore.rules` and in the
/// Commands (`functions/src/command/household_access.ts`). All three are
/// checked against `test/fixtures/role_permissions.json`.
enum HouseholdPermission {
  /// Đọc sổ: read the household's book, members, categories and settings;
  /// never another member's private zone (FR-13).
  readBook('read_book'),

  /// Ghi Giao dịch: record, edit and delete transactions.
  recordTransactions('record_transactions'),

  /// Quản lý Tài khoản tiền, Quỹ chung, Danh mục, and the household
  /// settings (AD-6: the owner writes `settings`).
  manageAccountsAndCategories('manage_accounts_and_categories'),

  /// Tạo, sửa Tài khoản riêng của mình.
  manageOwnPrivateFunds('manage_own_private_funds'),

  /// Mời, xoá Thành viên, change roles and hand over ownership.
  manageMembers('manage_members'),

  /// Mua Gói (P3).
  buyPlan('buy_plan');

  new(this.wireName);

  /// The code of the permission in the shared fixture and on the server.
  final String wireName;
}

/// The effective role of a member: [HouseholdRole] plus the
/// `write_locked` flag, which only means something for an editor.
enum HouseholdAccess {
  /// Chủ hộ.
  owner('owner'),

  /// Người ghi.
  editor('editor'),

  /// Người ghi tạm khoá: an editor with `write_locked == true`.
  lockedEditor('locked_editor'),

  /// Người xem.
  viewer('viewer');

  new(this.wireName);

  /// The code of the effective role in the shared fixture and on the
  /// server.
  final String wireName;
}

/// The effective role of a member with [role] and `write_locked`
/// [writeLocked]. Only an editor can be locked; the flag on an owner or a
/// viewer changes nothing.
HouseholdAccess householdAccessOf(
  HouseholdRole role, {
  required bool writeLocked,
}) => switch (role) {
  HouseholdRole.owner => HouseholdAccess.owner,
  HouseholdRole.editor =>
    writeLocked ? HouseholdAccess.lockedEditor : HouseholdAccess.editor,
  HouseholdRole.viewer => HouseholdAccess.viewer,
};

/// The permissions of [access], the FR-5 table written out row by row.
Set<HouseholdPermission> permissionsOf(HouseholdAccess access) =>
    switch (access) {
      HouseholdAccess.owner => const {
        HouseholdPermission.readBook,
        HouseholdPermission.recordTransactions,
        HouseholdPermission.manageAccountsAndCategories,
        HouseholdPermission.manageOwnPrivateFunds,
        HouseholdPermission.manageMembers,
        HouseholdPermission.buyPlan,
      },
      // An editor does not manage categories [ASSUMPTION].
      HouseholdAccess.editor => const {
        HouseholdPermission.readBook,
        HouseholdPermission.recordTransactions,
        HouseholdPermission.manageOwnPrivateFunds,
        HouseholdPermission.buyPlan,
      },
      HouseholdAccess.lockedEditor => const {
        HouseholdPermission.readBook,
        HouseholdPermission.buyPlan,
      },
      HouseholdAccess.viewer => const {HouseholdPermission.readBook},
    };

/// Whether a member with [role] and `write_locked` [writeLocked] has
/// [permission].
bool householdCan(
  HouseholdRole role,
  HouseholdPermission permission, {
  required bool writeLocked,
}) =>
    permissionsOf(householdAccessOf(role, writeLocked: writeLocked))
        .contains(permission);
