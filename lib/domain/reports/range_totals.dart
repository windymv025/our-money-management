import 'package:meta/meta.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/reports/book_days.dart';

/// The totals of one part of the book's range (a row of the "Tuần" or
/// "Tháng" view, FR-25): the income and expense of its days, in minor
/// units of the main currency.
@immutable
final class RangeTotals {
  /// Creates the totals of [range].
  const new({
    required this.range,
    required this.income,
    required this.expense,
    required this.hasTransactions,
  });

  /// The days of the row, both ends included.
  final DayRange range;

  /// The income of [range]: the sum of its days' income.
  final int income;

  /// The expense of [range]: the sum of its days' expense (negative when
  /// refunds outweigh it).
  final int expense;

  /// Whether a day of [range] has a transaction that shows (a transfer
  /// alone counts, though it adds nothing to the totals).
  final bool hasTransactions;

  /// What remains: [income] minus [expense].
  int get remaining => income - expense;

  @override
  bool operator ==(Object other) =>
      other is RangeTotals &&
      other.range == range &&
      other.income == income &&
      other.expense == expense &&
      other.hasTransactions == hasTransactions;

  @override
  int get hashCode => Object.hash(range, income, expense, hasTransactions);

  @override
  String toString() =>
      'RangeTotals(${range.first} – ${range.last}, income $income, '
      'expense $expense, $hasTransactions)';
}

/// The totals of each of [ranges] from the book [days] ([bookDays], grouped
/// by `occurredOn` only, AD-9), newest first (as the day list and Money
/// Manager).
///
/// A range that starts after [today] and has no transaction is left out
/// (no empty rows for the future); an empty range up to today stays, at 0.
/// Days outside every range count nowhere. Computed every time, never
/// stored (AD-11).
List<RangeTotals> rangeTotals(
  List<DayRange> ranges,
  List<BookDay> days, {
  required CalendarDay today,
}) {
  final sorted = [...ranges]..sort((a, b) => b.first.compareTo(a.first));
  final rows = <RangeTotals>[];
  for (final range in sorted) {
    var income = 0;
    var expense = 0;
    var hasTransactions = false;
    for (final day in days) {
      if (!range.contains(day.day)) continue;
      income += day.income;
      expense += day.expense;
      hasTransactions = hasTransactions || day.entries.isNotEmpty;
    }
    if (range.first.isAfter(today) && !hasTransactions) continue;
    rows.add(
      RangeTotals(
        range: range,
        income: income,
        expense: expense,
        hasTransactions: hasTransactions,
      ),
    );
  }
  return List.unmodifiable(rows);
}
