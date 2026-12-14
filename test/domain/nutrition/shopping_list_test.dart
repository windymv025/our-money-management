import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/shopping_list.dart';
import 'package:our_money/domain/nutrition/shopping_range.dart';
import 'package:our_money/domain/period/calendar_day.dart';

import 'nutrition_fixtures.dart' as fixtures;

final CalendarDay _day = CalendarDay(2026, 12, 14);

final ShoppingRange _range = ShoppingRange(
  MealCode(_day, MealType.dinner),
  MealCode(_day.addDays(1), MealType.snack),
);

NutritionFood _food(
  String id, {
  String name = 'Món',
  String unit = 'bát',
  double grams = 150,
  String group = 'Tinh bột',
  int? sortOrder,
  FoodShopping shopping = FoodShopping.cook,
  DateTime? deletedAt,
}) => fixtures
    .food(id: id, unit: unit, gramsPerUnit: grams)
    .copyWith(
      name: name,
      group: group,
      sortOrder: sortOrder,
      shopping: shopping,
      deletedAt: deletedAt,
    );

MealPlanItem _item(
  String id, {
  String profile = 'p1',
  String food = 'f1',
  double quantity = 1,
  MealType meal = MealType.dinner,
  CalendarDay? day,
  ItemStatus status = ItemStatus.open,
  bool unplanned = false,
  DateTime? deletedAt,
}) => fixtures
    .item(
      id: id,
      profileId: profile,
      foodId: food,
      quantity: quantity,
      occurredOn: day ?? _day,
      status: status,
      unplanned: unplanned,
      deletedAt: deletedAt,
    )
    .copyWith(meal: meal);

ShoppingList _list(
  List<MealPlanItem> items,
  List<NutritionFood> foods, {
  ShoppingRange? range,
  List<String> profiles = const ['p1', 'p2'],
}) => shoppingList(
  range: range ?? _range,
  items: items,
  foods: {for (final food in foods) food.id: food},
  profiles: [for (final id in profiles) fixtures.profile(id: id)],
);

void main() {
  test('adds the quantity and the grams of a food over people and meals', () {
    final list = _list(
      [
        _item('a', quantity: 1.5),
        _item('b', profile: 'p2'),
        _item('c', day: _day.addDays(1), meal: MealType.snack, quantity: 2),
      ],
      [_food('f1', name: 'Cơm')],
    );
    final row = list.sections.single.rows.single;
    expect(row.quantity, 4.5);
    expect(row.grams, 675);
    expect([for (final part in row.parts) part.profileId], ['p1', 'p2']);
    expect([for (final part in row.parts) part.quantity], [3.5, 1]);
  });

  test('leaves out meals outside the range', () {
    final list = _list(
      [
        _item('a', meal: MealType.lunch),
        _item('b', day: _day.addDays(1)),
        _item('c', day: _day.addDays(1), meal: MealType.snack),
      ],
      [_food('f1')],
    );
    expect(list.sections.single.rows.single.quantity, 1);
  });

  test('counts an unplanned item and leaves out Không ăn', () {
    final list = _list(
      [
        _item('a', unplanned: true, status: ItemStatus.eaten),
        _item('b', quantity: 5, status: ItemStatus.skipped),
      ],
      [_food('f1')],
    );
    expect(list.sections.single.rows.single.quantity, 1);
  });

  test('an item of a deleted food still counts, marked deleted', () {
    final list = _list(
      [_item('a')],
      [_food('f1', deletedAt: DateTime.utc(2026, 12, 2))],
    );
    expect(list.sections.single.rows.single.foodDeleted, isTrue);
  });

  test('leaves out deleted items, deleted profiles and unknown foods', () {
    final list = _list(
      [
        _item('a', deletedAt: DateTime.utc(2026, 12, 2)),
        _item('b', profile: 'gone'),
        _item('c', food: 'missing'),
      ],
      [_food('f1')],
    );
    expect(list.isEmpty, isTrue);
    expect(list.meals, isEmpty);
  });

  test('a unit of grams does not convert again', () {
    final list = _list(
      [_item('a', quantity: 250)],
      [_food('f1', unit: 'g', grams: 1)],
    );
    final row = list.sections.single.rows.single;
    expect(row.grams, 250);
    expect(row.unitIsGram, isTrue);
  });

  test('groups follow the workbook order, then new groups by name', () {
    final list = _list(
      [
        for (final n in [1, 2, 3, 4, 5]) _item('i$n', food: 'f$n'),
      ],
      [
        _food('f1', group: 'Trái cây'),
        _food('f2', group: 'Rau củ'),
        _food('f3', group: 'Bánh'),
        _food('f4', group: 'Aa mới'),
        _food('f5', group: ''),
      ],
    );
    expect(
      [for (final s in list.sections) s.group],
      ['Rau củ', 'Trái cây', 'Aa mới', 'Bánh', ''],
    );
  });

  test('rows in a group follow sort_order, then name', () {
    final list = _list(
      [
        for (final n in [1, 2, 3]) _item('i$n', food: 'f$n'),
      ],
      [
        _food('f1', name: 'Cải', sortOrder: 2),
        _food('f2', name: 'Bí'),
        _food('f3', name: 'Ớt', sortOrder: 1),
      ],
    );
    expect(
      [for (final r in list.sections.single.rows) r.foodId],
      ['f3', 'f1', 'f2'],
    );
  });

  test('ready-made foods go to their own section', () {
    final list = _list(
      [_item('a'), _item('b', food: 'f2')],
      [_food('f1'), _food('f2', shopping: FoodShopping.readyMade)],
    );
    expect(list.sections.single.rows.single.foodId, 'f1');
    expect(list.readyMade.single.foodId, 'f2');
  });

  test('by meal: each meal of the range, in time order, with the parts', () {
    final list = _list(
      [
        _item('a', day: _day.addDays(1), meal: MealType.snack),
        _item('b'),
        _item('c', profile: 'p2'),
      ],
      [_food('f1')],
    );
    expect(
      [for (final m in list.meals) (m.day, m.meal)],
      [(_day, MealType.dinner), (_day.addDays(1), MealType.snack)],
    );
    expect(list.meals.first.rows.single.parts, hasLength(2));
    expect(list.meals.first.rows.single.quantity, 2);
  });

  test('uses the short name when there is one', () {
    final list = _list(
      [_item('a')],
      [_food('f1', name: 'Cơm trắng').copyWith(shortName: 'Cơm')],
    );
    expect(list.sections.single.rows.single.name, 'Cơm');
  });
}
