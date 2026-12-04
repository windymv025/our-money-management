import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/reports/range_totals.dart';

import '../../support/ledger_fixtures.dart';

final CalendarDay _today = CalendarDay(2026, 11, 24);

DayRange _range(int m1, int d1, int m2, int d2) =>
    DayRange(CalendarDay(2026, m1, d1), CalendarDay(2026, m2, d2));

/// The weeks of the period 05/11 – 04/12 from Monday, oldest first.
final List<DayRange> _weeks = [
  _range(11, 5, 11, 8),
  _range(11, 9, 11, 15),
  _range(11, 16, 11, 22),
  _range(11, 23, 11, 29),
  _range(11, 30, 12, 4),
];

/// A book day on [month]/[day] with [income] and [expense] and one row.
BookDay _day(int month, int day, {int income = 0, int expense = 0}) {
  final date = CalendarDay(2026, month, day);
  return BookDay(
    day: date,
    income: income,
    expense: expense,
    entries: [
      BookEntry(
        transfer(
          'tx-${date.iso}',
          amount: vnd(1000),
          occurredOn: date,
          occurredAt: DateTime.utc(2026, month, day, 9),
        ),
      ),
    ],
  );
}

void main() {
  test('each week adds up its days; newest first; the future empty week '
      'left out, the past empty week kept at 0', () {
    final rows = rangeTotals(_weeks, [
      _day(11, 24, income: 5000000, expense: 395300),
      _day(11, 23, expense: 10000),
      _day(11, 17, income: 100, expense: 50),
      _day(11, 6, expense: 20000),
    ], today: _today);

    expect(
      [for (final row in rows) row.range],
      [
        _range(11, 23, 11, 29),
        _range(11, 16, 11, 22),
        _range(11, 9, 11, 15),
        _range(11, 5, 11, 8),
      ],
    );
    expect(rows[0].income, 5000000);
    expect(rows[0].expense, 405300);
    expect(rows[0].remaining, 5000000 - 405300);
    expect(rows[0].hasTransactions, isTrue);
    expect(rows[1].remaining, 50);
    expect(
      rows[2],
      RangeTotals(
        range: _range(11, 9, 11, 15),
        income: 0,
        expense: 0,
        hasTransactions: false,
      ),
    );
    expect(rows[3].expense, 20000);
    expect(rows[3].remaining, -20000);
  });

  test('a future week with a transaction stays, even at 0 (a transfer)', () {
    final rows = rangeTotals(_weeks, [_day(12, 2)], today: _today);

    expect(rows.first.range, _range(11, 30, 12, 4));
    expect(rows.first.hasTransactions, isTrue);
    expect(rows.first.income, 0);
    expect(rows.first.expense, 0);
    expect(rows, hasLength(5));
  });

  test('a week that starts today is not in the future', () {
    final rows = rangeTotals([_range(11, 24, 11, 30)], const [], today: _today);

    expect(rows, hasLength(1));
    expect(rows.single.hasTransactions, isFalse);
  });

  test('the order does not hang on the order of the ranges given', () {
    final rows = rangeTotals(
      _weeks.reversed.toList(),
      const [],
      today: CalendarDay(2026, 12, 31),
    );

    expect(rows.first.range, _weeks.last);
    expect(rows.last.range, _weeks.first);
  });

  test('days outside every range count nowhere', () {
    final rows = rangeTotals(
      [_range(11, 9, 11, 15)],
      [_day(11, 6, expense: 20000), _day(11, 10, expense: 7)],
      today: _today,
    );

    expect(rows.single.expense, 7);
  });
}
