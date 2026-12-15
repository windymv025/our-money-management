import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart'
    show foldForSearch;

/// The longest name of a food.
const int foodNameMaxLength = 80;

/// The longest short name of a food.
const int foodShortNameMaxLength = 40;

/// The longest unit of a food ("bát", "quả", "g").
const int foodUnitMaxLength = 20;

/// The longest group of a food.
const int foodGroupMaxLength = 40;

/// The longest note of a food.
const int foodNoteMaxLength = 500;

/// The unit that means grams: the grams per unit are then 1 and hidden.
const String gramUnit = 'g';

/// The most grams per unit, and the most grams of a portion.
const double foodMaxGrams = 5000;

/// The most kcal per 100 g.
const double foodMaxKcalPer100g = 900;

/// The most protein, carb or fat per 100 g, in grams.
const double foodMaxMacroPer100g = 100;

/// A field of a food that a rule checks.
enum FoodField {
  /// `name`: 1 to 80 characters.
  name,

  /// `short_name`: at most 40 characters, optional.
  shortName,

  /// `unit`: 1 to 20 characters.
  unit,

  /// `grams_per_unit`: above 0, at most 5000.
  gramsPerUnit,

  /// `kcal_per_100g`: 0 to 900.
  kcal,

  /// `protein_per_100g`: 0 to 100.
  protein,

  /// `carb_per_100g`: 0 to 100.
  carb,

  /// `fat_per_100g`: 0 to 100.
  fat,

  /// `group`: at most 40 characters.
  group,

  /// `portion_g`: above 0, at most 5000, optional.
  portion,

  /// `note`: at most 500 characters, optional.
  note,
}

bool _finite(num value) => !value.isNaN && !value.isInfinite;

/// Whether [value] is a number [field] accepts (only the numeric fields).
bool foodValueInRange(FoodField field, num value) {
  if (!_finite(value)) return false;
  return switch (field) {
    FoodField.gramsPerUnit ||
    FoodField.portion => value > 0 && value <= foodMaxGrams,
    FoodField.kcal => value >= 0 && value <= foodMaxKcalPer100g,
    FoodField.protein ||
    FoodField.carb ||
    FoodField.fat => value >= 0 && value <= foodMaxMacroPer100g,
    _ => false,
  };
}

/// Whether [unit] means grams.
bool isGramUnit(String unit) => unit.trim().toLowerCase() == gramUnit;

/// [name] without the case, the diacritics and the extra spaces, so
/// " cơm  TRẮNG " and "Com trang" are the same name.
String normalizeFoodName(String name) =>
    foldForSearch(name).text
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .join(' ');

/// The fields of [food] that are out of range (AD-35); empty when the food is
/// valid. The name must not be empty once trimmed. Uniqueness is
/// [foodNameTaken], which needs the other foods.
Set<FoodField> foodIssues(NutritionFood food) {
  final name = food.name.trim();
  final shortName = food.shortName?.trim() ?? '';
  final unit = food.unit.trim();
  return {
    if (name.isEmpty || name.length > foodNameMaxLength) FoodField.name,
    if (shortName.length > foodShortNameMaxLength) FoodField.shortName,
    if (unit.isEmpty || unit.length > foodUnitMaxLength) FoodField.unit,
    if (!foodValueInRange(FoodField.gramsPerUnit, food.gramsPerUnit))
      FoodField.gramsPerUnit,
    if (!foodValueInRange(FoodField.kcal, food.kcalPer100g)) FoodField.kcal,
    if (!foodValueInRange(FoodField.protein, food.proteinPer100g))
      FoodField.protein,
    if (!foodValueInRange(FoodField.carb, food.carbPer100g)) FoodField.carb,
    if (!foodValueInRange(FoodField.fat, food.fatPer100g)) FoodField.fat,
    if (food.group.trim().length > foodGroupMaxLength) FoodField.group,
    if (food.portionG case final portion?
        when !foodValueInRange(FoodField.portion, portion))
      FoodField.portion,
    if ((food.note?.trim().length ?? 0) > foodNoteMaxLength) FoodField.note,
  };
}

/// Whether a live food among [foods] already has [name] (case, diacritics and
/// extra spaces ignored). The food [exceptId] is left out, so a food does not
/// clash with itself when it is edited.
bool foodNameTaken(
  Iterable<NutritionFood> foods,
  String name, {
  String? exceptId,
}) {
  final wanted = normalizeFoodName(name);
  if (wanted.isEmpty) return false;
  return foods.any(
    (food) =>
        food.deletedAt == null &&
        food.id != exceptId &&
        normalizeFoodName(food.name) == wanted,
  );
}

/// The kcal of [grams] of [food] (the numbers are per 100 g). Never stored.
double foodKcalOfGrams(NutritionFood food, double grams) =>
    food.kcalPer100g * grams / 100;

/// The grams of the suggested portion of [food]: its `portionG`, or one unit.
double foodPortionGrams(NutritionFood food) =>
    food.portionG ?? food.gramsPerUnit;

/// The kcal of the suggested portion of [food]. A pure function of the
/// stored numbers, never stored itself.
double foodPortionKcal(NutritionFood food) =>
    foodKcalOfGrams(food, foodPortionGrams(food));

/// How the list of foods is ordered.
enum FoodSort {
  /// By `sort_order` (foods without one last), then by name: the default.
  order,

  /// By name.
  name,

  /// By unit.
  unit,

  /// By grams per unit.
  gramsPerUnit,

  /// By kcal per 100 g.
  kcal,

  /// By protein per 100 g.
  protein,

  /// By carb per 100 g.
  carb,

  /// By fat per 100 g.
  fat,

  /// By group.
  group,

  /// Favorites first.
  favorite,
}

int _compareNames(NutritionFood a, NutritionFood b) {
  final byName = normalizeFoodName(a.name).compareTo(normalizeFoodName(b.name));
  return byName != 0 ? byName : a.id.compareTo(b.id);
}

int _compareOrder(NutritionFood a, NutritionFood b) {
  final first = a.sortOrder;
  final second = b.sortOrder;
  if (first != second) {
    if (first == null) return 1;
    if (second == null) return -1;
    return first.compareTo(second);
  }
  return 0;
}

/// [foods] in the order of [sort]; ties go by name, then ID. With
/// [ascending] `false` the order is reversed (the favorites sort puts the
/// favorites first when ascending).
List<NutritionFood> sortFoods(
  Iterable<NutritionFood> foods,
  FoodSort sort, {
  bool ascending = true,
}) {
  int by(NutritionFood a, NutritionFood b) => switch (sort) {
    FoodSort.order => _compareOrder(a, b),
    FoodSort.name => _compareNames(a, b),
    FoodSort.unit => a.unit.toLowerCase().compareTo(b.unit.toLowerCase()),
    FoodSort.gramsPerUnit => a.gramsPerUnit.compareTo(b.gramsPerUnit),
    FoodSort.kcal => a.kcalPer100g.compareTo(b.kcalPer100g),
    FoodSort.protein => a.proteinPer100g.compareTo(b.proteinPer100g),
    FoodSort.carb => a.carbPer100g.compareTo(b.carbPer100g),
    FoodSort.fat => a.fatPer100g.compareTo(b.fatPer100g),
    FoodSort.group => normalizeFoodName(
      a.group,
    ).compareTo(normalizeFoodName(b.group)),
    FoodSort.favorite => (a.favorite ? 0 : 1).compareTo(b.favorite ? 0 : 1),
  };
  final sorted = [...foods]
    ..sort((a, b) {
      final result = by(a, b);
      if (result != 0) return ascending ? result : -result;
      return _compareNames(a, b);
    });
  return sorted;
}

/// The live foods of [foods] that match [query] (name or short name; case and
/// diacritics ignored; blank matches all), are in [group] when given, and are
/// favorites when [favoritesOnly]. The order of [foods] is kept.
List<NutritionFood> searchFoods(
  Iterable<NutritionFood> foods, {
  String query = '',
  String? group,
  bool favoritesOnly = false,
}) {
  final needle = normalizeFoodName(query);
  final wanted = group == null ? null : normalizeFoodName(group);
  return [
    for (final food in foods)
      if (food.deletedAt == null &&
          (!favoritesOnly || food.favorite) &&
          (wanted == null || normalizeFoodName(food.group) == wanted) &&
          (needle.isEmpty ||
              foldForSearch(food.name).text.contains(needle) ||
              (food.shortName != null &&
                  foldForSearch(food.shortName!).text.contains(needle))))
        food,
  ];
}

List<String> _byFrequency(Iterable<String> values) {
  final counts = <String, int>{};
  for (final value in values) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) continue;
    counts[trimmed] = (counts[trimmed] ?? 0) + 1;
  }
  return counts.keys.toList()..sort((a, b) {
    final byCount = counts[b]!.compareTo(counts[a]!);
    return byCount != 0 ? byCount : a.compareTo(b);
  });
}

/// The units the live [foods] use, the most used first, as suggestions.
List<String> foodUnitSuggestions(Iterable<NutritionFood> foods) => _byFrequency(
  foods.where((food) => food.deletedAt == null).map((food) => food.unit),
);

/// The groups the live [foods] use, the most used first, as suggestions and
/// as filter chips.
List<String> foodGroupSuggestions(Iterable<NutritionFood> foods) =>
    _byFrequency(
      foods.where((food) => food.deletedAt == null).map((food) => food.group),
    );
