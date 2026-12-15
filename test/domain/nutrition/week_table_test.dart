import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/nutrition/energy_plan.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/meals_today.dart';
import 'package:our_money/domain/nutrition/week_table.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/period/calendar_day.dart';

import 'nutrition_fixtures.dart';

WeightEntry _weight(String id, CalendarDay day, double kg, {DateTime? gone}) =>
    WeightEntry(
      id: id,
      profileId: 'p1',
      occurredOn: day,
      weightKg: kg,
      editedAt: DateTime.utc(2026, 12),
      deletedAt: gone,
    );

void main() {
  final today = CalendarDay(2026, 12, 14);
  final foods = {'f1': food()};

  // One item is one bát: 150 g, 300 kcal and 15 g protein.
  List<MealPlanItem> many(String prefix, CalendarDay day, int count) => [
    for (var i = 0; i < count; i++)
      item(id: '$prefix$i', occurredOn: day, status: ItemStatus.eaten),
  ];

  WeekTable table(
    List<MealPlanItem> items, {
    int fromWeek = 1,
    int count = 7,
    List<WeightEntry> weights = const [],
    CalendarDay? now,
    double goalWeightKg = 60,
  }) => weekTable(
    profile: profile(goalWeightKg: goalWeightKg),
    byDay: itemsByDay(items),
    foods: foods,
    weights: weights,
    fromWeek: fromWeek,
    today: now ?? today,
    count: count,
  );

  final plan = energyPlan(profile());

  test('a week with no data has the target and no deficit', () {
    final row = table(const []).rows.first;
    expect(row.number, 1);
    expect(row.start, CalendarDay(2026, 12, 1));
    expect(row.end, CalendarDay(2026, 12, 7));
    expect(row.planKcal, 0);
    expect(row.actualKcal, 0);
    expect(row.weekTarget, plan.weeklyTarget);
    expect(row.remainingKcal, plan.weeklyTarget);
    expect(row.overDays, 0);
    expect(row.deficitDone, 0);
    expect(row.avgWeightKg, isNull);
    expect(row.avgProteinG, 0);
  });

  test('a page has count weeks from the week asked for', () {
    final result = table(const [], fromWeek: 3, count: 2);
    expect(result.rows.map((row) => row.number), [3, 4]);
    expect(result.rows.first.start, CalendarDay(2026, 12, 15));
    expect(table(const []).rows, hasLength(7));
    expect(result.planWeeks, 10);
  });

  test('eaten days add kcal, the deficit and the average protein', () {
    final result = table([
      ...many('a', CalendarDay(2026, 12, 1), 3),
      ...many('b', CalendarDay(2026, 12, 2), 4),
    ]).rows.first;
    expect(result.actualKcal, closeTo(2100, 1e-9));
    expect(result.planKcal, closeTo(2100, 1e-9));
    expect(result.remainingKcal, closeTo(plan.weeklyTarget - 2100, 1e-9));
    expect(
      result.deficitDone,
      closeTo(plan.tdee - 900 + plan.tdee - 1200, 1e-9),
    );
    expect(result.estimatedLossKg, closeTo(result.deficitDone / 7700, 1e-12));
    expect(result.avgProteinG, closeTo(105 / 7, 1e-9));
    expect(result.cumulativeDone, result.deficitDone);
  });

  test('a day over the target or over TDEE is counted and goes over', () {
    final big = (plan.tdee / 300).ceil() + 1;
    final over = (plan.dailyTarget * 1.1 / 300).ceil() + 1;
    final result = table([
      ...many('a', CalendarDay(2026, 12, 1), big),
      ...many('b', CalendarDay(2026, 12, 2), over),
      ...many('c', CalendarDay(2026, 12, 3), 4),
    ]).rows.first;
    expect(result.overDays, 2);
    expect(result.remainingKcal, result.weekTarget - result.actualKcal);
    // An overeating day makes the deficit smaller, even negative.
    expect(
      result.deficitDone,
      lessThan(plan.tdee * 3 - (big + over + 4) * 300 + 1),
    );
  });

  test('a day where everything was skipped has no data', () {
    final skipped = [
      for (var i = 0; i < 3; i++)
        item(
          id: 's$i',
          occurredOn: CalendarDay(2026, 12, 4),
          status: ItemStatus.skipped,
        ),
    ];
    final row = table(skipped).rows.first;
    expect(row.actualKcal, 0);
    expect(row.deficitDone, 0);
    expect(row.planKcal, closeTo(900, 1e-9));
  });

  test('an unplanned dish counts as eaten and not in the plan', () {
    final row = table([
      item(
        id: 'u',
        occurredOn: CalendarDay(2026, 12, 5),
        unplanned: true,
        status: ItemStatus.eaten,
      ),
      item(id: 'p', occurredOn: CalendarDay(2026, 12, 5)),
    ]).rows.first;
    expect(row.planKcal, closeTo(300, 1e-9));
    expect(row.actualKcal, closeTo(600, 1e-9));
  });

  test('days after today count for the plan, not for what was eaten', () {
    final row = table([
      item(id: 'f', occurredOn: CalendarDay(2026, 12, 16)),
    ], fromWeek: 3).rows.first;
    expect(row.planKcal, closeTo(300, 1e-9));
    expect(row.actualKcal, 0);
    expect(row.deficitDone, 0);
  });

  test('the planned weight follows the need and stops at the goal', () {
    final result = table(const [], count: 12);
    final first = result.rows.first;
    expect(first.deficitNeeded, closeTo(plan.appliedDeficit * 7, 1e-9));
    expect(first.cumulativeNeeded, closeTo(plan.appliedDeficit * 7, 1e-9));
    expect(
      first.planWeightEndKg,
      closeTo(65 - plan.appliedDeficit * 7 / 7700, 1e-9),
    );
    final after = result.rows.last;
    expect(after.number, 12);
    // Past the expected day the need goes on but the weight stays at the goal.
    expect(after.deficitNeeded, closeTo(plan.appliedDeficit * 7, 1e-9));
    expect(after.cumulativeNeeded, greaterThan(plan.totalDeficit - 1e-9));
    expect(after.planWeightEndKg, closeTo(60, 1e-9));
  });

  test('the cumulative deficit adds the weeks from week 1', () {
    final items = [
      ...many('a', CalendarDay(2026, 12, 2), 3),
      ...many('b', CalendarDay(2026, 12, 9), 3),
    ];
    final rows = table(items, count: 2).rows;
    expect(rows[1].deficitDone, closeTo(plan.tdee - 900, 1e-9));
    expect(rows[1].cumulativeDone, closeTo(2 * (plan.tdee - 900), 1e-9));
    // A later page still counts from the start.
    expect(
      table(items, fromWeek: 2, count: 1).rows.first.cumulativeDone,
      closeTo(2 * (plan.tdee - 900), 1e-9),
    );
  });

  test('the average weight takes the live weigh-ins of the week', () {
    final rows = table(
      const [],
      weights: [
        _weight('w1', CalendarDay(2026, 12, 1), 65),
        _weight('w2', CalendarDay(2026, 12, 7), 64),
        _weight('w3', CalendarDay(2026, 12, 3), 10, gone: DateTime.utc(2026)),
        _weight('w4', CalendarDay(2026, 12, 8), 63),
      ],
    ).rows;
    expect(rows[0].avgWeightKg, closeTo(64.5, 1e-9));
    expect(rows[1].avgWeightKg, 63);
    expect(rows[2].avgWeightKg, isNull);
  });

  test('the whole plan is "enough" when the deficit reached covers it', () {
    final enough = weekTable(
      profile: profile(planWeeks: 1),
      byDay: const {},
      foods: foods,
      weights: const [],
      fromWeek: 1,
      today: today,
    );
    final planOne = energyPlan(profile(planWeeks: 1));
    expect(enough.total.needed, closeTo(planOne.appliedDeficit * 7, 1e-9));
    expect(enough.total.done, 0);
    expect(enough.total.enough, isFalse);
    expect(enough.total.missing, closeTo(enough.total.needed, 1e-9));
    const done = PlanDeficitTotal(done: 5000, needed: 4000);
    expect(done.enough, isTrue);
    expect(done.missing, 0);
  });

  test('the whole plan adds every week, not only the page', () {
    final result = table(
      many('a', CalendarDay(2026, 12, 2), 3),
      fromWeek: 5,
      count: 1,
    );
    expect(result.total.done, closeTo(plan.tdee - 900, 1e-9));
    expect(result.total.needed, closeTo(plan.appliedDeficit * 70, 1e-9));
  });

  test('a profile that does not lose weight needs no deficit', () {
    final flat = table(const [], goalWeightKg: 65);
    final row = flat.rows.first;
    expect(row.deficitNeeded, 0);
    expect(row.planWeightEndKg, 65);
    expect(flat.planWeeks, 10);
    expect(flat.total.needed, 0);
    expect(flat.total.enough, isTrue);
  });

  test('a deleted item or one of another profile does not count', () {
    final row = table([
      item(
        id: 'd',
        occurredOn: CalendarDay(2026, 12, 2),
        status: ItemStatus.eaten,
        deletedAt: DateTime.utc(2026, 12, 3),
      ),
      item(
        id: 'o',
        profileId: 'p2',
        occurredOn: CalendarDay(2026, 12, 2),
        status: ItemStatus.eaten,
      ),
    ]).rows.first;
    expect(row.actualKcal, 0);
  });

  group('deficitToDate', () {
    DeficitToDate? summary(List<MealPlanItem> items, {CalendarDay? now}) =>
        deficitToDate(
          profile: profile(),
          byDay: itemsByDay(items),
          foods: foods,
          today: now ?? today,
        );

    test('adds what was reached and what was needed up to today', () {
      final result = summary(many('a', CalendarDay(2026, 12, 10), 3))!;
      expect(result.done, closeTo(plan.tdee - 900, 1e-9));
      // 14 days from 1 to 14 December.
      expect(result.needed, closeTo(plan.appliedDeficit * 14, 1e-9));
      expect(result.estimatedLossKg, closeTo(result.done / 7700, 1e-12));
      expect(result.weeks.map((week) => week.number), [1, 2]);
    });

    test('stops at the last week of the plan', () {
      final result = summary(const [], now: CalendarDay(2027, 6, 1))!;
      expect(result.weeks, hasLength(10));
      expect(result.needed, closeTo(plan.appliedDeficit * 70, 1e-9));
    });

    test('does not count days after the last week of the plan', () {
      final result = summary(
        many('late', CalendarDay(2027, 3, 1), 3),
        now: CalendarDay(2027, 3, 2),
      )!;
      expect(result.done, 0);
      expect(result.needed, closeTo(plan.appliedDeficit * 70, 1e-9));
    });

    test('is null before the start day', () {
      expect(summary(const [], now: CalendarDay(2026, 11, 30)), isNull);
    });
  });

  test('the week line of the Today card is the table row', () {
    final items = [
      ...many('a', CalendarDay(2026, 12, 9), 2),
      ...many('b', CalendarDay(2026, 12, 14), 1),
    ];
    final intake = personIntake(
      byDay: itemsByDay(items),
      foods: foods,
      profile: profile(),
      plan: plan,
      day: today,
      today: today,
    );
    final row = table(items, fromWeek: 2, count: 1).rows.first;
    expect(intake.weekKcal, row.actualKcal);
    expect(intake.weekTarget, row.weekTarget);
  });
}
