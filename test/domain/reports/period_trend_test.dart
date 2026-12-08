import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/reports/period_trend.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

final CalendarDay _anchor = CalendarDay(2026, 12, 15);

List<TrendPoint> _trend(
  LedgerSnapshot snapshot, {
  CalendarDay? anchor,
  int startDay = 1,
  bool exclude = false,
  String? categoryId,
}) => periodTrend(
  snapshot,
  anchor: anchor ?? _anchor,
  startDay: startDay,
  mainCurrency: 'VND',
  excludeAdjustments: exclude,
  categoryId: categoryId,
);

List<String> _labels(List<TrendPoint> points) => [
  for (final point in points) point.label,
];

void main() {
  test('the window: 6 periods ending at the one that holds the anchor, '
      'oldest first; one period earlier moves it back by one', () {
    final snapshot = LedgerSnapshot(accounts: [account('A')]);
    expect(_labels(_trend(snapshot)), [
      '2026-07',
      '2026-08',
      '2026-09',
      '2026-10',
      '2026-11',
      '2026-12',
    ]);
    expect(_labels(_trend(snapshot, anchor: CalendarDay(2026, 11, 3))), [
      '2026-06',
      '2026-07',
      '2026-08',
      '2026-09',
      '2026-10',
      '2026-11',
    ]);
    // The window crosses a year.
    expect(_labels(_trend(snapshot, anchor: CalendarDay(2027, 2, 10))), [
      '2026-09',
      '2026-10',
      '2026-11',
      '2026-12',
      '2027-01',
      '2027-02',
    ]);
  });

  test('periods from day 5: each point holds 5th to 4th, by occurredOn', () {
    final snapshot = LedgerSnapshot(
      accounts: [account('A')],
      transactions: [
        expense('a', amount: vnd(1000), occurredOn: CalendarDay(2026, 12, 4)),
        expense('b', amount: vnd(2000), occurredOn: CalendarDay(2026, 12, 5)),
      ],
    );
    final points = _trend(snapshot, startDay: 5);
    // 2026-12-15 is in the period of 2026-12 (05/12 to 04/01).
    expect(points.last.label, '2026-12');
    expect(points.last.expense, 2000);
    expect(points[4].label, '2026-11');
    expect(points[4].expense, 1000);
    expect(points.last.period.start, DateTime.utc(2026, 12, 5));
    expect(points.last.period.end, DateTime.utc(2027, 1, 4));
  });

  test('an empty period is a point at 0 and every period adds up as the '
      'reports do', () {
    final snapshot = LedgerSnapshot(
      accounts: [account('A')],
      transactions: [
        income(
          'salary',
          amount: vnd(10000000),
          occurredOn: CalendarDay(2026, 12, 2),
        ),
        expense(
          'food',
          amount: vnd(3000000),
          occurredOn: CalendarDay(2026, 12, 3),
        ),
        expense(
          'old',
          amount: vnd(500000),
          occurredOn: CalendarDay(2026, 9, 30),
        ),
      ],
    );
    final points = _trend(snapshot);
    expect(points, hasLength(6));
    expect(points.first.income, 0);
    expect(points.first.expense, 0);
    expect(points.first.remaining, 0);
    expect(points[2].expense, 500000);
    expect(points[2].remaining, -500000);
    expect(points.last.income, 10000000);
    expect(points.last.expense, 3000000);
    expect(points.last.remaining, 7000000);
    for (final point in points) {
      final totals = incomeExpenseTotals(
        snapshot,
        from: CalendarDay(
          point.period.start.year,
          point.period.start.month,
          point.period.start.day,
        ),
        to: CalendarDay(
          point.period.end.year,
          point.period.end.month,
          point.period.end.day,
        ),
        mainCurrency: 'VND',
      );
      expect(point.income, totals.income);
      expect(point.expense, totals.expense);
    }
  });

  test('a refund takes off the expense and is never the highest', () {
    final snapshot = LedgerSnapshot(
      accounts: [account('A')],
      transactions: [
        expense(
          'buy',
          amount: vnd(100000),
          occurredOn: CalendarDay(2026, 11, 10),
        ),
        expense(
          'refund',
          amount: vnd(-30000),
          occurredOn: CalendarDay(2026, 12, 10),
        ),
        expense(
          'refund-more',
          amount: vnd(-5000),
          occurredOn: CalendarDay(2026, 12, 11),
        ),
      ],
    );
    final points = _trend(snapshot);
    expect(points.last.expense, -35000);
    expect(points.last.remaining, 35000);
    expect(highestTrendPoint(points)?.label, '2026-11');
  });

  test('the highest point: the first of equal ones, none when no period is '
      'above 0, income apart', () {
    final snapshot = LedgerSnapshot(
      accounts: [account('A')],
      transactions: [
        expense('a', amount: vnd(900), occurredOn: CalendarDay(2026, 9, 10)),
        expense('b', amount: vnd(900), occurredOn: CalendarDay(2026, 11, 10)),
        income('c', amount: vnd(50), occurredOn: CalendarDay(2026, 12, 10)),
      ],
    );
    final points = _trend(snapshot);
    expect(highestTrendPoint(points)?.label, '2026-09');
    expect(highestTrendPoint(points, income: true)?.label, '2026-12');
    expect(highestTrendPoint(_trend(LedgerSnapshot())), isNull);
    expect(highestTrendPoint(_trend(LedgerSnapshot()), income: true), isNull);
  });

  test('a transfer counts as an expense only into an account that says so', () {
    LedgerSnapshot ledger({required bool asExpense}) => LedgerSnapshot(
      accounts: [
        account('A'),
        account('B', transferAsExpense: asExpense),
      ],
      transactions: [
        transfer(
          't',
          amount: vnd(2000000),
          occurredOn: CalendarDay(2026, 12, 8),
        ),
      ],
    );
    expect(_trend(ledger(asExpense: false)).last.expense, 0);
    expect(_trend(ledger(asExpense: true)).last.expense, 2000000);
    // Filtered to a category, the transfer is not that category's.
    expect(_trend(ledger(asExpense: true), categoryId: 'food').last.expense, 0);
  });

  test('"Loại Giao dịch điều chỉnh": every period leaves them out', () {
    final snapshot = LedgerSnapshot(
      accounts: [account('A')],
      transactions: [
        expense(
          'adjust',
          amount: vnd(40000),
          occurredOn: CalendarDay(2026, 10, 10),
          origin: TransactionOrigin.adjustment,
        ),
        expense(
          'real',
          amount: vnd(10000),
          occurredOn: CalendarDay(2026, 10, 11),
        ),
      ],
    );
    expect(_trend(snapshot)[3].expense, 50000);
    expect(_trend(snapshot, exclude: true)[3].expense, 10000);
    expect(
      _trend(snapshot, exclude: true, categoryId: 'food')[3].expense,
      10000,
    );
  });

  test('filtered to a category: its own amount, subcategories folded into it, '
      'the other kind and other categories left out', () {
    final snapshot = LedgerSnapshot(
      accounts: [account('A')],
      categories: [
        category('food', name: 'Food'),
        category('market', name: 'Market', parentId: 'food'),
        category('fun', name: 'Fun'),
        category('salary', name: 'Salary', kind: CategoryKind.income),
      ],
      transactions: [
        expense('e1', amount: vnd(100), occurredOn: CalendarDay(2026, 12, 8)),
        expense(
          'e2',
          amount: vnd(40),
          categoryId: 'market',
          occurredOn: CalendarDay(2026, 12, 9),
        ),
        expense(
          'e3',
          amount: vnd(999),
          categoryId: 'fun',
          occurredOn: CalendarDay(2026, 12, 9),
        ),
        income('i1', amount: vnd(5000), occurredOn: CalendarDay(2026, 12, 9)),
      ],
    );
    final food = _trend(snapshot, categoryId: 'food');
    expect(food.last.expense, 140);
    expect(food.last.income, 0);
    expect(food.first.expense, 0);
    final salary = _trend(snapshot, categoryId: 'salary');
    expect(salary.last.income, 5000);
    expect(salary.last.expense, 0);
    // A category with no row at all: a point at 0 in every period.
    for (final point in _trend(snapshot, categoryId: 'missing')) {
      expect(point.income, 0);
      expect(point.expense, 0);
    }
  });
}
