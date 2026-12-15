import 'package:meta/meta.dart';
import 'package:our_money/domain/nutrition/food_rules.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/shopping_range.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// The food groups of the Excel workbook (`docs/nutrition-excel-format.md`),
/// in the order its shopping list shows them. A group a household adds comes
/// after these, by name.
const List<String> shoppingGroupOrder = [
  'Dầu mỡ - Gia vị - Ăn vặt',
  'Món ăn Việt',
  'Rau củ',
  'Sữa - Đồ uống',
  'Thịt - Cá - Trứng',
  'Tinh bột',
  'Trái cây',
  'Đậu - Hạt',
];

/// One person's part of a [ShoppingRow].
@immutable
final class ShoppingPart {
  /// Creates a part.
  const new({required this.profileId, required this.quantity});

  /// The person.
  final String profileId;

  /// The quantity in the unit of the food.
  final double quantity;

  @override
  String toString() => 'ShoppingPart($profileId)';
}

/// One food to buy, the items of every person added up (FR-76).
@immutable
final class ShoppingRow {
  /// Creates a row.
  const new({
    required this.foodId,
    required this.name,
    required this.unit,
    required this.foodDeleted,
    required this.quantity,
    required this.grams,
    required this.parts,
  });

  /// The food.
  final String foodId;

  /// The short name of the food (the name when there is none).
  final String name;

  /// The unit of the food.
  final String unit;

  /// Whether the food is soft deleted: shown "(đã xoá)".
  final bool foodDeleted;

  /// The quantity in the unit of the food.
  final double quantity;

  /// The weight: the quantity times the grams of a unit.
  final double grams;

  /// Each person's part, in the order of the profiles.
  final List<ShoppingPart> parts;

  /// Whether the unit is already grams, so the weight is not repeated.
  bool get unitIsGram => unit.trim().toLowerCase() == 'g';

  @override
  String toString() => 'ShoppingRow($foodId)';
}

/// The rows of one food group.
@immutable
final class ShoppingSection {
  /// Creates a section.
  const new({required this.group, required this.rows});

  /// The group name; empty for foods that have none.
  final String group;

  /// The rows, by `sort_order` then name.
  final List<ShoppingRow> rows;

  @override
  String toString() => 'ShoppingSection()';
}

/// The foods of one meal of the range.
@immutable
final class ShoppingMeal {
  /// Creates a meal.
  const new({required this.day, required this.meal, required this.rows});

  /// The day.
  final CalendarDay day;

  /// The meal.
  final MealType meal;

  /// The foods of the meal for the whole household, with each person's part.
  final List<ShoppingRow> rows;

  @override
  String toString() => 'ShoppingMeal($day, $meal)';
}

/// What to buy for a range (FR-76): by food group and by meal.
@immutable
final class ShoppingList {
  /// Creates a list.
  const new({
    required this.sections,
    required this.readyMade,
    required this.meals,
  });

  /// The foods to buy, by group; no ready-made food.
  final List<ShoppingSection> sections;

  /// Foods bought ready made or eaten out: "Mua sẵn / ăn ngoài".
  final List<ShoppingRow> readyMade;

  /// Every meal of the range that has a food, in time order.
  final List<ShoppingMeal> meals;

  /// Whether nothing is to be bought or eaten in the range.
  bool get isEmpty => sections.isEmpty && readyMade.isEmpty;

  @override
  String toString() => 'ShoppingList()';
}

class _Sum {
  new(this.food);

  final NutritionFood food;
  final Map<String, double> byProfile = {};

  double get quantity => byProfile.values.fold(0, (sum, value) => sum + value);
}

/// The shopping list of [range] (FR-76, AD-35).
///
/// Counts the live [items] of the live [profiles] whose meal is in [range],
/// except those marked "Không ăn"; planned and unplanned items both count. A
/// food that was deleted still counts ([foods] holds it); an item whose food
/// is not there is left out. [profiles] sets the order of each row's parts.
ShoppingList shoppingList({
  required ShoppingRange range,
  required Iterable<MealPlanItem> items,
  required Map<String, NutritionFood> foods,
  required Iterable<NutritionProfile> profiles,
}) {
  final order = <String, int>{};
  for (final profile in profiles) {
    if (profile.deletedAt == null) order[profile.id] = order.length;
  }
  final total = <String, _Sum>{};
  final byMeal = <MealCode, Map<String, _Sum>>{};
  for (final item in items) {
    if (item.deletedAt != null || item.status == ItemStatus.skipped) continue;
    if (!order.containsKey(item.profileId)) continue;
    if (!range.contains(item.occurredOn, item.meal)) continue;
    final food = foods[item.foodId];
    if (food == null) continue;
    final inMeal = byMeal.putIfAbsent(
      MealCode(item.occurredOn, item.meal),
      () => {},
    );
    for (final sums in [total, inMeal]) {
      final sum = sums.putIfAbsent(food.id, () => _Sum(food));
      sum.byProfile[item.profileId] =
          (sum.byProfile[item.profileId] ?? 0) + item.quantity;
    }
  }

  ShoppingRow row(_Sum sum) {
    final food = sum.food;
    final shortName = food.shortName?.trim() ?? '';
    final quantity = sum.quantity;
    final isGram = food.unit.trim().toLowerCase() == 'g';
    final profileIds = sum.byProfile.keys.toList()
      ..sort((a, b) => order[a]!.compareTo(order[b]!));
    return ShoppingRow(
      foodId: food.id,
      name: shortName.isEmpty ? food.name : shortName,
      unit: food.unit,
      foodDeleted: food.deletedAt != null,
      quantity: quantity,
      grams: isGram ? quantity : quantity * food.gramsPerUnit,
      parts: [
        for (final id in profileIds)
          ShoppingPart(profileId: id, quantity: sum.byProfile[id]!),
      ],
    );
  }

  int byOrder(_Sum a, _Sum b) {
    final bySort = (a.food.sortOrder ?? 1 << 30).compareTo(
      b.food.sortOrder ?? 1 << 30,
    );
    if (bySort != 0) return bySort;
    final byName = normalizeFoodName(a.food.name)
        .compareTo(normalizeFoodName(b.food.name));
    return byName != 0 ? byName : a.food.id.compareTo(b.food.id);
  }

  final known = {
    for (final (position, group) in shoppingGroupOrder.indexed)
      normalizeFoodName(group): position,
  };
  // Empty last; the workbook's groups in its order; the rest by name.
  int rank(String key) => key.isEmpty ? 1 << 20 : known[key] ?? 1 << 10;
  final groups = <String, List<_Sum>>{};
  final readyMade = <_Sum>[];
  for (final sum in total.values) {
    if (sum.food.shopping == FoodShopping.readyMade) {
      readyMade.add(sum);
    } else {
      groups.putIfAbsent(normalizeFoodName(sum.food.group), () => []).add(sum);
    }
  }
  final groupKeys = groups.keys.toList()
    ..sort((a, b) {
      final byRank = rank(a).compareTo(rank(b));
      return byRank != 0 ? byRank : a.compareTo(b);
    });
  final mealCodes = byMeal.keys.toList()..sort();
  return ShoppingList(
    sections: [
      for (final key in groupKeys)
        ShoppingSection(
          group: groups[key]!.first.food.group.trim(),
          rows: [for (final sum in groups[key]!..sort(byOrder)) row(sum)],
        ),
    ],
    readyMade: [for (final sum in readyMade..sort(byOrder)) row(sum)],
    meals: [
      for (final code in mealCodes)
        ShoppingMeal(
          day: code.day,
          meal: code.meal,
          rows: [
            for (final sum in byMeal[code]!.values.toList()..sort(byOrder))
              row(sum),
          ],
        ),
    ],
  );
}
