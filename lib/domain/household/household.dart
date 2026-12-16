import 'package:meta/meta.dart';
import 'package:our_money/domain/household/create_household.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/period/period.dart';

/// The role of a member in a household, read only from
/// `members/{uid}.role` (AD-6), never from `owner_uid`.
enum HouseholdRole {
  /// Chủ hộ: manages the household, its members and its settings.
  owner('owner'),

  /// Người ghi: records transactions.
  editor('editor'),

  /// Người xem: reads only.
  viewer('viewer');

  new(this.wireName);

  /// The value stored in `members/{uid}.role`.
  final String wireName;

  /// The role stored as [value], or `null` when [value] is not one.
  static HouseholdRole? fromWire(Object? value) {
    for (final role in values) {
      if (role.wireName == value) return role;
    }
    return null;
  }
}

/// Whether a membership is current (AD-23).
enum MemberStatus {
  /// A current member.
  active('active'),

  /// The member left the household.
  left('left'),

  /// The owner removed the member.
  removed('removed');

  new(this.wireName);

  /// The value stored in `members/{uid}.status`.
  final String wireName;

  /// The status stored as [value], or `null` when [value] is not one.
  static MemberStatus? fromWire(Object? value) {
    for (final status in values) {
      if (status.wireName == value) return status;
    }
    return null;
  }
}

/// One `households/{hid}/members/{uid}` document of the signed-in user,
/// found with the collection-group query on `members`.
@immutable
final class HouseholdMembership {
  /// Creates a membership.
  const new({
    required this.householdId,
    required this.uid,
    required this.role,
    required this.status,
    required this.membershipId,
    this.householdDeleted = false,
  });

  /// The household (`hid`).
  final String householdId;

  /// The member's uid.
  final String uid;

  /// The member's role.
  final HouseholdRole role;

  /// Whether the membership is current.
  final MemberStatus status;

  /// The ID of this time in the household (AD-3).
  final String membershipId;

  /// Whether the household was deleted: the `deleteHousehold` Command set
  /// `household_deleted_at` on this member document (Story 5.3). The
  /// household itself can no longer be read (AD-6).
  final bool householdDeleted;

  /// Whether the membership is current: `active`, in a household that was
  /// not deleted.
  bool get isActive => status == MemberStatus.active && !householdDeleted;

  @override
  bool operator ==(Object other) =>
      other is HouseholdMembership &&
      other.householdId == householdId &&
      other.uid == uid &&
      other.role == role &&
      other.status == status &&
      other.membershipId == membershipId &&
      other.householdDeleted == householdDeleted;

  @override
  int get hashCode => Object.hash(
    householdId,
    uid,
    role,
    status,
    membershipId,
    householdDeleted,
  );

  @override
  String toString() =>
      'HouseholdMembership($householdId, ${role.wireName}, '
      '${status.wireName}${householdDeleted ? ', household_deleted' : ''})';
}

/// The [HouseholdMembership] of the member document [data] in household
/// [householdId], or `null` when the data does not look like a member.
/// [HouseholdMembership.householdDeleted] is on when `household_deleted_at`
/// holds any value.
HouseholdMembership? householdMembershipFrom({
  required String householdId,
  required Map<String, Object?> data,
}) {
  final uid = data['uid'];
  final role = HouseholdRole.fromWire(data['role']);
  final status = MemberStatus.fromWire(data['status']);
  final membershipId = data['membership_id'];
  if (householdId.isEmpty ||
      uid is! String ||
      uid.isEmpty ||
      role == null ||
      status == null ||
      membershipId is! String ||
      membershipId.isEmpty) {
    return null;
  }
  return HouseholdMembership(
    householdId: householdId,
    uid: uid,
    role: role,
    status: status,
    membershipId: membershipId,
    householdDeleted: data['household_deleted_at'] != null,
  );
}

/// The household the app shows: its name, the signed-in user's role in it
/// (with `write_locked`), and the settings the screens need.
@immutable
final class CurrentHousehold {
  /// Creates the household.
  const new({
    required this.id,
    required this.name,
    required this.role,
    this.writeLocked = false,
    this.periodStartDay = defaultPeriodStartDay,
    this.weekStartDay = defaultWeekStartDay,
    this.mainCurrency = defaultMainCurrency,
    this.subcategoriesEnabled = true,
    this.carryOverEnabled = false,
    this.createdAt,
  });

  /// The household (`hid`).
  final String id;

  /// The name, user data (never logged or reported, AD-15).
  final String name;

  /// The signed-in user's role.
  final HouseholdRole role;

  /// Whether the user's writes are locked (`members/{uid}.write_locked`);
  /// only means something for an editor ([HouseholdAccess.lockedEditor]).
  final bool writeLocked;

  /// The user's effective role.
  HouseholdAccess get access =>
      householdAccessOf(role, writeLocked: writeLocked);

  /// Whether the user has [permission] in this household (FR-5).
  bool can(HouseholdPermission permission) =>
      householdCan(role, permission, writeLocked: writeLocked);

  /// The day of the month each period starts on, 1 to 28.
  final int periodStartDay;

  /// The first day of the week, `DateTime.monday` (1) to `DateTime.sunday`
  /// (7); Monday by default.
  final int weekStartDay;

  /// The ISO 4217 code of the main currency.
  final String mainCurrency;

  /// Whether the pickers offer subcategories ("Danh mục con", FR-12,
  /// `settings/display.subcategories_enabled`); on by default.
  final bool subcategoriesEnabled;

  /// Whether the book carries the remaining of each period into the next
  /// ("Chuyển số dư sang Kỳ sau", FR-54, `settings/display.carry_over_enabled`);
  /// off by default. A report setting only: no transaction is written.
  final bool carryOverEnabled;

  /// When the household was created (`created_at`), or `null` while the
  /// server has not set it yet.
  final DateTime? createdAt;

  @override
  bool operator ==(Object other) =>
      other is CurrentHousehold &&
      other.id == id &&
      other.name == name &&
      other.role == role &&
      other.writeLocked == writeLocked &&
      other.periodStartDay == periodStartDay &&
      other.weekStartDay == weekStartDay &&
      other.mainCurrency == mainCurrency &&
      other.subcategoriesEnabled == subcategoriesEnabled &&
      other.carryOverEnabled == carryOverEnabled &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    role,
    writeLocked,
    periodStartDay,
    weekStartDay,
    mainCurrency,
    subcategoriesEnabled,
    carryOverEnabled,
    createdAt,
  );

  // The name is user data: kept out of logs.
  @override
  String toString() =>
      'CurrentHousehold($id, ${role.wireName}'
      '${writeLocked ? ', write_locked' : ''})';
}

/// The [CurrentHousehold] [householdId] for the signed-in user from the data
/// of `households/{hid}` ([household]), the user's own `members/{uid}`
/// ([member]), `settings/period` ([period]), `settings/currency`
/// ([currency]) and `settings/display` ([display]); a missing document is
/// `null`.
///
/// `created_at` of [household] counts when the data layer already made it a
/// `DateTime`; anything else gives `null`.
///
/// The role and `write_locked` come only from [member], never from the
/// household's `owner_uid` (AD-6); `write_locked` is on only when it is
/// `true`.
///
/// `null` when the household or the member does not look right: no name, a
/// `deleted_at` set, a member that is not `active`, or an unknown role. A
/// settings document that is missing or holds an unknown value gives the
/// default (period from day [defaultPeriodStartDay], weeks from
/// [defaultWeekStartDay], [defaultMainCurrency], subcategories on).
CurrentHousehold? currentHouseholdFrom({
  required String householdId,
  required Map<String, Object?>? household,
  required Map<String, Object?>? member,
  Map<String, Object?>? period,
  Map<String, Object?>? currency,
  Map<String, Object?>? display,
}) {
  if (household == null || member == null) return null;
  final name = household['name'];
  if (name is! String || name.trim().isEmpty) return null;
  if (household['deleted_at'] != null) return null;
  final role = HouseholdRole.fromWire(member['role']);
  if (role == null) return null;
  if (MemberStatus.fromWire(member['status']) != MemberStatus.active) {
    return null;
  }
  final startDay = period?['start_day'];
  final weekStartDay = period?['week_start_day'];
  final mainCurrency = currency?['main_currency'];
  final subcategories = display?['subcategories_enabled'];
  final carryOver = display?['carry_over_enabled'];
  return CurrentHousehold(
    id: householdId,
    name: name,
    role: role,
    writeLocked: member['write_locked'] == true,
    periodStartDay: startDay is int && isPeriodStartDay(startDay)
        ? startDay
        : defaultPeriodStartDay,
    weekStartDay: weekStartDay is int && isWeekStartDay(weekStartDay)
        ? weekStartDay
        : defaultWeekStartDay,
    mainCurrency:
        mainCurrency is String && mainCurrencyChoices.contains(mainCurrency)
        ? mainCurrency
        : defaultMainCurrency,
    subcategoriesEnabled: subcategories is! bool || subcategories,
    carryOverEnabled: carryOver == true,
    createdAt: switch (household['created_at']) {
      final DateTime time => time,
      _ => null,
    },
  );
}
