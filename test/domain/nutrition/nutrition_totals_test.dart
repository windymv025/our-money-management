import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/nutrition/energy_plan.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_totals.dart';
import 'package:our_money/domain/period/calendar_day.dart';

import 'nutrition_fixtures.dart';

void main() {
  planWeightTests();
  final day = CalendarDay(2026, 12, 1);

  group('itemNutrients', () {
    test('grams are quantity times grams per unit', () {
      final nutrients = itemNutrients(item(quantity: 2), food());
      expect(nutrients.grams, 300);
      expect(nutrients.kcal, 600);
      expect(nutrients.protein, 30);
      expect(nutrients.carb, 60);
      expect(nutrients.fat, 24);
    });

    test('the unit g counts one gram per unit', () {
      final nutrients = itemNutrients(
        item(quantity: 50),
        food(unit: 'g', gramsPerUnit: 999),
      );
      expect(nutrients.grams, 50);
      expect(nutrients.kcal, 100);
    });
  });

  group('dayTotals', () {
    final foods = {'f1': food()};

    test('plan skips unplanned items, actual skips skipped items', () {
      final items = [
        item(id: 'open'),
        item(id: 'eaten', status: ItemStatus.eaten),
        item(id: 'skipped', status: ItemStatus.skipped),
        item(id: 'extra', status: ItemStatus.eaten, unplanned: true),
      ];
      final totals = dayTotals(items, foods, 'p1', day);
      expect(totals.plan.kcal, 900);
      expect(totals.actual.kcal, 900);
      expect(totals.plan.grams, 450);
    });

    test('other days, other profiles and deleted items do not count', () {
      final items = [
        item(id: 'a', occurredOn: day.addDays(1)),
        item(id: 'b', profileId: 'p2'),
        item(id: 'c', deletedAt: DateTime.utc(2026, 12, 2)),
      ];
      final totals = dayTotals(items, foods, 'p1', day);
      expect(totals.plan, Nutrients.zero);
      expect(totals.actual, Nutrients.zero);
    });

    test('a deleted food still counts; an unknown food counts for nothing', () {
      final deleted = {'f1': food(deletedAt: DateTime.utc(2026, 12, 2))};
      expect(dayTotals([item()], deleted, 'p1', day).actual.kcal, 300);
      expect(dayTotals([item()], const {}, 'p1', day).actual.kcal, 0);
    });
  });

  group('visibleItems', () {
    test('hides items of a deleted or unknown profile and deleted items', () {
      final items = [
        item(id: 'live'),
        item(id: 'gone', profileId: 'p2'),
        item(id: 'ghost', profileId: 'p3'),
        item(id: 'dead', deletedAt: DateTime.utc(2026, 12, 2)),
      ];
      final profiles = [
        profile(),
        profile(id: 'p2', deletedAt: DateTime.utc(2026, 12, 2)),
      ];
      expect([for (final i in visibleItems(items, profiles)) i.id], ['live']);
    });
  });
}

void planWeightTests() {
  final person = profile(
    startWeightKg: 70,
    goalWeightKg: 68,
    planStartOn: CalendarDay(2026, 12, 1),
  );
  final plan = energyPlan(person);

  group('planWeightOn', () {
    test('is the start weight before and on the start day', () {
      expect(planWeightOn(plan, person, CalendarDay(2026, 11, 1)), 70);
      expect(planWeightOn(plan, person, CalendarDay(2026, 12, 1)), 70);
    });

    test('falls by the applied deficit per day over 7700', () {
      final weight = planWeightOn(plan, person, CalendarDay(2026, 12, 11));
      expect(weight, closeTo(70 - 10 * plan.appliedDeficit / 7700, 1e-9));
    });

    test('stops at the goal weight after the total deficit', () {
      expect(
        planWeightOn(plan, person, CalendarDay(2027, 12, 1)),
        closeTo(68, 1e-9),
      );
    });

    test('stays at the start weight with no deficit', () {
      final up = profile(goalWeightKg: 80, startWeightKg: 70);
      expect(planWeightOn(energyPlan(up), up, CalendarDay(2027, 1, 1)), 70);
    });
  });
}
