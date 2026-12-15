import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/shopping_range.dart';
import 'package:our_money/domain/period/calendar_day.dart';

String _key(MealRangePreset preset, CalendarDay base) {
  final result = mealRange(preset, base);
  return (result as Ok<ShoppingRange, Failure>).value.rangeKey;
}

void main() {
  // Monday 14 December 2026 to Sunday 20 December 2026.
  final monday = CalendarDay(2026, 12, 14);
  final week = [for (var n = 0; n < 7; n++) monday.addDays(n)];

  test('a meal code is the day and the meal number', () {
    expect(MealCode(monday, MealType.dinner).code, '202612144');
    expect(
      MealCode(CalendarDay(2027, 1, 5), MealType.breakfast).code,
      '202701051',
    );
  });

  for (final day in week) {
    final next = day.addDays(1);
    String code(CalendarDay on, MealType meal) => MealCode(on, meal).code;

    group('base ${day.iso}', () {
      test('Tối nay + Sáng·Trưa·Phụ mai', () {
        expect(
          _key(MealRangePreset.tonightAndTomorrow, day),
          '${code(day, MealType.dinner)}-${code(next, MealType.snack)}',
        );
      });
      test('Tối nay + Sáng mai', () {
        expect(
          _key(MealRangePreset.tonightAndTomorrowMorning, day),
          '${code(day, MealType.dinner)}-${code(next, MealType.breakfast)}',
        );
      });
      test('Cả ngày hôm nay', () {
        expect(
          _key(MealRangePreset.today, day),
          '${code(day, MealType.breakfast)}-${code(day, MealType.dinner)}',
        );
      });
      test('Cả ngày mai', () {
        expect(
          _key(MealRangePreset.tomorrow, day),
          '${code(next, MealType.breakfast)}-${code(next, MealType.dinner)}',
        );
      });
      test('Cuối tuần is the next Saturday and the Sunday after it', () {
        // Saturday 19 December 2026 and Sunday 20; a Sunday base gives the
        // Saturday of the next week.
        final saturday = day.weekday == DateTime.sunday
            ? CalendarDay(2026, 12, 26)
            : CalendarDay(2026, 12, 19);
        expect(
          _key(MealRangePreset.weekend, day),
          '${code(saturday, MealType.breakfast)}-'
          '${code(saturday.addDays(1), MealType.dinner)}',
        );
      });
    });
  }

  test('the weekend of a Saturday is that Saturday', () {
    expect(
      _key(MealRangePreset.weekend, CalendarDay(2026, 12, 19)),
      '202612191-202612204',
    );
  });

  test('the weekend of a Sunday is the Saturday of the next week', () {
    expect(
      _key(MealRangePreset.weekend, CalendarDay(2026, 12, 20)),
      '202612261-202612274',
    );
  });

  test('a custom range runs from the first meal to the last', () {
    final result = mealRange(
      MealRangePreset.custom,
      monday,
      from: MealCode(monday, MealType.lunch),
      to: MealCode(monday.addDays(2), MealType.snack),
    );
    expect(
      (result as Ok<ShoppingRange, Failure>).value.rangeKey,
      '202612142-202612163',
    );
  });

  test('a custom range of one meal is valid', () {
    final meal = MealCode(monday, MealType.lunch);
    expect(
      mealRange(MealRangePreset.custom, monday, from: meal, to: meal).isOk,
      isTrue,
    );
  });

  test('a custom range that ends first is an error', () {
    expect(
      mealRange(
        MealRangePreset.custom,
        monday,
        from: MealCode(monday, MealType.dinner),
        to: MealCode(monday, MealType.lunch),
      ).isErr,
      isTrue,
    );
    expect(
      mealRange(
        MealRangePreset.custom,
        monday,
        from: MealCode(monday.addDays(1), MealType.breakfast),
        to: MealCode(monday, MealType.dinner),
      ).isErr,
      isTrue,
    );
  });

  test('a custom range without an end is an error', () {
    expect(mealRange(MealRangePreset.custom, monday).isErr, isTrue);
  });

  test('a custom range over the day limit is an error', () {
    final from = MealCode(monday, MealType.breakfast);
    MealCode at(int days) => MealCode(monday.addDays(days), MealType.dinner);
    final last = mealRange(
      MealRangePreset.custom,
      monday,
      from: from,
      to: at(shoppingRangeMaxDays - 1),
    );
    final over = mealRange(
      MealRangePreset.custom,
      monday,
      from: from,
      to: at(shoppingRangeMaxDays),
    );
    expect(last.isOk, isTrue);
    expect(over.isErr, isTrue);
  });

  test('contains is inclusive at both ends', () {
    final range = ShoppingRange(
      MealCode(monday, MealType.dinner),
      MealCode(monday.addDays(1), MealType.snack),
    );
    expect(range.contains(monday, MealType.lunch), isFalse);
    expect(range.contains(monday, MealType.dinner), isTrue);
    expect(range.contains(monday.addDays(1), MealType.snack), isTrue);
    expect(range.contains(monday.addDays(1), MealType.dinner), isFalse);
  });
}
