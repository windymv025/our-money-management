import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

final CalendarDay _from = CalendarDay(2026, 11, 1);
final CalendarDay _to = CalendarDay(2026, 11, 30);

({int income, int expense}) _totals(LedgerSnapshot snapshot) =>
    incomeExpenseTotals(snapshot, from: _from, to: _to, mainCurrency: 'VND');

void main() {
  test('income and expense of the period: no transfer, its fee counts, a '
      'refund takes off, deleted ones and those of a deleted account are '
      'out', () {
    final day = CalendarDay(2026, 11, 15);
    final snapshot = LedgerSnapshot(
      accounts: [
        account('A'),
        account('B'),
        account('gone', deletedAt: DateTime.utc(2026, 11, 20)),
      ],
      transactions: [
        income('salary', amount: vnd(10000000), occurredOn: day),
        expense('food', amount: vnd(392000), occurredOn: day),
        expense('refund', amount: vnd(-25000), occurredOn: day),
        transfer('t', amount: vnd(2000000), occurredOn: day),
        fee('t-fee', transferId: 't', amount: vnd(3300)),
        expense(
          'deleted',
          amount: vnd(50000),
          occurredOn: day,
          deletedAt: DateTime.utc(2026, 11, 16),
        ),
        expense(
          'on-gone',
          amount: vnd(70000),
          occurredOn: day,
          account: owned('gone'),
        ),
      ],
    );
    expect(_totals(snapshot), (income: 10000000, expense: 370300));
    final totals = _totals(snapshot);
    expect(totals.income - totals.expense, 9629700);
  });

  test('the fee of a deleted transfer is out', () {
    final snapshot = LedgerSnapshot(
      accounts: [account('A'), account('B')],
      transactions: [
        transfer(
          't',
          amount: vnd(2000000),
          deletedAt: DateTime.utc(2026, 11, 30),
        ),
        fee('t-fee', transferId: 't', amount: vnd(3300)),
      ],
    );
    expect(_totals(snapshot), (income: 0, expense: 0));
  });

  test('only the days of the period count, both ends included, by '
      'occurredOn', () {
    final snapshot = LedgerSnapshot(
      accounts: [account('A')],
      transactions: [
        expense('first', amount: vnd(1000), occurredOn: _from),
        expense('last', amount: vnd(2000), occurredOn: _to),
        expense(
          'before',
          amount: vnd(4000),
          occurredOn: CalendarDay(2026, 10, 31),
        ),
        expense(
          'after',
          amount: vnd(8000),
          occurredOn: CalendarDay(2026, 12, 1),
          // A moment inside the period does not move it in.
          occurredAt: DateTime.utc(2026, 11, 30, 18),
        ),
        income(
          'late',
          amount: vnd(16000),
          occurredOn: CalendarDay(2026, 12, 1),
        ),
      ],
    );
    expect(_totals(snapshot), (income: 0, expense: 3000));
  });

  test('another currency: converted at its rate, left out without a valid '
      'one', () {
    final snapshot = LedgerSnapshot(
      accounts: [
        account('A'),
        account('usd', initialBalance: usd(0)),
      ],
      transactions: [
        income(
          'usd-in',
          amount: usd(1050),
          account: owned('usd'),
          fxToMain: '25000',
        ),
        expense(
          'usd-out',
          amount: usd(200),
          account: owned('usd'),
          fxToMain: '25000.5',
        ),
        expense('no-rate', amount: usd(999), account: owned('usd')),
      ],
    );
    // 10.50 × 25000 = 262500; 2.00 × 25000.5 = 50001.
    expect(_totals(snapshot), (income: 262500, expense: 50001));
  });

  test('nothing recorded: zero', () {
    expect(_totals(LedgerSnapshot()), (income: 0, expense: 0));
  });

  test('excludeAdjustments: a balance adjustment adds nothing, only when '
      'asked; by default it counts', () {
    final day = CalendarDay(2026, 11, 15);
    final snapshot = LedgerSnapshot(
      accounts: [account('A')],
      transactions: [
        income('salary', amount: vnd(5000000), occurredOn: day),
        income(
          'up',
          amount: vnd(50000),
          occurredOn: day,
          origin: TransactionOrigin.adjustment,
        ),
        expense(
          'down',
          amount: vnd(20000),
          occurredOn: day,
          origin: TransactionOrigin.adjustment,
        ),
        expense('food', amount: vnd(392000), occurredOn: day),
      ],
    );

    expect(_totals(snapshot), (income: 5050000, expense: 412000));
    expect(
      incomeExpenseTotals(
        snapshot,
        from: _from,
        to: _to,
        mainCurrency: 'VND',
        excludeAdjustments: true,
      ),
      (income: 5000000, expense: 392000),
    );
    final adjustment = snapshot.transaction('up')!;
    expect(incomeExpenseShare(adjustment, snapshot, 'VND'), (
      income: 50000,
      expense: 0,
    ));
    expect(
      incomeExpenseShare(adjustment, snapshot, 'VND', excludeAdjustments: true),
      isNull,
    );
  });

  group('incomeExpenseShare: the one rule of the totals', () {
    final snapshot = LedgerSnapshot(
      accounts: [
        account('A'),
        account('B'),
        account('gone', deletedAt: DateTime.utc(2026, 11, 20)),
        account('usd', initialBalance: usd(0)),
      ],
      transactions: [
        transfer('t', amount: vnd(2000000)),
        transfer('t-deleted', amount: vnd(1000), deletedAt: fixedMoment),
      ],
    );

    test('an income adds to income, an expense (a refund too) to expense', () {
      expect(
        incomeExpenseShare(income('i', amount: vnd(500)), snapshot, 'VND'),
        (income: 500, expense: 0),
      );
      expect(
        incomeExpenseShare(expense('e', amount: vnd(-25)), snapshot, 'VND'),
        (income: 0, expense: -25),
      );
      expect(
        incomeExpenseShare(
          fee('f', transferId: 't', amount: vnd(3300)),
          snapshot,
          'VND',
        ),
        (income: 0, expense: 3300),
      );
    });

    test('nothing for a transfer, a hidden one or one without a rate', () {
      expect(
        incomeExpenseShare(snapshot.transaction('t')!, snapshot, 'VND'),
        isNull,
      );
      expect(
        incomeExpenseShare(
          expense('d', amount: vnd(1), deletedAt: fixedMoment),
          snapshot,
          'VND',
        ),
        isNull,
      );
      expect(
        incomeExpenseShare(
          expense('g', amount: vnd(1), account: owned('gone')),
          snapshot,
          'VND',
        ),
        isNull,
      );
      expect(
        incomeExpenseShare(
          fee('f', transferId: 't-deleted', amount: vnd(10)),
          snapshot,
          'VND',
        ),
        isNull,
      );
      expect(
        incomeExpenseShare(
          expense('u', amount: usd(100), account: owned('usd')),
          snapshot,
          'VND',
        ),
        isNull,
      );
      expect(
        incomeExpenseShare(
          expense('u', amount: usd(100), account: owned('usd'), fxToMain: '2'),
          snapshot,
          'VND',
        ),
        (income: 0, expense: 2),
      );
    });
  });
}
