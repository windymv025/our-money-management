/// Where a device remembers which profiles it told the linked member about
/// (the one-time "Hồ sơ của bạn đã được tạo" sheet, Story 21.4). Per device,
/// not synced, and holds profile IDs only: never a name or a number.
abstract interface class NutritionSeenStore {
  /// Whether the sheet for [profileId] was shown on this device. `false` when
  /// unreadable. Never throws.
  Future<bool> wasSeen(String profileId);

  /// Remembers [profileId]. Never throws.
  Future<void> markSeen(String profileId);
}
