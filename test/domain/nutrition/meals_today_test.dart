import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/nutrition/energy_plan.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/meals_today.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_totals.dart';
import 'package:our_money/domain/period/calendar_day.dart';

import 'nutrition_fixtures.dart' as fixtures;

final CalendarDay _day = CalendarDay(2026, 12, 13);
final CalendarDay _today = CalendarDay(2026, 12, 13);

MealPlanItem _item(
  String id, {
  String profileId = 'p1',
  CalendarDay? day,
  MealType meal = MealType.lunch,
  String foodId = 'f1',
  double quantity = 1,
  ItemStatus status = ItemStatus.open,
  bool unplanned = false,
  String? cooking,
  int? sortOrder,
}) => fixtures
    .item(
      id: id,
      profileId: profileId,
      occurredOn: day ?? _day,
      foodId: foodId,
      quantity: quantity,
      status: status,
      unplanned: unplanned,
    )
    .copyWith(meal: meal, cooking: cooking, sortOrder: sortOrder);

Map<String, NutritionFood> _foods([List<NutritionFood> extra = const []]) => {
  'f1': fixtures.food(),
  'f2': fixtures.food(id: 'f2', unit: 'g', gramsPerUnit: 1),
  for (final food in extra) food.id: food,
};

void main() {
  group('personIntake', () {
    final profile = fixtures.profile(planStartOn: CalendarDay(2026, 12, 7));
    final plan = energyPlan(profile);

    PersonIntake intake(
      List<MealPlanItem> items, {
      CalendarDay? day,
      CalendarDay? today,
      Map<String, NutritionFood>? foods,
    }) => personIntake(
      byDay: itemsByDay(items),
      foods: foods ?? _foods(),
      profile: profile,
      plan: plan,
      day: day ?? _day,
      today: today ?? _today,
    );

    test('past and today use what was eaten, not the skipped items', () {
      final result = intake([
        _item('a', status: ItemStatus.eaten),
        _item('b', status: ItemStatus.skipped),
        _item('c', unplanned: true, status: ItemStatus.eaten),
      ]);
      // One bát = 150 g = 300 kcal; a and c count, b does not.
      expect(result.kcal, closeTo(600, 1e-9));
      expect(result.isPlan, isFalse);
      expect(result.status, dayStatus(600, plan));
    });

    test('a future day shows the plan total, unplanned items left out', () {
      final result = intake([
        _item('a', day: CalendarDay(2026, 12, 14)),
        _item('b', day: CalendarDay(2026, 12, 14), unplanned: true),
      ], day: CalendarDay(2026, 12, 14));
      expect(result.isPlan, isTrue);
      expect(result.kcal, closeTo(300, 1e-9));
    });

    test('a day with nothing is "no data"', () {
      final result = intake(const []);
      expect(result.kcal, 0);
      expect(result.status, DayStatus.noData);
    });

    test('the week adds the days from its first day to today', () {
      final result = intake([
        _item('a', day: CalendarDay(2026, 12, 7), status: ItemStatus.eaten),
        _item('b', day: CalendarDay(2026, 12, 13), status: ItemStatus.eaten),
        // After the day shown: not in "so far".
        _item('c', day: CalendarDay(2026, 12, 14), status: ItemStatus.eaten),
      ]);
      expect(result.weekNumber, 1);
      expect(result.weekKcal, closeTo(600, 1e-9));
      expect(result.weekTarget, plan.weeklyTarget);
    });

    test('the week of a future day adds plan totals from the week start', () {
      final result = intake([
        // Future days count by plan, unplanned left out.
        _item('c', day: CalendarDay(2026, 12, 14)),
        _item('d', day: CalendarDay(2026, 12, 14), unplanned: true),
        _item('e', day: CalendarDay(2026, 12, 15)),
      ], day: CalendarDay(2026, 12, 15));
      expect(result.weekNumber, 2);
      expect(result.weekKcal, closeTo(600, 1e-9));
    });

    test('a past day shows the week up to today, not up to that day', () {
      final result = intake([
        _item('a', day: CalendarDay(2026, 12, 8), status: ItemStatus.eaten),
        _item('b', day: CalendarDay(2026, 12, 12), status: ItemStatus.eaten),
      ], day: CalendarDay(2026, 12, 9));
      expect(result.isPlan, isFalse);
      expect(result.weekKcal, closeTo(600, 1e-9));
    });

    test('a day after today shows the plan of the whole week', () {
      final result = intake([
        _item('a', day: CalendarDay(2026, 12, 14)),
        _item('b', day: CalendarDay(2026, 12, 18)),
      ], day: CalendarDay(2026, 12, 15));
      expect(result.isPlan, isTrue);
      expect(result.weekKcal, closeTo(600, 1e-9));
    });

    test('before the plan start there is no week', () {
      final result = intake(const [], day: CalendarDay(2026, 12, 1));
      expect(result.weekNumber, isNull);
      expect(result.weekKcal, 0);
    });

    test('a deleted food still counts in an old item', () {
      final result = intake(
        [_item('a', foodId: 'f9', status: ItemStatus.eaten)],
        foods: _foods([fixtures.food(id: 'f9', deletedAt: DateTime.utc(2026))]),
      );
      expect(result.kcal, closeTo(300, 1e-9));
    });
  });

  group('mealGroups', () {
    test('every meal is there, in order, empty ones with no rows', () {
      final groups = mealGroups(
        byDay: itemsByDay([_item('a', meal: MealType.dinner)]),
        foods: _foods(),
        profileIds: ['p1'],
        day: _day,
      );
      expect([for (final g in groups) g.meal], MealType.values);
      expect([for (final g in groups) g.rows.length], [0, 0, 0, 1]);
    });

    test('one person keeps each item as a row, in plan order', () {
      final groups = mealGroups(
        byDay: itemsByDay([
          _item('a', sortOrder: 2, cooking: 'luộc'),
          _item('b', sortOrder: 1),
        ]),
        foods: _foods(),
        profileIds: ['p1'],
        day: _day,
      );
      final lunch = groups[1];
      expect([for (final r in lunch.rows) r.parts.single.itemId], ['b', 'a']);
      expect(lunch.rows.last.cooking, 'luộc');
    });

    test('the household joins the same food and cooking in one meal', () {
      final groups = mealGroups(
        byDay: itemsByDay([
          _item('a', quantity: 1, cooking: 'luộc'),
          _item('b', profileId: 'p2', quantity: 2, cooking: 'luộc'),
          _item('c', profileId: 'p2', quantity: 1, cooking: 'chiên'),
          _item('d', foodId: 'f2', quantity: 100),
        ]),
        foods: _foods(),
        profileIds: ['p1', 'p2'],
        day: _day,
      );
      final lunch = groups[1];
      expect(lunch.rows.length, 3);
      final joined = lunch.rows.firstWhere(
        (row) => row.foodId == 'f1' && row.cooking == 'luộc',
      );
      expect(joined.people, 2);
      expect(joined.quantity, 3);
      expect(joined.kcal, closeTo(900, 1e-9));
      expect([for (final p in joined.parts) p.profileId], ['p1', 'p2']);
    });

    test('the status of a joined row is the shared one, else open', () {
      MealRow row(ItemStatus a, ItemStatus b) => mealGroups(
        byDay: itemsByDay([
          _item('a', status: a),
          _item('b', profileId: 'p2', status: b),
        ]),
        foods: _foods(),
        profileIds: ['p1', 'p2'],
        day: _day,
      )[1].rows.single;
      expect(row(ItemStatus.eaten, ItemStatus.eaten).status, ItemStatus.eaten);
      expect(row(ItemStatus.eaten, ItemStatus.skipped).status, ItemStatus.open);
    });

    test(
      'items of other days, other people and unknown foods are left out',
      () {
        final groups = mealGroups(
          byDay: itemsByDay([
            _item('a'),
            _item('b', day: CalendarDay(2026, 12, 14)),
            _item('c', profileId: 'p3'),
            _item('d', foodId: 'nope'),
          ]),
          foods: _foods(),
          profileIds: ['p1', 'p2'],
          day: _day,
        );
        expect(groups[1].rows.length, 1);
      },
    );

    test('the meal kcal leaves out skipped items', () {
      final groups = mealGroups(
        byDay: itemsByDay([
          _item('a', status: ItemStatus.eaten),
          _item('b', status: ItemStatus.skipped),
        ]),
        foods: _foods(),
        profileIds: ['p1'],
        day: _day,
      );
      expect(groups[1].kcal, closeTo(300, 1e-9));
    });

    test('a deleted food is flagged; the short name wins', () {
      final food = fixtures
          .food(id: 'f9', deletedAt: DateTime.utc(2026))
          .copyWith(shortName: 'Cơm');
      final row = mealGroups(
        byDay: itemsByDay([_item('a', foodId: 'f9')]),
        foods: _foods([food]),
        profileIds: ['p1'],
        day: _day,
      )[1].rows.single;
      expect(row.foodDeleted, isTrue);
      expect(row.name, 'Cơm');
    });
  });

  group('row equality (the Today list keeps the widget of an equal row)', () {
    MealRowPart part({
      String itemId = 'i1',
      String profileId = 'p1',
      double quantity = 1,
      double kcal = 300,
      ItemStatus status = ItemStatus.open,
    }) => MealRowPart(
      itemId: itemId,
      profileId: profileId,
      quantity: quantity,
      kcal: kcal,
      status: status,
    );

    MealRow row({
      String foodId = 'f1',
      String name = 'Cơm',
      String unit = 'bát',
      String? cooking,
      bool foodDeleted = false,
      bool unplanned = false,
      List<MealRowPart>? parts,
    }) => MealRow(
      foodId: foodId,
      name: name,
      unit: unit,
      cooking: cooking,
      foodDeleted: foodDeleted,
      unplanned: unplanned,
      parts: parts ?? [part()],
    );

    test('the same content is equal and has the same hash', () {
      expect(row(), row());
      expect(row().hashCode, row().hashCode);
      expect(part(), part());
      expect(part().hashCode, part().hashCode);
    });

    test('each field of a part makes it different', () {
      expect(part(), isNot(part(itemId: 'i2')));
      expect(part(), isNot(part(profileId: 'p2')));
      expect(part(), isNot(part(quantity: 2)));
      expect(part(), isNot(part(kcal: 400)));
      expect(part(), isNot(part(status: ItemStatus.eaten)));
    });

    test('each field of a row makes it different', () {
      expect(row(), isNot(row(foodId: 'f2')));
      expect(row(), isNot(row(name: 'Phở')));
      expect(row(), isNot(row(unit: 'tô')));
      expect(row(), isNot(row(cooking: 'nấu')));
      expect(row(), isNot(row(foodDeleted: true)));
      expect(row(), isNot(row(unplanned: true)));
      expect(row(), isNot(row(parts: [part(quantity: 2)])));
      expect(
        row(),
        isNot(
          row(
            parts: [
              part(),
              part(itemId: 'i2'),
            ],
          ),
        ),
      );
    });
  });

  test('nextMealAt follows the clock', () {
    expect(nextMealAt(0), MealType.breakfast);
    expect(nextMealAt(9), MealType.breakfast);
    expect(nextMealAt(10), MealType.lunch);
    expect(nextMealAt(13), MealType.lunch);
    expect(nextMealAt(14), MealType.snack);
    expect(nextMealAt(16), MealType.snack);
    expect(nextMealAt(17), MealType.dinner);
    expect(nextMealAt(23), MealType.dinner);
  });
}
