import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/account_expenses.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/reports/report_breakdowns.dart';

import '../../support/ledger_fixtures.dart';

final CalendarDay _from = CalendarDay(2026, 11, 1);
final CalendarDay _to = CalendarDay(2026, 11, 30);
final CalendarDay _day = CalendarDay(2026, 11, 15);

LedgerSnapshot _snapshot({
  bool on = true,
  DateTime? insuranceDeletedAt,
  bool outOnly = false,
}) => LedgerSnapshot(
  accounts: [
    account('cash', type: AccountType.cash),
    account(
      'insurance',
      name: 'Bảo hiểm',
      type: AccountType.insurance,
      transferAsExpense: on,
      deletedAt: insuranceDeletedAt,
    ),
  ],
  categories: [category('food', name: 'Ăn uống')],
  transactions: [
    expense('lunch', amount: vnd(100000), occurredOn: _day),
    if (!outOnly)
      transfer(
        'pay',
        amount: vnd(1000000),
        from: owned('cash'),
        to: owned('insurance'),
        occurredOn: _day,
      ),
    transfer(
      'claim',
      amount: vnd(300000),
      from: owned('insurance'),
      to: owned('cash'),
      occurredOn: _day,
    ),
  ],
);

({int income, int expense}) _totals(LedgerSnapshot snapshot) =>
    incomeExpenseTotals(snapshot, from: _from, to: _to, mainCurrency: 'VND');

void main() {
  test('a transfer into an account that counts it is an expense, one out of '
      'it is nothing', () {
    expect(_totals(_snapshot()), (income: 0, expense: 1100000));
  });

  test('setting off, account deleted: the transfer counts nothing', () {
    expect(_totals(_snapshot(on: false)), (income: 0, expense: 100000));
    expect(_totals(_snapshot(insuranceDeletedAt: DateTime.utc(2026, 11, 20))), (
      income: 0,
      expense: 100000,
    ));
  });

  test('an amount in another currency converts at its rate, none is left '
      'out', () {
    final accounts = [
      account('usd', initialBalance: usd(0)),
      account('save', type: AccountType.savings, transferAsExpense: true),
    ];
    final withRate = LedgerSnapshot(
      accounts: accounts,
      transactions: [
        transfer(
          't',
          amount: usd(1000),
          from: owned('usd'),
          to: owned('save'),
          fxToMain: '25000',
          occurredOn: _day,
        ),
      ],
    );
    expect(_totals(withRate).expense, 250000);
    final without = LedgerSnapshot(
      accounts: accounts,
      transactions: [
        transfer(
          't',
          amount: usd(1000),
          from: owned('usd'),
          to: owned('save'),
          occurredOn: _day,
        ),
      ],
    );
    expect(_totals(without).expense, 0);
  });

  test('the book day totals follow the period totals, the row stays a '
      'transfer', () {
    final snapshot = _snapshot();
    final days = bookDays(snapshot, from: _from, to: _to, mainCurrency: 'VND');
    expect(days.single.expense, 1100000);
    expect(days.single.entries, hasLength(3));
  });

  test('the report by category has a row named after the account', () {
    final breakdown = categoryBreakdown(
      _snapshot(),
      from: _from,
      to: _to,
      mainCurrency: 'VND',
      kind: CategoryKind.expense,
      subcategories: true,
    );
    expect(breakdown.total, 1100000);
    final row = breakdown.rows.first;
    expect(row.categoryId, 'insurance');
    expect(row.isAccount, isTrue);
    expect(row.amount, 1000000);
    final income = categoryBreakdown(
      _snapshot(),
      from: _from,
      to: _to,
      mainCurrency: 'VND',
      kind: CategoryKind.income,
      subcategories: true,
    );
    expect(income.rows, isEmpty);
  });

  test('by account and by fund the source pays, rows add up to Chi', () {
    final snapshot = _snapshot();
    final rows = expenseByAccount(
      snapshot,
      from: _from,
      to: _to,
      mainCurrency: 'VND',
    );
    expect(rows.fold(0, (sum, row) => sum + row.expense), 1100000);
    final byAccount = accountBreakdown(
      snapshot,
      from: _from,
      to: _to,
      mainCurrency: 'VND',
      kind: CategoryKind.expense,
    );
    expect(byAccount.total, 1100000);
    expect(byAccount.rows.first.id, 'cash');

    final withFund = LedgerSnapshot(
      accounts: [
        account('house', type: AccountType.fund),
        account('save', type: AccountType.savings, transferAsExpense: true),
      ],
      transactions: [
        transfer(
          't',
          amount: vnd(500000),
          from: owned('house'),
          to: owned('save'),
          occurredOn: _day,
        ),
      ],
    );
    final flow = fundFlows(
      withFund,
      from: _from,
      to: _to,
      mainCurrency: 'VND',
    ).single;
    expect(flow.expense, 500000);
    expect(flow.withdrawal, 500000);
  });
}
