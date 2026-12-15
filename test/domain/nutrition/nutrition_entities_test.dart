import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/shopping_tick.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/period/calendar_day.dart';

import 'nutrition_fixtures.dart';

void main() {
  group('toString keeps health and meal data out of logs (AD-15)', () {
    test('NutritionFood shows the ID only', () {
      final text = food()
          .copyWith(shortName: 'Cơm', note: 'ghi chú')
          .toString();
      expect(text, 'NutritionFood(f1)');
    });

    test('NutritionProfile shows the ID only', () {
      final text = profile().toString();
      expect(text, 'NutritionProfile(p1)');
    });

    test('MealPlanItem shows the ID only', () {
      final text = item(quantity: 2.5)
          .copyWith(cooking: 'kho', note: 'ít muối')
          .toString();
      expect(text, 'MealPlanItem(i1)');
    });

    test('WeightEntry and ShoppingTick show the ID only', () {
      final weight = WeightEntry(
        id: 'w1',
        profileId: 'p1',
        occurredOn: CalendarDay(2026, 12, 1),
        weightKg: 61.5,
        editedAt: DateTime.utc(2026, 12),
        note: 'sau tập',
      );
      expect(weight.toString(), 'WeightEntry(w1)');
      final tick = ShoppingTick(
        id: 't1',
        rangeKey: '202612014-202612021',
        foodId: 'f1',
        bought: true,
        editedAt: DateTime.utc(2026, 12),
      );
      expect(tick.toString(), 'ShoppingTick(t1)');
    });

    test('NutritionSettings shows only the switch', () {
      final settings = NutritionSettings(
        editedAt: DateTime.utc(2026, 12),
        enabled: true,
        consentId: 'c1',
      );
      expect(settings.toString(), 'NutritionSettings(enabled: true)');
    });
  });

  group('wire names', () {
    test('activity factors are 1.2, 1.375, 1.55, 1.725 and 1.9', () {
      expect(NutritionActivity.values.map((a) => a.factor), [
        1.2,
        1.375,
        1.55,
        1.725,
        1.9,
      ]);
    });

    test('fromWire reads a stored value and refuses others', () {
      expect(
        NutritionActivity.fromWire('very_active'),
        NutritionActivity.veryActive,
      );
      expect(NutritionSex.fromWire('x'), isNull);
      expect(FoodShopping.fromWire('ready_made'), FoodShopping.readyMade);
    });
  });
}
