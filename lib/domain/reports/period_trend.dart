// The trend of the income and the expense over consecutive periods (Báo cáo
// › Xu hướng, FR-26, Story 10.3). Pure functions of a ledger snapshot,
// computed every time, never stored (AD-11).

import 'package:meta/meta.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/reports/event_scope.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';

/// How many periods the trend shows.
const int trendPeriodCount = 6;

/// The income and the expense of one period of the trend, in minor units of
/// the main currency.
@immutable
final class TrendPoint {
  /// Creates the point of [period].
  const new({
    required this.period,
    required this.label,
    required this.income,
    required this.expense,
  });

  /// The period.
  final Period period;

  /// The label of [period] (`YYYY-MM`).
  final String label;

  /// The income of the period; 0 when it has none.
  final int income;

  /// The expense of the period; negative when refunds outweigh it.
  final int expense;

  /// What is left: [income] minus [expense].
  int get remaining => income - expense;

  @override
  bool operator ==(Object other) =>
      other is TrendPoint &&
      other.period == period &&
      other.label == label &&
      other.income == income &&
      other.expense == expense;

  @override
  int get hashCode => Object.hash(period, label, income, expense);

  // An amount is kept out of logs.
  @override
  String toString() => 'TrendPoint($label)';
}

/// The [count] periods that end with the one that holds [anchor], oldest
/// first, periods starting on day [startDay] of each month.
List<Period> trendPeriods({
  required CalendarDay anchor,
  required int startDay,
  int count = trendPeriodCount,
}) {
  assert(count >= 1, 'at least one period');
  var period = periodOf(anchor, startDay: startDay);
  final periods = <Period>[period];
  while (periods.length < count) {
    final start = period.start;
    // Calendar arithmetic: a day is not always 24 hours.
    final before = DateTime.utc(start.year, start.month, start.day - 1);
    period = periodOf(
      CalendarDay(before.year, before.month, before.day),
      startDay: startDay,
    );
    periods.add(period);
  }
  return periods.reversed.toList(growable: false);
}

/// The income and the expense of each of the [count] periods that end with
/// the one that holds [anchor], oldest first, in minor units of
/// [mainCurrency].
///
/// Every period adds up with the one rule of the reports: without
/// [categoryId] it is [incomeExpenseTotals]; with it, the row of that
/// top-level category in [categoryBreakdown] (its subcategories included),
/// for the income and for the expense, 0 when the category has no row. A
/// period without transactions is a point at 0. With [excludeAdjustments],
/// balance adjustments are left out of every period.
List<TrendPoint> periodTrend(
  LedgerSnapshot snapshot, {
  required CalendarDay anchor,
  required int startDay,
  required String mainCurrency,
  bool excludeAdjustments = false,
  EventScope eventScope = EventScope.all,
  String? categoryId,
  int count = trendPeriodCount,
}) {
  int rowAmount(
    CategoryKind kind,
    CalendarDay from,
    CalendarDay to,
    String id,
  ) {
    final breakdown = categoryBreakdown(
      snapshot,
      from: from,
      to: to,
      mainCurrency: mainCurrency,
      kind: kind,
      subcategories: false,
      excludeAdjustments: excludeAdjustments,
      eventScope: eventScope,
    );
    for (final row in breakdown.rows) {
      if (row.categoryId == id && !row.isAccount) return row.amount;
    }
    return 0;
  }

  return [
    for (final period in trendPeriods(
      anchor: anchor,
      startDay: startDay,
      count: count,
    ))
      () {
        final from = CalendarDay(
          period.start.year,
          period.start.month,
          period.start.day,
        );
        final to = CalendarDay(
          period.end.year,
          period.end.month,
          period.end.day,
        );
        final totals = categoryId == null
            ? incomeExpenseTotals(
                snapshot,
                from: from,
                to: to,
                mainCurrency: mainCurrency,
                excludeAdjustments: excludeAdjustments,
                eventScope: eventScope,
              )
            : (
                income: rowAmount(CategoryKind.income, from, to, categoryId),
                expense: rowAmount(CategoryKind.expense, from, to, categoryId),
              );
        return TrendPoint(
          period: period,
          label: periodLabelOf(period),
          income: totals.income,
          expense: totals.expense,
        );
      }(),
  ];
}

/// The point of [points] with the largest expense (the largest income with
/// [income]) above 0, the earliest when two tie, or `null` when none is
/// above 0. A negative expense (refunds) is never the largest.
TrendPoint? highestTrendPoint(List<TrendPoint> points, {bool income = false}) {
  TrendPoint? best;
  var bestAmount = 0;
  for (final point in points) {
    final amount = income ? point.income : point.expense;
    if (amount > bestAmount) {
      best = point;
      bestAmount = amount;
    }
  }
  return best;
}
