import 'package:meta/meta.dart';
import 'package:our_money/domain/nutrition/energy_plan.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_totals.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// How many weeks the weekly table shows at a time (FR-77).
const int weekTablePageSize = 7;

/// One plan week of the weekly table (FR-77). Days after today count for the
/// plan only, never for what was eaten.
@immutable
final class WeekRow {
  /// Creates a row. Use [weekTable].
  const new({
    required this.number,
    required this.start,
    required this.end,
    required this.planKcal,
    required this.actualKcal,
    required this.weekTarget,
    required this.overDays,
    required this.deficitDone,
    required this.deficitNeeded,
    required this.cumulativeDone,
    required this.cumulativeNeeded,
    required this.planWeightEndKg,
    required this.avgWeightKg,
    required this.avgProteinG,
  });

  /// The week number, 1 for the week of the start day.
  final int number;

  /// The first day.
  final CalendarDay start;

  /// The last day.
  final CalendarDay end;

  /// The kcal of the plan over the week (items outside the plan left out).
  final double planKcal;

  /// The kcal eaten from the first day to today (skipped items left out).
  final double actualKcal;

  /// The kcal target of the week: ★ times 7 (Q-NUT-1).
  final double weekTarget;

  /// Days that went over the target or over TDEE.
  final int overDays;

  /// The deficit reached: the sum of TDEE minus kcal over the days with data.
  final double deficitDone;

  /// The deficit the plan needs in a week: the applied deficit times 7.
  final double deficitNeeded;

  /// The deficit reached from week 1 to the end of this week.
  final double cumulativeDone;

  /// The deficit needed from week 1 to the end of this week.
  final double cumulativeNeeded;

  /// The planned weight at the end of the week, in kg.
  final double planWeightEndKg;

  /// The mean of the weigh-ins of the week, or `null` with none.
  final double? avgWeightKg;

  /// The mean protein per day, in grams: the sum over seven days.
  final double avgProteinG;

  /// The target minus what was eaten: positive is what is left ("Còn dư"),
  /// negative is how far over ("Vượt").
  double get remainingKcal => weekTarget - actualKcal;

  /// The weight lost so far by what was reached, in kg (7700 kcal a kg).
  double get estimatedLossKg => deficitDone / kcalPerKg;

  @override
  bool operator ==(Object other) =>
      other is WeekRow &&
      other.number == number &&
      other.start == start &&
      other.end == end &&
      other.planKcal == planKcal &&
      other.actualKcal == actualKcal &&
      other.weekTarget == weekTarget &&
      other.overDays == overDays &&
      other.deficitDone == deficitDone &&
      other.deficitNeeded == deficitNeeded &&
      other.cumulativeDone == cumulativeDone &&
      other.cumulativeNeeded == cumulativeNeeded &&
      other.planWeightEndKg == planWeightEndKg &&
      other.avgWeightKg == avgWeightKg &&
      other.avgProteinG == avgProteinG;

  @override
  int get hashCode => Object.hash(
    number,
    start,
    end,
    planKcal,
    actualKcal,
    weekTarget,
    overDays,
    deficitDone,
    deficitNeeded,
    cumulativeDone,
    cumulativeNeeded,
    planWeightEndKg,
    avgWeightKg,
    avgProteinG,
  );

  @override
  String toString() => 'WeekRow($number)';
}

/// The row "Cả kế hoạch": the deficit over every week of the plan.
@immutable
final class PlanDeficitTotal {
  /// Creates the total. Use [weekTable].
  const new({required this.done, required this.needed});

  /// The deficit reached over the whole plan so far.
  final double done;

  /// The deficit the whole plan needs: the applied deficit times its days.
  final double needed;

  /// How much deficit is missing, 0 when there is enough.
  double get missing => needed > done ? needed - done : 0;

  /// Whether the deficit is enough ("Đủ thâm hụt").
  bool get enough => missing.round() == 0;

  @override
  bool operator ==(Object other) =>
      other is PlanDeficitTotal && other.done == done && other.needed == needed;

  @override
  int get hashCode => Object.hash(done, needed);

  @override
  String toString() => 'PlanDeficitTotal()';
}

/// A page of the weekly table and the total of the plan.
@immutable
final class WeekTable {
  /// Creates the table. Use [weekTable].
  const new({required this.rows, required this.total, required this.planWeeks});

  /// The weeks asked for, in order.
  final List<WeekRow> rows;

  /// The deficit over the whole plan.
  final PlanDeficitTotal total;

  /// How many weeks the plan has (0 for a profile that does not lose weight).
  final int planWeeks;

  @override
  bool operator ==(Object other) =>
      other is WeekTable &&
      other.total == total &&
      other.planWeeks == planWeeks &&
      other.rows.length == rows.length &&
      [for (var i = 0; i < rows.length; i++) rows[i] == other.rows[i]]
          .every((same) => same);

  @override
  int get hashCode => Object.hash(total, planWeeks, rows.length);

  @override
  String toString() => 'WeekTable()';
}

/// The weekly table of [profile] (FR-77): [count] weeks from week [fromWeek]
/// (1 is the week of the start day), the sum of what was eaten from [byDay]
/// (see `itemsByDay`, visible items only) up to [today], and the row for the
/// whole plan. [foods] holds deleted foods too. The plan is worked out from
/// [profile], never stored.
WeekTable weekTable({
  required NutritionProfile profile,
  required Map<CalendarDay, List<MealPlanItem>> byDay,
  required Map<String, NutritionFood> foods,
  required Iterable<WeightEntry> weights,
  required int fromWeek,
  required CalendarDay today,
  int count = weekTablePageSize,
}) {
  final plan = energyPlan(profile);
  final planWeeks = plan.days ~/ 7;
  final first = fromWeek < 1 ? 1 : fromWeek;
  final last = first + (count < 1 ? 1 : count) - 1;
  final through = last > planWeeks ? last : planWeeks;
  final live = [
    for (final entry in weights)
      if (entry.profileId == profile.id && entry.deletedAt == null) entry,
  ];
  final needPerWeek = plan.appliedDeficit * 7;
  final rows = <WeekRow>[];
  var cumulativeDone = 0.0;
  var planDone = 0.0;
  for (var number = 1; number <= through; number++) {
    final start = profile.planStartOn.addDays((number - 1) * 7);
    final end = start.addDays(6);
    var planKcal = 0.0;
    var actualKcal = 0.0;
    var protein = 0.0;
    var overDays = 0;
    var done = 0.0;
    for (var day = start; day.compareTo(end) <= 0; day = day.addDays(1)) {
      final totals = dayTotals(byDay[day] ?? const [], foods, profile.id, day);
      planKcal += totals.plan.kcal;
      if (day.compareTo(today) > 0) continue;
      final kcal = totals.actual.kcal;
      actualKcal += kcal;
      protein += totals.actual.protein;
      final status = dayStatus(kcal, plan);
      if (status == DayStatus.overTarget || status == DayStatus.overTdee) {
        overDays++;
      }
      if (status != DayStatus.noData) done += plan.tdee - kcal;
    }
    cumulativeDone += done;
    if (number <= planWeeks) planDone += done;
    if (number < first || number > last) continue;
    final weighed = [
      for (final entry in live)
        if (!entry.occurredOn.isBefore(start) && !entry.occurredOn.isAfter(end))
          entry.weightKg,
    ];
    final cumulativeNeeded = needPerWeek * number;
    final capped = cumulativeNeeded < plan.totalDeficit
        ? cumulativeNeeded
        : plan.totalDeficit;
    rows.add(
      WeekRow(
        number: number,
        start: start,
        end: end,
        planKcal: planKcal,
        actualKcal: actualKcal,
        weekTarget: plan.weeklyTarget,
        overDays: overDays,
        deficitDone: done,
        deficitNeeded: needPerWeek,
        cumulativeDone: cumulativeDone,
        cumulativeNeeded: cumulativeNeeded,
        planWeightEndKg: profile.startWeightKg - capped / kcalPerKg,
        avgWeightKg: weighed.isEmpty
            ? null
            : weighed.reduce((a, b) => a + b) / weighed.length,
        avgProteinG: protein / 7,
      ),
    );
  }
  return WeekTable(
    rows: rows,
    total: PlanDeficitTotal(
      done: planDone,
      needed: plan.appliedDeficit * plan.days,
    ),
    planWeeks: planWeeks,
  );
}

/// The deficit of a profile up to today (FR-77).
@immutable
final class DeficitToDate {
  /// Creates the summary. Use [deficitToDate].
  const new({required this.done, required this.needed, required this.weeks});

  /// The deficit reached from the start day to today.
  final double done;

  /// The deficit the plan needs from the start day to today.
  final double needed;

  /// The weeks from week 1 to the current one, for the chart.
  final List<WeekRow> weeks;

  /// The weight lost so far by [done], in kg.
  double get estimatedLossKg => done / kcalPerKg;

  @override
  bool operator ==(Object other) =>
      other is DeficitToDate &&
      other.done == done &&
      other.needed == needed &&
      other.weeks.length == weeks.length &&
      [for (var i = 0; i < weeks.length; i++) weeks[i] == other.weeks[i]]
          .every((same) => same);

  @override
  int get hashCode => Object.hash(done, needed, weeks.length);

  @override
  String toString() => 'DeficitToDate()';
}

/// The deficit reached and needed from the start day to [today], and the
/// weeks up to the current one (at most the plan's weeks, at least one), or
/// `null` before the start day.
DeficitToDate? deficitToDate({
  required NutritionProfile profile,
  required Map<CalendarDay, List<MealPlanItem>> byDay,
  required Map<String, NutritionFood> foods,
  required CalendarDay today,
}) {
  final week = planWeekOf(profile, today);
  if (week == null) return null;
  final plan = energyPlan(profile);
  final planWeeks = plan.days ~/ 7;
  final shown = week.number < planWeeks ? week.number : planWeeks;
  final table = weekTable(
    profile: profile,
    byDay: byDay,
    foods: foods,
    weights: const [],
    fromWeek: 1,
    count: week.number,
    today: today,
  );
  final elapsed = today.utcMidnight
      .difference(profile.planStartOn.utcMidnight)
      .inDays;
  final needDays = elapsed + 1 < plan.days ? elapsed + 1 : plan.days;
  // Days after the plan's last week are not part of the plan's deficit.
  final countedWeeks = planWeeks > 0 && week.number > planWeeks
      ? planWeeks
      : week.number;
  return DeficitToDate(
    done: table.rows[countedWeeks - 1].cumulativeDone,
    needed: plan.appliedDeficit * needDays,
    weeks: table.rows.take(shown < 1 ? 1 : shown).toList(),
  );
}
