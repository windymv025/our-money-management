import 'dart:async';

import 'package:our_money/domain/nutrition/nutrition_seen_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The key of the IDs of the profiles the sheet was shown for.
const String nutritionSeenProfilesKey = 'ourmoney.nutrition_seen_profiles';

/// The most IDs kept; the oldest go first.
const int nutritionSeenProfilesMax = 50;

/// [NutritionSeenStore] in `shared_preferences`: a string list of profile
/// IDs, never a name or a number. Never throws.
final class SharedPreferencesNutritionSeenStore implements NutritionSeenStore {
  /// Creates the store; [preferences] defaults to a `SharedPreferencesAsync`,
  /// created at the first use.
  new({SharedPreferencesAsync Function()? preferences})
    : _create = preferences ?? SharedPreferencesAsync.new;

  final SharedPreferencesAsync Function() _create;
  SharedPreferencesAsync? _preferences;

  SharedPreferencesAsync get _store => _preferences ??= _create();

  Future<List<String>> _read() async {
    try {
      return [...?await _store.getStringList(nutritionSeenProfilesKey)];
    } on Object {
      return [];
    }
  }

  @override
  Future<bool> wasSeen(String profileId) async =>
      (await _read()).contains(profileId);

  @override
  Future<void> markSeen(String profileId) async {
    try {
      final ids = await _read();
      if (ids.contains(profileId)) return;
      ids.add(profileId);
      final kept = ids.length > nutritionSeenProfilesMax
          ? ids.sublist(ids.length - nutritionSeenProfilesMax)
          : ids;
      await _store.setStringList(nutritionSeenProfilesKey, kept);
    } on Object {
      // Not kept: the sheet may show again.
    }
  }
}
