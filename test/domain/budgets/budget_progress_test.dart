import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/budgets/budget.dart';
import 'package:our_money/domain/budgets/budget_progress.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

const String _label = '2026-11';
final CalendarDay _from = CalendarDay(2026, 11, 1);
final CalendarDay _to = CalendarDay(2026, 11, 30);
final CalendarDay _day = CalendarDay(2026, 11, 24);

LedgerSnapshot _ledger(
  List<Transaction> transactions,
  List<Budget> budgets, {
  bool saveTakesTransfers = false,
}) => LedgerSnapshot(
  accounts: [
    account('wallet', name: 'Ví'),
    account('bank', name: 'Techcombank'),
    account('save', name: 'Tiết kiệm', transferAsExpense: saveTakesTransfers),
  ],
  categories: [
    category('food', name: 'Ăn uống'),
    category('market', name: 'Đi chợ', parentId: 'food'),
    category('travel', name: 'Đi lại', sortOrder: 1),
    category('fun', name: 'Vui chơi', sortOrder: 2),
    category('salary', name: 'Lương', kind: CategoryKind.income),
    category('gone', name: 'Cũ', sortOrder: 3, deletedAt: fixedMoment),
  ],
  transactions: transactions,
  budgets: budgets,
);

BudgetProgress _progress(
  LedgerSnapshot snapshot, {
  String label = _label,
  bool exclude = false,
}) => budgetProgress(
  snapshot,
  periodLabel: label,
  from: _from,
  to: _to,
  mainCurrency: 'VND',
  excludeAdjustments: exclude,
);

Transaction _spend(String id, int minor, {String categoryId = 'food'}) =>
    expense(
      id,
      amount: vnd(minor),
      categoryId: categoryId,
      account: owned('wallet'),
      occurredOn: _day,
    );

void main() {
  group('budgetProgress', () {
    test('a limit in another currency counts as not set', () {
      final progress = _progress(
        _ledger([], [budget('travel', _label, amount: usd(100))]),
      );
      expect(progress.lines, isEmpty);
      expect(progress.unset, contains('travel'));
    });

    test('over: the limit is 1.000.000 and 1.600.000 was spent', () {
      final progress = _progress(
        _ledger(
          [_spend('a', 1600000)],
          [budget('food', _label, amount: vnd(1000000))],
        ),
      );
      final line = progress.lines.single;
      expect(line.categoryId, 'food');
      expect(line.limit, 1000000);
      expect(line.spent, 1600000);
      expect(line.over, isTrue);
      expect(line.overBy, 600000);
      expect(line.remaining, -600000);
      expect(progress.overLines, [line]);
      expect(progress.overTotal, 600000);
    });

    test('left: 800.000 of 1.000.000 leaves 200.000', () {
      final line = _progress(
        _ledger(
          [_spend('a', 800000)],
          [budget('food', _label, amount: vnd(1000000))],
        ),
      ).lines.single;
      expect(line.over, isFalse);
      expect(line.remaining, 200000);
      expect(line.overBy, 0);
    });

    test('spend equal to the limit leaves 0 and is not over', () {
      final progress = _progress(
        _ledger(
          [_spend('a', 1000000)],
          [budget('food', _label, amount: vnd(1000000))],
        ),
      );
      expect(progress.lines.single.remaining, 0);
      expect(progress.lines.single.over, isFalse);
      expect(progress.overLines, isEmpty);
    });

    test('a category without a budget is "not set": no line, not in the '
        'totals', () {
      final progress = _progress(
        _ledger(
          [_spend('a', 300000), _spend('b', 999, categoryId: 'travel')],
          [budget('food', _label, amount: vnd(1000000))],
        ),
      );
      expect(progress.lines.map((line) => line.categoryId), ['food']);
      expect(progress.unset, ['travel', 'fun']);
      expect(progress.totalLimit, 1000000);
      expect(progress.totalSpent, 300000);
      expect(progress.totalRemaining, 700000);
      expect(progress.totalOver, isFalse);
    });

    test('subcategory spending counts for its parent', () {
      final line = _progress(
        _ledger(
          [_spend('a', 100000), _spend('b', 50000, categoryId: 'market')],
          [budget('food', _label, amount: vnd(1000000))],
        ),
      ).lines.single;
      expect(line.spent, 150000);
    });

    test('a refund subtracts: the spend is negative and the bar stays '
        'empty', () {
      final line = _progress(
        _ledger(
          [_spend('a', -200000)],
          [budget('food', _label, amount: vnd(1000000))],
        ),
      ).lines.single;
      expect(line.spent, -200000);
      expect(line.remaining, 1200000);
      expect(line.over, isFalse);
    });

    test('a transfer counted as an expense never counts toward a category', () {
      final snapshot = _ledger(
        [
          _spend('a', 100000),
          transfer(
            't',
            amount: vnd(700000),
            from: owned('bank'),
            to: owned('save'),
            occurredOn: _day,
          ),
        ],
        [budget('food', _label, amount: vnd(1000000))],
        saveTakesTransfers: true,
      );
      // It is a row of its own in the report...
      final report = categoryBreakdown(
        snapshot,
        from: _from,
        to: _to,
        mainCurrency: 'VND',
        kind: CategoryKind.expense,
        subcategories: false,
      );
      expect(report.rows.any((row) => row.isAccount), isTrue);
      // ...and nowhere in the budget.
      final progress = _progress(snapshot);
      expect(progress.totalSpent, 100000);
      expect(progress.lines.map((line) => line.categoryId), ['food']);
      expect(progress.unset, isNot(contains('save')));
    });

    test('the spend equals the report row of the same days', () {
      final snapshot = _ledger(
        [
          _spend('a', 100000),
          _spend('b', 50000, categoryId: 'market'),
          _spend('c', 25000, categoryId: 'travel'),
        ],
        [
          budget('food', _label, amount: vnd(1000000)),
          budget('travel', _label, amount: vnd(100000)),
        ],
      );
      final report = categoryBreakdown(
        snapshot,
        from: _from,
        to: _to,
        mainCurrency: 'VND',
        kind: CategoryKind.expense,
        subcategories: false,
      );
      for (final line in _progress(snapshot).lines) {
        expect(
          line.spent,
          report.rows
              .singleWhere((row) => row.categoryId == line.categoryId)
              .amount,
        );
      }
    });

    test('excludeAdjustments leaves balance adjustments out, as the '
        'report does', () {
      final snapshot = _ledger(
        [
          _spend('a', 100000),
          expense(
            'adj',
            amount: vnd(400000),
            account: owned('wallet'),
            occurredOn: _day,
            origin: TransactionOrigin.adjustment,
          ),
        ],
        [budget('food', _label, amount: vnd(1000000))],
      );
      expect(_progress(snapshot).lines.single.spent, 500000);
      expect(_progress(snapshot, exclude: true).lines.single.spent, 100000);
    });

    test('another period: its days and its limit (copied) decide', () {
      final snapshot = _ledger(
        [
          expense(
            'old',
            amount: vnd(900000),
            account: owned('wallet'),
            occurredOn: CalendarDay(2026, 10, 10),
          ),
          _spend('now', 100000),
        ],
        [budget('food', '2026-10', amount: vnd(800000))],
      );
      final october = budgetProgress(
        snapshot,
        periodLabel: '2026-10',
        from: CalendarDay(2026, 10, 1),
        to: CalendarDay(2026, 10, 31),
        mainCurrency: 'VND',
      ).lines.single;
      expect(october.spent, 900000);
      expect(october.copied, isFalse);
      expect(october.over, isTrue);
      final november = _progress(snapshot).lines.single;
      expect(november.spent, 100000);
      expect(november.limit, 800000);
      expect(november.copied, isTrue);
    });

    test('no budget at all: empty progress', () {
      final progress = _progress(_ledger([_spend('a', 5)], const []));
      expect(progress.isEmpty, isTrue);
      expect(progress.totalLimit, 0);
      expect(progress.overLines, isEmpty);
    });

    test('a deleted or income category is not listed', () {
      final progress = _progress(
        _ledger(const [], [
          budget('gone', _label),
          budget('salary', _label),
          budget('food', _label),
        ]),
      );
      expect(progress.lines.map((line) => line.categoryId), ['food']);
    });

    test('several categories over: the total overspend adds the lines', () {
      final progress = _progress(
        _ledger(
          [
            _spend('a', 1500000),
            _spend('b', 700000, categoryId: 'travel'),
            _spend('c', 10, categoryId: 'fun'),
          ],
          [
            budget('food', _label, amount: vnd(1000000)),
            budget('travel', _label, amount: vnd(500000)),
            budget('fun', _label, amount: vnd(500000)),
          ],
        ),
      );
      expect(progress.overLines.map((line) => line.categoryId), [
        'food',
        'travel',
      ]);
      expect(progress.overTotal, 700000);
      expect(progress.totalOver, isTrue); // 2.200.010 of 2.000.000
    });
  });
}
