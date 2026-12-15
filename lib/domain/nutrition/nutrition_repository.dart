import 'package:meta/meta.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/nutrition/shopping_tick.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';

/// Whose nutrition data is open: the signed-in user [uid] in household
/// [householdId].
@immutable
final class NutritionScope {
  /// Creates a scope.
  const new({required this.householdId, required this.uid});

  /// The open household.
  final String householdId;

  /// The signed-in user.
  final String uid;

  @override
  bool operator ==(Object other) =>
      other is NutritionScope &&
      other.householdId == householdId &&
      other.uid == uid;

  @override
  int get hashCode => Object.hash(householdId, uid);

  @override
  String toString() => 'NutritionScope($householdId)';
}

/// Every nutrition document of the household, deleted ones included: an old
/// item still counts a deleted food (FR-74).
@immutable
final class NutritionState {
  /// Creates a state; the default is empty.
  const new({
    this.foods = const {},
    this.profiles = const {},
    this.items = const {},
    this.weights = const {},
    this.ticks = const {},
    this.pendingIds = const {},
    this.fromServer = false,
  });

  /// The foods by ID.
  final Map<String, NutritionFood> foods;

  /// The profiles by ID.
  final Map<String, NutritionProfile> profiles;

  /// The meal plan items by ID.
  final Map<String, MealPlanItem> items;

  /// The weight entries by ID.
  final Map<String, WeightEntry> weights;

  /// The shopping ticks by ID.
  final Map<String, ShoppingTick> ticks;

  /// The IDs of documents with a write the server has not taken yet
  /// (`hasPendingWrites`, "Đang chờ").
  final Set<String> pendingIds;

  /// Whether every collection had a snapshot from the server.
  final bool fromServer;

  /// Whether the document [id] waits for the server.
  bool isPending(String id) => pendingIds.contains(id);

  /// The foods not deleted.
  Iterable<NutritionFood> get liveFoods =>
      foods.values.where((food) => food.deletedAt == null);

  /// The profiles not deleted.
  Iterable<NutritionProfile> get liveProfiles =>
      profiles.values.where((profile) => profile.deletedAt == null);

  bool _profileLive(String profileId) {
    final profile = profiles[profileId];
    return profile != null && profile.deletedAt == null;
  }

  /// The items to show and count: not deleted, and of a profile that is
  /// there and not deleted.
  Iterable<MealPlanItem> get visibleItems => items.values.where(
    (item) => item.deletedAt == null && _profileLive(item.profileId),
  );

  /// The weight entries to show: not deleted, of a live profile.
  Iterable<WeightEntry> get visibleWeights => weights.values.where(
    (entry) => entry.deletedAt == null && _profileLive(entry.profileId),
  );

  /// A copy with the given parts replaced.
  NutritionState copyWith({
    Map<String, NutritionFood>? foods,
    Map<String, NutritionProfile>? profiles,
    Map<String, MealPlanItem>? items,
    Map<String, WeightEntry>? weights,
    Map<String, ShoppingTick>? ticks,
    Set<String>? pendingIds,
    bool? fromServer,
  }) => NutritionState(
    foods: foods ?? this.foods,
    profiles: profiles ?? this.profiles,
    items: items ?? this.items,
    weights: weights ?? this.weights,
    ticks: ticks ?? this.ticks,
    pendingIds: pendingIds ?? this.pendingIds,
    fromServer: fromServer ?? this.fromServer,
  );

  /// This state with [change] shown, unless the stored document is at
  /// least as new (`edited_at`, the later one wins, AD-12).
  NutritionState withChange(NutritionChange change) {
    switch (change) {
      case FoodChange(:final food):
        final stored = foods[food.id];
        if (_newer(stored?.editedAt, food.editedAt)) return this;
        return copyWith(foods: {...foods, food.id: food});
      case ProfileChange(:final profile):
        final stored = profiles[profile.id];
        if (_newer(stored?.editedAt, profile.editedAt)) return this;
        return copyWith(profiles: {...profiles, profile.id: profile});
      case PlanItemChange(:final item):
        final stored = items[item.id];
        if (_newer(stored?.editedAt, item.editedAt)) return this;
        return copyWith(items: {...items, item.id: item});
      case WeightChange(:final entry):
        final stored = weights[entry.id];
        if (_newer(stored?.editedAt, entry.editedAt)) return this;
        return copyWith(weights: {...weights, entry.id: entry});
      case TickChange(:final tick):
        final stored = ticks[tick.id];
        if (_newer(stored?.editedAt, tick.editedAt)) return this;
        return copyWith(ticks: {...ticks, tick.id: tick});
    }
  }

  static bool _newer(DateTime? stored, DateTime incoming) =>
      stored != null && !stored.isBefore(incoming);
}

/// Where a `NutritionStore` reads from (AD-21): delta listeners on the five
/// collections of one household.
abstract interface class NutritionRepository {
  /// Starts the listeners and delivers the whole state after each change.
  /// Cancelling the subscription does not stop them; [close] does.
  Stream<NutritionState> watch();

  /// Cancels every listener. Never throws.
  Future<void> close();
}

/// The data adapter of the nutrition module (AD-14, AD-35).
abstract interface class NutritionBackend {
  /// A new repository of [scope], not started yet.
  NutritionRepository repository(NutritionScope scope);

  /// A writer of [scope].
  NutritionWriter writer(NutritionScope scope);

  /// `settings/nutrition` of the household: no document is the default,
  /// disabled settings. Never errors; a failure keeps the last value.
  Stream<NutritionSettings> watchSettings(NutritionScope scope);

  /// Records the owner's consent to the `nutrition` purpose (the health-data
  /// screen of Story 21.3) and gives the ID of the consent record.
  ///
  /// With [subjectProfileId] it records the `nutrition_profile` consent of
  /// that profile instead (Story 21.4): [subjectIsSelf] tells whether the
  /// person is the caller.
  ///
  /// Needs a connection. Never throws: fails with `NetworkRequiredFailure`
  /// when offline.
  Future<Result<String, Failure>> recordConsent(
    NutritionScope scope, {
    required int policyVersion,
    required String locale,
    String? subjectProfileId,
    bool subjectIsSelf = false,
  });

  /// Turns the module on or off for the household by merging `enabled` (and
  /// [consentId] when given) into `settings/nutrition`. Only the owner's
  /// write is accepted. Turning off deletes nothing.
  Future<Result<void, Failure>> setEnabled(
    NutritionScope scope, {
    required bool enabled,
    String? consentId,
  });

  /// Turns the AI tools (MCP, Story 23.1) on or off for the household by
  /// merging `ai_enabled` into `settings/nutrition`. Only the owner's write is
  /// accepted. Never throws.
  Future<Result<void, Failure>> setAiEnabled(
    NutritionScope scope, {
    required bool enabled,
  });

  /// Deletes the profile [profileId] for good, with every plan item and
  /// weight of it (the `purgeNutritionProfile` Command, Story 23.4). Allowed
  /// for the owner and for the member the profile is linked to.
  ///
  /// Needs a connection. Never throws: `NetworkRequiredFailure` when offline,
  /// `PermissionDeniedFailure`, `NotFoundFailure`, else
  /// `SyncRejectedFailure`.
  Future<Result<void, Failure>> purgeProfile(
    NutritionScope scope,
    String profileId,
  );
}
