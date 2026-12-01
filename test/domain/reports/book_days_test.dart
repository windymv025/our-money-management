import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

final CalendarDay _from = CalendarDay(2026, 11, 5);
final CalendarDay _to = CalendarDay(2026, 12, 4);
final CalendarDay _today = CalendarDay(2026, 11, 25);
final CalendarDay _yesterday = CalendarDay(2026, 11, 24);

/// 2026-11-25 at [hour]:[minute] UTC.
DateTime _at(int hour, [int minute = 0]) =>
    DateTime.utc(2026, 11, 25, hour, minute);

List<BookDay> _days(LedgerSnapshot snapshot) =>
    bookDays(snapshot, from: _from, to: _to, mainCurrency: 'VND');

List<String> _ids(Iterable<BookEntry> entries) => [
  for (final entry in entries) entry.transaction.id,
];

/// The day of the matrix: an expense at 20:05, an income at 09:00 and a
/// transfer with its fee at 18:30, on [_today].
List<Transaction> _oneDay() => [
  expense(
    'chi',
    amount: vnd(392000),
    occurredOn: _today,
    occurredAt: _at(20, 5),
    note: 'Chợ',
  ),
  income('thu', amount: vnd(5000000), occurredOn: _today, occurredAt: _at(9)),
  transfer(
    'ck',
    amount: vnd(2000000),
    occurredOn: _today,
    occurredAt: _at(18, 30),
  ),
  fee(
    'ck-fee',
    transferId: 'ck',
    amount: vnd(3300),
    occurredOn: _today,
    occurredAt: _at(18, 30),
  ),
];

void main() {
  test('one day: newest first, the fee on the transfer row, totals without '
      'the transfer', () {
    final snapshot = LedgerSnapshot(
      accounts: [account('A'), account('B')],
      transactions: _oneDay(),
    );
    final days = _days(snapshot);

    expect(days, hasLength(1));
    final day = days.single;
    expect(day.day, _today);
    expect(day.income, 5000000);
    expect(day.expense, 395300);
    expect(_ids(day.entries), ['chi', 'ck', 'thu']);
    final transferRow = day.entries[1];
    expect(transferRow.fee?.id, 'ck-fee');
    expect(transferRow.fee?.amount, vnd(3300));
    expect(day.entries.where((e) => e.transaction.id == 'ck-fee'), isEmpty);
    expect(day.entries.first.fee, isNull);
  });

  test('the period: days add up to incomeExpenseTotals; out of the period, '
      'deleted and on a deleted account are out', () {
    final snapshot = LedgerSnapshot(
      accounts: [
        account('A'),
        account('B'),
        account('gone', deletedAt: DateTime.utc(2026, 11, 20)),
      ],
      transactions: [
        ..._oneDay(),
        expense(
          'last-period',
          amount: vnd(10000),
          occurredOn: CalendarDay(2026, 11, 4),
        ),
        expense(
          'deleted',
          amount: vnd(50000),
          occurredOn: _today,
          deletedAt: DateTime.utc(2026, 11, 25),
        ),
        expense(
          'on-gone',
          amount: vnd(70000),
          occurredOn: _today,
          account: owned('gone'),
        ),
      ],
    );
    final days = _days(snapshot);
    final incomeSum = days.fold(0, (sum, day) => sum + day.income);
    final expenseSum = days.fold(0, (sum, day) => sum + day.expense);

    expect(
      (income: incomeSum, expense: expenseSum),
      (income: 5000000, expense: 395300),
    );
    expect(
      (income: incomeSum, expense: expenseSum),
      incomeExpenseTotals(snapshot, from: _from, to: _to, mainCurrency: 'VND'),
    );
    expect(incomeSum - expenseSum, 4604700);
    final ids = _ids(days.expand((day) => day.entries));
    expect(ids, isNot(contains('last-period')));
    expect(ids, isNot(contains('deleted')));
    expect(ids, isNot(contains('on-gone')));
  });

  test('a day with only an expense has income 0', () {
    final days = _days(
      LedgerSnapshot(
        accounts: [account('A')],
        transactions: [
          expense('only', amount: vnd(50000), occurredOn: _yesterday),
        ],
      ),
    );
    expect(days.single.income, 0);
    expect(days.single.expense, 50000);
  });

  test('days go newest first; within a day by occurredAt, then createdAt, '
      'then id, all newest first', () {
    final early = DateTime.utc(2026, 11, 20);
    final late = DateTime.utc(2026, 11, 21);
    final snapshot = LedgerSnapshot(
      accounts: [account('A')],
      transactions: [
        expense('y', amount: vnd(1), occurredOn: _yesterday),
        expense(
          'a',
          amount: vnd(1),
          occurredOn: _today,
          occurredAt: _at(8),
        ).copyWith(createdAt: early),
        expense(
          'b',
          amount: vnd(1),
          occurredOn: _today,
          occurredAt: _at(8),
        ).copyWith(createdAt: late),
        expense(
          'c',
          amount: vnd(1),
          occurredOn: _today,
          occurredAt: _at(8),
        ).copyWith(createdAt: late),
        expense('d', amount: vnd(1), occurredOn: _today, occurredAt: _at(9)),
        // occurredAt on another UTC day never moves it to another day.
        expense(
          'e',
          amount: vnd(1),
          occurredOn: _today,
          occurredAt: DateTime.utc(2026, 11, 24, 23),
        ),
      ],
    );
    final days = _days(snapshot);

    expect([for (final day in days) day.day], [_today, _yesterday]);
    expect(_ids(days.first.entries), ['d', 'c', 'b', 'a', 'e']);
  });

  test('a refund, an income reversal and an adjustment take off or add as '
      'they are', () {
    final days = _days(
      LedgerSnapshot(
        accounts: [account('A')],
        transactions: [
          expense('refund', amount: vnd(-25000), occurredOn: _today),
          income('reversal', amount: vnd(-10000), occurredOn: _today),
          expense(
            'adjust',
            amount: vnd(7000),
            occurredOn: _today,
            origin: TransactionOrigin.adjustment,
          ),
        ],
      ),
    );
    expect(days.single.income, -10000);
    expect(days.single.expense, -18000);
    expect(days.single.entries, hasLength(3));
  });

  test('the fee of a transfer the snapshot does not have is a plain '
      'expense row', () {
    final days = _days(
      LedgerSnapshot(
        accounts: [account('A')],
        transactions: [
          fee(
            'orphan',
            transferId: 'missing',
            amount: vnd(3300),
          ).copyWith(occurredOn: _today),
        ],
      ),
    );
    expect(_ids(days.single.entries), ['orphan']);
    expect(days.single.expense, 3300);
  });

  test('the fee of a deleted transfer is neither a row nor counted', () {
    final days = _days(
      LedgerSnapshot(
        accounts: [account('A'), account('B')],
        transactions: [
          transfer(
            'ck',
            amount: vnd(2000000),
            occurredOn: _today,
            deletedAt: DateTime.utc(2026, 11, 25),
          ),
          fee(
            'ck-fee',
            transferId: 'ck',
            amount: vnd(3300),
            occurredOn: _today,
          ),
          expense('kept', amount: vnd(1), occurredOn: _today),
        ],
      ),
    );
    expect(_ids(days.single.entries), ['kept']);
    expect(days.single.expense, 1);
  });

  test('a deleted fee leaves the transfer row without a fee', () {
    final days = _days(
      LedgerSnapshot(
        accounts: [account('A'), account('B')],
        transactions: [
          transfer('ck', amount: vnd(2000000), occurredOn: _today),
          fee(
            'ck-fee',
            transferId: 'ck',
            amount: vnd(3300),
            occurredOn: _today,
            deletedAt: DateTime.utc(2026, 11, 25),
          ),
        ],
      ),
    );
    expect(_ids(days.single.entries), ['ck']);
    expect(days.single.entries.single.fee, isNull);
    expect(days.single.expense, 0);
  });

  test('a transfer with a deleted account still shows', () {
    final days = _days(
      LedgerSnapshot(
        accounts: [
          account('A'),
          account('gone', deletedAt: DateTime.utc(2026, 11, 20)),
        ],
        transactions: [
          transfer(
            'ck',
            amount: vnd(1000),
            occurredOn: _today,
            to: owned('gone'),
          ),
        ],
      ),
    );
    expect(_ids(days.single.entries), ['ck']);
  });

  test('another currency: converted at its rate, left out of the totals '
      'without one, still a row', () {
    final days = _days(
      LedgerSnapshot(
        accounts: [account('usd', initialBalance: usd(0))],
        transactions: [
          expense(
            'rated',
            amount: usd(200),
            account: owned('usd'),
            occurredOn: _today,
            fxToMain: '25000',
          ),
          expense(
            'no-rate',
            amount: usd(999),
            account: owned('usd'),
            occurredOn: _today,
          ),
        ],
      ),
    );
    expect(days.single.expense, 50000);
    expect(_ids(days.single.entries), containsAll(['rated', 'no-rate']));
  });

  test('nothing in the period: no day', () {
    expect(_days(LedgerSnapshot()), isEmpty);
  });

  group('recentEntries', () {
    test('the 5 newest rows whatever the day, the fee not a row', () {
      final snapshot = LedgerSnapshot(
        accounts: [account('A'), account('B')],
        transactions: [
          ..._oneDay(),
          expense('old-1', amount: vnd(1), occurredOn: CalendarDay(2026, 9, 1)),
          expense(
            'y-1',
            amount: vnd(1),
            occurredOn: _yesterday,
            occurredAt: DateTime.utc(2026, 11, 24, 8),
          ),
          expense(
            'y-2',
            amount: vnd(1),
            occurredOn: _yesterday,
            occurredAt: DateTime.utc(2026, 11, 24, 12),
          ),
          expense(
            'deleted',
            amount: vnd(1),
            occurredOn: _today,
            deletedAt: DateTime.utc(2026, 11, 25),
          ),
        ],
      );
      final recent = recentEntries(snapshot);

      expect(_ids(recent), ['chi', 'ck', 'thu', 'y-2', 'y-1']);
      expect(recent[1].fee?.id, 'ck-fee');
      expect(_ids(recentEntries(snapshot, count: 2)), ['chi', 'ck']);
    });

    test('fewer rows than asked: all of them; none: empty', () {
      final snapshot = LedgerSnapshot(
        accounts: [account('A')],
        transactions: [expense('one', amount: vnd(1))],
      );
      expect(_ids(recentEntries(snapshot)), ['one']);
      expect(recentEntries(LedgerSnapshot()), isEmpty);
    });
  });

  group('bookEntryOf', () {
    final snapshot = LedgerSnapshot(
      accounts: [account('A'), account('B')],
      transactions: [
        ..._oneDay(),
        expense('deleted', amount: vnd(1), deletedAt: fixedMoment),
      ],
    );

    test('a transfer with its fee; an expense alone', () {
      expect(bookEntryOf(snapshot, 'ck')?.fee?.id, 'ck-fee');
      expect(
        bookEntryOf(snapshot, 'chi'),
        BookEntry(snapshot.transaction('chi')!),
      );
    });

    test('missing or not shown: null', () {
      expect(bookEntryOf(snapshot, 'nope'), isNull);
      expect(bookEntryOf(snapshot, 'deleted'), isNull);
    });
  });
}
