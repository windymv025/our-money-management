// The nutrition part of the JSON export (Story 23.4, FR-31, AD-35): the five
// household collections and `settings/nutrition`, under fixed technical field
// names. Pure functions; `ledger_json.dart` puts the result in the file.

import 'package:meta/meta.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart'
    show NutritionState;
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/shopping_tick.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';

/// The nutrition data of a household to put in a JSON export: every document,
/// deleted ones included, and the settings when there are any.
@immutable
final class NutritionExport {
  /// Creates the data to export.
  const new({
    this.foods = const [],
    this.profiles = const [],
    this.items = const [],
    this.weights = const [],
    this.ticks = const [],
    this.settings,
  });

  /// The foods.
  final List<NutritionFood> foods;

  /// The profiles.
  final List<NutritionProfile> profiles;

  /// The meal plan items.
  final List<MealPlanItem> items;

  /// The weight entries.
  final List<WeightEntry> weights;

  /// The shopping ticks.
  final List<ShoppingTick> ticks;

  /// `settings/nutrition`, or `null` when the household has none.
  final NutritionSettings? settings;

  /// Whether there is nothing to export.
  bool get isEmpty =>
      foods.isEmpty &&
      profiles.isEmpty &&
      items.isEmpty &&
      weights.isEmpty &&
      ticks.isEmpty &&
      settings == null;

  // Names, quantities and weights stay out of logs.
  @override
  String toString() =>
      'NutritionExport(${profiles.length} profiles, ${items.length} items)';
}

/// What to export of a household with [state] (the whole nutrition state,
/// `null` while it is not loaded) and [settings] (`settings/nutrition`), or
/// `null` when the household has no nutrition data and no settings worth
/// writing: a file then holds no nutrition keys. Settings that were never
/// written (off, no consent) count as none.
NutritionExport? nutritionExportOf(
  NutritionState? state,
  NutritionSettings? settings,
) {
  final written =
      settings != null && (settings.enabled || settings.consentId != null);
  final export = NutritionExport(
    foods: [...?state?.foods.values],
    profiles: [...?state?.profiles.values],
    items: [...?state?.items.values],
    weights: [...?state?.weights.values],
    ticks: [...?state?.ticks.values],
    settings: written ? settings : null,
  );
  return export.isEmpty ? null : export;
}

String _moment(DateTime moment) => moment.toUtc().toIso8601String();

String? _momentOrNull(DateTime? moment) =>
    moment == null ? null : _moment(moment);

List<T> _byId<T>(Iterable<T> values, String Function(T value) id) =>
    values.toList()..sort((a, b) => id(a).compareTo(id(b)));

/// The keys [nutritionExportJson] adds to the document, in order.
const List<String> nutritionExportKeys = [
  'nutrition_foods',
  'nutrition_profiles',
  'nutrition_plan_items',
  'nutrition_weights',
  'nutrition_shopping_ticks',
  'nutrition_settings',
];

/// The keys and values [nutrition] adds to the JSON document, in the order of
/// [nutritionExportKeys]: five arrays sorted by `id`, always there, and
/// `nutrition_settings`, an object or `null`. Days are `YYYY-MM-DD`, moments
/// UTC ISO 8601. The field names are those of the Firestore documents.
Map<String, Object?> nutritionExportJson(NutritionExport nutrition) => {
  'nutrition_foods': [
    for (final food in _byId(nutrition.foods, (f) => f.id))
      {
        'id': food.id,
        'name': food.name,
        'short_name': food.shortName,
        'unit': food.unit,
        'grams_per_unit': food.gramsPerUnit,
        'kcal_per_100g': food.kcalPer100g,
        'protein_per_100g': food.proteinPer100g,
        'carb_per_100g': food.carbPer100g,
        'fat_per_100g': food.fatPer100g,
        'group': food.group,
        'portion_g': food.portionG,
        'favorite': food.favorite,
        'sort_order': food.sortOrder,
        'shopping': food.shopping.wireName,
        'note': food.note,
        'import_batch_id': food.importBatchId,
        'created_by': food.createdBy,
        'edited_at': _moment(food.editedAt),
        'deleted_at': _momentOrNull(food.deletedAt),
      },
  ],
  'nutrition_profiles': [
    for (final profile in _byId(nutrition.profiles, (p) => p.id))
      {
        'id': profile.id,
        'display_name': profile.displayName,
        'membership_id': profile.membershipId,
        'sex': profile.sex.wireName,
        'age': profile.age,
        'height_cm': profile.heightCm,
        'start_weight_kg': profile.startWeightKg,
        'activity': profile.activity.wireName,
        'plan_start_on': profile.planStartOn.iso,
        'goal_weight_kg': profile.goalWeightKg,
        'plan_weeks': profile.planWeeks,
        'min_kcal_override': profile.minKcalOverride,
        'tolerance_pct': profile.tolerancePct,
        'protein_g_per_kg': profile.proteinGPerKg,
        'fat_pct': profile.fatPct,
        'consent_id': profile.consentId,
        'import_batch_id': profile.importBatchId,
        'created_by': profile.createdBy,
        'edited_at': _moment(profile.editedAt),
        'deleted_at': _momentOrNull(profile.deletedAt),
      },
  ],
  'nutrition_plan_items': [
    for (final item in _byId(nutrition.items, (i) => i.id))
      {
        'id': item.id,
        'profile_id': item.profileId,
        'occurred_on': item.occurredOn.iso,
        'meal': item.meal.wireName,
        'food_id': item.foodId,
        'quantity': item.quantity,
        'status': item.status.wireName,
        'unplanned': item.unplanned,
        'cooking': item.cooking,
        'note': item.note,
        'sort_order': item.sortOrder,
        'origin': item.origin.wireName,
        'proposal_id': item.proposalId,
        'import_batch_id': item.importBatchId,
        'created_by': item.createdBy,
        'edited_at': _moment(item.editedAt),
        'deleted_at': _momentOrNull(item.deletedAt),
      },
  ],
  'nutrition_weights': [
    for (final entry in _byId(nutrition.weights, (w) => w.id))
      {
        'id': entry.id,
        'profile_id': entry.profileId,
        'occurred_on': entry.occurredOn.iso,
        'weight_kg': entry.weightKg,
        'note': entry.note,
        'import_batch_id': entry.importBatchId,
        'created_by': entry.createdBy,
        'edited_at': _moment(entry.editedAt),
        'deleted_at': _momentOrNull(entry.deletedAt),
      },
  ],
  'nutrition_shopping_ticks': [
    for (final tick in _byId(nutrition.ticks, (t) => t.id))
      {
        'id': tick.id,
        'range_key': tick.rangeKey,
        'food_id': tick.foodId,
        'bought': tick.bought,
        'created_by': tick.createdBy,
        'edited_at': _moment(tick.editedAt),
        'deleted_at': _momentOrNull(tick.deletedAt),
      },
  ],
  'nutrition_settings': switch (nutrition.settings) {
    final settings? => {
      'enabled': settings.enabled,
      'consent_id': settings.consentId,
      'ai_enabled': settings.aiEnabled,
      'created_by': settings.createdBy,
      'edited_at': _moment(settings.editedAt),
    },
    null => null,
  },
};
