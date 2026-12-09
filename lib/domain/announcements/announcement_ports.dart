import 'package:our_money/domain/announcements/announcement.dart';

/// Where a device keeps the IDs of the announcements the user hid (the last
/// 20, newest last). Not synced, and not user data: kept after sign-out.
abstract interface class DismissedAnnouncementStore {
  /// The stored IDs, oldest first; empty when none or unreadable. Never
  /// throws.
  Future<List<String>> read();

  /// Replaces the stored IDs. Never throws.
  Future<void> write(List<String> ids);
}

/// Whether notifications from OurMoney are pushed to this Android device
/// ("Thông báo từ OurMoney"): per device, on by default, push only. On the
/// web the setting is `announcements_enabled` of the device document.
abstract interface class AnnouncementPreferenceStore {
  /// The setting, then every change. Never fails.
  Stream<bool> watch();

  /// Saves the setting. Never throws.
  Future<void> save({required bool enabled});
}

/// The plan of a household (FR-33). A port: P1 and P2 have no paid plan, so
/// the adapter always answers [HouseholdPlanTier.free].
abstract interface class HouseholdPlanReader {
  /// The plan of [householdId], then every change.
  Stream<HouseholdPlanTier> watch(String householdId);
}
