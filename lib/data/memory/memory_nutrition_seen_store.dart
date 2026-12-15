import 'package:our_money/domain/nutrition/nutrition_seen_store.dart';

/// [NutritionSeenStore] in memory: the default of the app before `bootstrap`
/// overrides it, and the one tests use.
final class MemoryNutritionSeenStore implements NutritionSeenStore {
  /// Creates an empty store.
  new();

  final Set<String> _seen = {};

  @override
  Future<bool> wasSeen(String profileId) async => _seen.contains(profileId);

  @override
  Future<void> markSeen(String profileId) async {
    _seen.add(profileId);
  }
}
