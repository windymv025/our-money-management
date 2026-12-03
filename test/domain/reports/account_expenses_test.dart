import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/account_expenses.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/transactions/account_ref.dart';

import '../../support/ledger_fixtures.dart';

final CalendarDay _from = CalendarDay(2026, 11, 1);
final CalendarDay _to = CalendarDay(2026, 11, 30);
final CalendarDay _day = CalendarDay(2026, 11, 15);

List<AccountExpense> _rows(LedgerSnapshot snapshot) =>
    expenseByAccount(snapshot, from: _from, to: _to, mainCurrency: 'VND');

/// Checks that the rows of [snapshot] add up to the expense total.
void _expectAddsUp(LedgerSnapshot snapshot) {
  expect(
    _rows(snapshot).fold(0, (sum, row) => sum + row.expense),
    incomeExpenseTotals(
      snapshot,
      from: _from,
      to: _to,
      mainCurrency: 'VND',
    ).expense,
  );
}

AccountExpense _row(String accountId, int expense) =>
    AccountExpense(AccountRef.owned(accountId), expense);

void main() {
  test('expenses on several accounts: a fee on the source of its transfer, '
      'no row for the transfer, the order of the accounts', () {
    final snapshot = LedgerSnapshot(
      accounts: [
        account('cash', name: 'Tiền mặt', type: AccountType.cash),
        account('bank', name: 'Techcombank', sortOrder: 1),
        account('momo', name: 'MoMo', sortOrder: 2),
      ],
      transactions: [
        expense('food', amount: vnd(300000), account: owned('cash')),
        expense('shop', amount: vnd(92000), account: owned('bank')),
        transfer(
          't',
          amount: vnd(1000000),
          from: owned('bank'),
          to: owned('cash'),
        ),
        fee(
          't-fee',
          transferId: 't',
          amount: vnd(10000),
          account: owned('bank'),
        ),
        // A transfer to MoMo: no row for MoMo.
        transfer(
          't2',
          amount: vnd(500000),
          from: owned('cash'),
          to: owned('momo'),
        ),
        income('salary', amount: vnd(5000000), account: owned('bank')),
      ],
    );
    expect(_rows(snapshot), [_row('cash', 300000), _row('bank', 102000)]);
    _expectAddsUp(snapshot);
  });

  test('a refund larger than the expenses: the row is negative, and an '
      'account whose expenses add up to 0 keeps its row', () {
    final snapshot = LedgerSnapshot(
      accounts: [account('A'), account('B', sortOrder: 1)],
      transactions: [
        expense('e', amount: vnd(100000), account: owned('A')),
        expense('refund', amount: vnd(-150000), account: owned('A')),
        expense('b', amount: vnd(20000), account: owned('B')),
        expense('b-refund', amount: vnd(-20000), account: owned('B')),
      ],
    );
    expect(_rows(snapshot), [_row('A', -50000), _row('B', 0)]);
    _expectAddsUp(snapshot);
  });

  test('another currency: converted at its rate, left out without a valid '
      'one', () {
    final snapshot = LedgerSnapshot(
      accounts: [
        account('A'),
        account('usd', initialBalance: usd(0), sortOrder: 1),
        account('usd-2', initialBalance: usd(0), sortOrder: 2),
      ],
      transactions: [
        expense(
          'usd-out',
          amount: usd(1000),
          account: owned('usd'),
          fxToMain: '25000',
        ),
        expense('no-rate', amount: usd(999), account: owned('usd-2')),
        expense(
          'bad-rate',
          amount: usd(5),
          account: owned('usd-2'),
          fxToMain: 'x',
        ),
      ],
    );
    expect(_rows(snapshot), [_row('usd', 250000)]);
    _expectAddsUp(snapshot);
  });

  test('a hidden account has its row; a deleted account, a deleted expense '
      'and the fee of a deleted transfer have none', () {
    final snapshot = LedgerSnapshot(
      accounts: [
        account('A'),
        account('hidden', hidden: true, sortOrder: 1),
        account('gone', deletedAt: fixedMoment, sortOrder: 2),
      ],
      transactions: [
        expense('a', amount: vnd(1000), account: owned('A')),
        expense('h', amount: vnd(2000), account: owned('hidden')),
        expense('g', amount: vnd(4000), account: owned('gone')),
        expense(
          'deleted',
          amount: vnd(8000),
          account: owned('A'),
          deletedAt: fixedMoment,
        ),
        transfer('t', amount: vnd(100), deletedAt: fixedMoment),
        fee('t-fee', transferId: 't', amount: vnd(16000)),
      ],
    );
    expect(_rows(snapshot), [_row('A', 1000), _row('hidden', 2000)]);
    _expectAddsUp(snapshot);
  });

  test('a debit card with a linked account is a row of its own', () {
    final snapshot = LedgerSnapshot(
      accounts: [
        account('bank'),
        account(
          'card',
          type: AccountType.debitCard,
          linkedAccountId: 'bank',
          sortOrder: 1,
        ),
      ],
      transactions: [
        expense('on-card', amount: vnd(5000), account: owned('card')),
        expense('on-bank', amount: vnd(7000), account: owned('bank')),
      ],
    );
    expect(_rows(snapshot), [_row('bank', 7000), _row('card', 5000)]);
    _expectAddsUp(snapshot);
  });

  test('order: by group (groups in order, then no group), then by '
      'sortOrder in the group; then missing accounts, then private funds of '
      'other members, each by ID', () {
    final snapshot = LedgerSnapshot(
      accountGroups: [
        accountGroup('g-second', sortOrder: 1),
        accountGroup('g-first'),
      ],
      accounts: [
        account('loose'),
        account('second-b', groupId: 'g-second', sortOrder: 1),
        account('second-a', groupId: 'g-second'),
        account('first', groupId: 'g-first', hidden: true),
      ],
      transactions: [
        for (final (i, side) in [
          owned('loose'),
          owned('second-b'),
          owned('second-a'),
          owned('first'),
          owned('missing-z'),
          owned('missing-a'),
          const AccountRef.privateFundOf('m-2'),
          const AccountRef.privateFundOf('m-1'),
        ].indexed)
          expense('e$i', amount: vnd(100 + i), account: side),
      ],
    );
    expect(_rows(snapshot), [
      _row('first', 103),
      _row('second-a', 102),
      _row('second-b', 101),
      _row('loose', 100),
      _row('missing-a', 105),
      _row('missing-z', 104),
      const AccountExpense(AccountRef.privateFundOf('m-1'), 107),
      const AccountExpense(AccountRef.privateFundOf('m-2'), 106),
    ]);
    _expectAddsUp(snapshot);
  });

  test('only the days of the range count, both ends included, by '
      'occurredOn', () {
    final snapshot = LedgerSnapshot(
      accounts: [account('A'), account('B', sortOrder: 1)],
      transactions: [
        expense('first', amount: vnd(1000), occurredOn: _from),
        expense('last', amount: vnd(2000), occurredOn: _to),
        expense(
          'before',
          amount: vnd(4000),
          occurredOn: CalendarDay(2026, 10, 31),
          account: owned('B'),
        ),
        expense(
          'after',
          amount: vnd(8000),
          occurredOn: CalendarDay(2026, 12, 1),
          // A moment inside the range does not move it in.
          occurredAt: DateTime.utc(2026, 11, 30, 18),
          account: owned('B'),
        ),
        expense('mid', amount: vnd(16), occurredOn: _day),
      ],
    );
    expect(_rows(snapshot), [_row('A', 3016)]);
    _expectAddsUp(snapshot);
  });

  test('only income and transfers, or nothing: no rows', () {
    expect(_rows(LedgerSnapshot()), isEmpty);
    final snapshot = LedgerSnapshot(
      accounts: [account('A'), account('B')],
      transactions: [
        income('i', amount: vnd(5000)),
        transfer('t', amount: vnd(1000)),
      ],
    );
    expect(_rows(snapshot), isEmpty);
  });

  test('toString carries no amount', () {
    expect(_row('A', 392000).toString(), isNot(contains('392000')));
  });
}
