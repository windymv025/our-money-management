// Collection and field names of the nutrition documents, shared by the DTOs,
// the write planner and both adapters (AD-35). No SDK import here: the memory
// adapter uses it too.

import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';

/// Household collection of foods (Thực phẩm).
const String nutritionFoodsCollection = 'nutrition_foods';

/// Household collection of profiles (Hồ sơ ăn uống).
const String nutritionProfilesCollection = 'nutrition_profiles';

/// Household collection of meal plan items.
const String nutritionPlanItemsCollection = 'nutrition_plan_items';

/// Household collection of weight entries.
const String nutritionWeightsCollection = 'nutrition_weights';

/// Household collection of shopping ticks ("Đã mua").
const String nutritionShoppingTicksCollection = 'nutrition_shopping_ticks';

/// The five nutrition collections, in the order the store reads them.
const List<String> nutritionCollections = [
  nutritionFoodsCollection,
  nutritionProfilesCollection,
  nutritionPlanItemsCollection,
  nutritionWeightsCollection,
  nutritionShoppingTicksCollection,
];

/// The collection holding the household settings documents.
const String settingsCollection = 'settings';

/// The ID of the nutrition settings document.
const String nutritionSettingsId = 'nutrition';

/// The path of the settings document of household [householdId].
String nutritionSettingsPath(String householdId) =>
    '$householdsPath/$householdId/$settingsCollection/$nutritionSettingsId';

/// The path of the document [id] of [collection] in household [householdId].
String nutritionDocPath(String householdId, String collection, String id) =>
    '$householdsPath/$householdId/$collection/$id';

/// Each write batch holds at most this many documents: the Rules look up at
/// most two other documents per write (the member, and the profile or the
/// consent), and a batch may make 20 lookups (AD-12).
const int nutritionDocsPerBatch = 10;

/// Field names of a `nutrition_foods` document.
abstract final class FoodFields {
  /// `name`.
  static const String name = 'name';

  /// `short_name`.
  static const String shortName = 'short_name';

  /// `unit`.
  static const String unit = 'unit';

  /// `grams_per_unit`.
  static const String gramsPerUnit = 'grams_per_unit';

  /// `kcal_per_100g`.
  static const String kcalPer100g = 'kcal_per_100g';

  /// `protein_per_100g`.
  static const String proteinPer100g = 'protein_per_100g';

  /// `carb_per_100g`.
  static const String carbPer100g = 'carb_per_100g';

  /// `fat_per_100g`.
  static const String fatPer100g = 'fat_per_100g';

  /// `group`.
  static const String group = 'group';

  /// `portion_g`.
  static const String portionG = 'portion_g';

  /// `favorite`.
  static const String favorite = 'favorite';

  /// `sort_order`.
  static const String sortOrder = 'sort_order';

  /// `shopping`: `cook` or `ready_made`.
  static const String shopping = 'shopping';

  /// `note`.
  static const String note = 'note';

  /// `import_batch_id`.
  static const String importBatchId = 'import_batch_id';

  /// Every field of the document, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    name,
    shortName,
    unit,
    gramsPerUnit,
    kcalPer100g,
    proteinPer100g,
    carbPer100g,
    fatPer100g,
    group,
    portionG,
    favorite,
    sortOrder,
    shopping,
    note,
    importBatchId,
    LedgerFields.deletedAt,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// Field names of a `nutrition_profiles` document.
abstract final class ProfileFields {
  /// `display_name`.
  static const String displayName = 'display_name';

  /// `membership_id`.
  static const String membershipId = 'membership_id';

  /// `sex`.
  static const String sex = 'sex';

  /// `age`.
  static const String age = 'age';

  /// `height_cm`.
  static const String heightCm = 'height_cm';

  /// `start_weight_kg`.
  static const String startWeightKg = 'start_weight_kg';

  /// `activity`.
  static const String activity = 'activity';

  /// `plan_start_on`: `YYYY-MM-DD`.
  static const String planStartOn = 'plan_start_on';

  /// `goal_weight_kg`.
  static const String goalWeightKg = 'goal_weight_kg';

  /// `plan_weeks`.
  static const String planWeeks = 'plan_weeks';

  /// `min_kcal_override`.
  static const String minKcalOverride = 'min_kcal_override';

  /// `tolerance_pct`.
  static const String tolerancePct = 'tolerance_pct';

  /// `protein_g_per_kg`.
  static const String proteinGPerKg = 'protein_g_per_kg';

  /// `fat_pct`.
  static const String fatPct = 'fat_pct';

  /// `consent_id`.
  static const String consentId = 'consent_id';

  /// `import_batch_id`.
  static const String importBatchId = 'import_batch_id';

  /// Every field of the document, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    displayName,
    membershipId,
    sex,
    age,
    heightCm,
    startWeightKg,
    activity,
    planStartOn,
    goalWeightKg,
    planWeeks,
    minKcalOverride,
    tolerancePct,
    proteinGPerKg,
    fatPct,
    consentId,
    importBatchId,
    LedgerFields.deletedAt,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// Field names of a `nutrition_plan_items` document.
abstract final class PlanItemFields {
  /// `profile_id`.
  static const String profileId = 'profile_id';

  /// `occurred_on`: `YYYY-MM-DD`.
  static const String occurredOn = 'occurred_on';

  /// `meal`.
  static const String meal = 'meal';

  /// `food_id`.
  static const String foodId = 'food_id';

  /// `quantity`.
  static const String quantity = 'quantity';

  /// `status`.
  static const String status = 'status';

  /// `unplanned`.
  static const String unplanned = 'unplanned';

  /// `cooking`.
  static const String cooking = 'cooking';

  /// `note`.
  static const String note = 'note';

  /// `sort_order`.
  static const String sortOrder = 'sort_order';

  /// `origin`.
  static const String origin = 'origin';

  /// `proposal_id`.
  static const String proposalId = 'proposal_id';

  /// `import_batch_id`.
  static const String importBatchId = 'import_batch_id';

  /// Every field of the document, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    profileId,
    occurredOn,
    meal,
    foodId,
    quantity,
    status,
    unplanned,
    cooking,
    note,
    sortOrder,
    origin,
    proposalId,
    importBatchId,
    LedgerFields.deletedAt,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// Field names of a `nutrition_weights` document.
abstract final class WeightFields {
  /// `profile_id`.
  static const String profileId = 'profile_id';

  /// `occurred_on`: `YYYY-MM-DD`.
  static const String occurredOn = 'occurred_on';

  /// `weight_kg`.
  static const String weightKg = 'weight_kg';

  /// `note`.
  static const String note = 'note';

  /// `import_batch_id`.
  static const String importBatchId = 'import_batch_id';

  /// Every field of the document, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    profileId,
    occurredOn,
    weightKg,
    note,
    importBatchId,
    LedgerFields.deletedAt,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// Field names of a `nutrition_shopping_ticks` document.
abstract final class TickFields {
  /// `range_key`.
  static const String rangeKey = 'range_key';

  /// `food_id`.
  static const String foodId = 'food_id';

  /// `bought`.
  static const String bought = 'bought';

  /// Every field of the document, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    rangeKey,
    foodId,
    bought,
    LedgerFields.deletedAt,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// Field names of the `settings/nutrition` document.
abstract final class NutritionSettingsFields {
  /// `enabled`.
  static const String enabled = 'enabled';

  /// `consent_id`.
  static const String consentId = 'consent_id';

  /// `ai_enabled`.
  static const String aiEnabled = 'ai_enabled';

  /// Every field of the document, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    enabled,
    consentId,
    aiEnabled,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}
