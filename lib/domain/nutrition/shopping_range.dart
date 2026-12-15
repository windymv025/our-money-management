import 'package:meta/meta.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// One meal of one day, such as dinner of 14 December 2026 (FR-76).
///
/// Its code is `YYYYMMDD` plus the meal number (1 breakfast to 4 dinner), so
/// codes sort in time order.
@immutable
final class MealCode implements Comparable<MealCode> {
  /// The [meal] of [day].
  const new(this.day, this.meal);

  /// The day.
  final CalendarDay day;

  /// The meal.
  final MealType meal;

  /// `YYYYMMDD` and the meal number, like `202612144`.
  String get code =>
      '${day.year.toString().padLeft(4, '0')}'
      '${day.month.toString().padLeft(2, '0')}'
      '${day.day.toString().padLeft(2, '0')}'
      '${meal.number}';

  @override
  int compareTo(MealCode other) {
    final byDay = day.compareTo(other.day);
    return byDay != 0 ? byDay : meal.number.compareTo(other.meal.number);
  }

  @override
  bool operator ==(Object other) =>
      other is MealCode && other.day == day && other.meal == meal;

  @override
  int get hashCode => Object.hash(day, meal);

  @override
  String toString() => 'MealCode($code)';
}

/// The meals a shopping list covers, first to last, both included.
@immutable
final class ShoppingRange {
  /// The range from [first] to [last].
  const new(this.first, this.last);

  /// The first meal.
  final MealCode first;

  /// The last meal.
  final MealCode last;

  /// `<first code>-<last code>`, the key of the shopping ticks.
  String get rangeKey => '${first.code}-${last.code}';

  /// Whether [day] and [meal] are inside the range.
  bool contains(CalendarDay day, MealType meal) {
    final code = MealCode(day, meal);
    return code.compareTo(first) >= 0 && code.compareTo(last) <= 0;
  }

  @override
  bool operator ==(Object other) =>
      other is ShoppingRange && other.first == first && other.last == last;

  @override
  int get hashCode => Object.hash(first, last);

  @override
  String toString() => 'ShoppingRange($rangeKey)';
}

/// The ready-made ranges of the shopping tab, as in the Excel workbook.
enum MealRangePreset {
  /// Tối nay + Sáng·Trưa·Phụ mai.
  tonightAndTomorrow,

  /// Tối nay + Sáng mai.
  tonightAndTomorrowMorning,

  /// Cả ngày hôm nay.
  today,

  /// Cả ngày mai.
  tomorrow,

  /// Cuối tuần (T7 + CN).
  weekend,

  /// Tuỳ chọn: the member picks both ends.
  custom,
}

/// The longest range the shopping list builds, in days.
const shoppingRangeMaxDays = 62;

/// The range of [preset] from [baseDate] (FR-76).
///
/// For [MealRangePreset.custom] pass [from] and [to]; a missing end or a
/// range that ends before it starts or spans over [shoppingRangeMaxDays] days
/// is an [InvalidDataFailure].
Result<ShoppingRange, Failure> mealRange(
  MealRangePreset preset,
  CalendarDay baseDate, {
  MealCode? from,
  MealCode? to,
}) {
  final next = baseDate.addDays(1);
  final ShoppingRange range;
  switch (preset) {
    case MealRangePreset.tonightAndTomorrow:
      range = ShoppingRange(
        MealCode(baseDate, MealType.dinner),
        MealCode(next, MealType.snack),
      );
    case MealRangePreset.tonightAndTomorrowMorning:
      range = ShoppingRange(
        MealCode(baseDate, MealType.dinner),
        MealCode(next, MealType.breakfast),
      );
    case MealRangePreset.today:
      range = ShoppingRange(
        MealCode(baseDate, MealType.breakfast),
        MealCode(baseDate, MealType.dinner),
      );
    case MealRangePreset.tomorrow:
      range = ShoppingRange(
        MealCode(next, MealType.breakfast),
        MealCode(next, MealType.dinner),
      );
    case MealRangePreset.weekend:
      // The workbook's `base + 7 - WEEKDAY(base)`, where Sunday is 1 and
      // Saturday 7: the base day itself on a Saturday, else the next one.
      final sundayFirst = baseDate.weekday % 7 + 1;
      final saturday = baseDate.addDays(7 - sundayFirst);
      range = ShoppingRange(
        MealCode(saturday, MealType.breakfast),
        MealCode(saturday.addDays(1), MealType.dinner),
      );
    case MealRangePreset.custom:
      if (from == null || to == null) return const Err(InvalidDataFailure());
      range = ShoppingRange(from, to);
  }
  if (range.last.compareTo(range.first) < 0) {
    return const Err(InvalidDataFailure());
  }
  if (range.last.day.utcMidnight
          .difference(range.first.day.utcMidnight)
          .inDays >=
      shoppingRangeMaxDays) {
    return const Err(InvalidDataFailure());
  }
  return Ok(range);
}
