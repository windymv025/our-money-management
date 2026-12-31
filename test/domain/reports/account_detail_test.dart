import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/account_detail.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

final CalendarDay _nov24 = CalendarDay(2026, 11, 24);
final CalendarDay _nov25 = CalendarDay(2026, 11, 25);

/// "Ví" with 1.000.000 ₫ at the start, "Bank" with nothing.
final Account _wallet = account(
  'wallet',
  name: 'Ví',
  type: AccountType.cash,
  initialBalance: vnd(1000000),
);
final Account _bank = account('bank', name: 'Bank');

/// The matrix: 24/11 an expense of 50.000 and an income of 200.000 in
/// "Ví"; 25/11 a transfer of 100.000 "Ví" → "Bank" with a fee of 3.300.
final List<Transaction> _matrix = [
  expense(
    'chi',
    amount: vnd(50000),
    account: owned('wallet'),
    occurredOn: _nov24,
    occurredAt: DateTime.utc(2026, 11, 24, 3),
  ),
  income(
    'thu',
    amount: vnd(200000),
    account: owned('wallet'),
    occurredOn: _nov24,
    occurredAt: DateTime.utc(2026, 11, 24, 5),
  ),
  transfer(
    'ck',
    amount: vnd(100000),
    from: owned('wallet'),
    to: owned('bank'),
    occurredOn: _nov25,
  ),
  expense(
    'ck-fee',
    amount: vnd(3300),
    account: owned('wallet'),
    categoryId: 'fee',
    origin: TransactionOrigin.fee,
    feeOf: 'ck',
    occurredOn: _nov25,
  ),
];

LedgerSnapshot _ledger(
  List<Transaction> transactions, [
  List<Account> extra = const [],
]) => LedgerSnapshot(
  accounts: [_wallet, _bank, ...extra],
  transactions: transactions,
);

final DayRange _november = DayRange(
  CalendarDay(2026, 11, 1),
  CalendarDay(2026, 11, 30),
);

AccountTotals _totals(int inflow, int outflow, int? closing) =>
    AccountTotals(inflow: inflow, outflow: outflow, closingBalance: closing);

void main() {
  group('accountDays', () {
    test('the matrix day by day, from "Ví"', () {
      final snapshot = _ledger(_matrix);
      final view = accountDays(snapshot, _wallet, range: _november);

      expect(view.days.map((day) => day.day), [_nov25, _nov24]);
      expect(view.days[0].totals, _totals(0, 103300, 1046700));
      expect(view.days[1].totals, _totals(200000, 50000, 1150000));
      expect(view.totals, _totals(200000, 153300, 1046700));
      // The fee touches "Ví": on the transfer's row, never a row of its own.
      expect(view.days[0].entries, [
        BookEntry(
          snapshot.transaction('ck')!,
          fee: snapshot.transaction('ck-fee')! as Expense,
        ),
      ]);
      // Newest first, as in the book.
      expect(view.days[1].entries.map((entry) => entry.transaction.id), [
        'thu',
        'chi',
      ]);
    });

    test('the destination side has no fee', () {
      final view = accountDays(_ledger(_matrix), _bank, range: _november);

      expect(view.days.single.day, _nov25);
      expect(view.days.single.totals, _totals(100000, 0, 100000));
      expect(view.days.single.entries.single.transaction.id, 'ck');
      expect(view.days.single.entries.single.fee, isNull);
    });

    test('a transfer touching the account only through its fee', () {
      final snapshot = _ledger(
        [
          transfer(
            'ck',
            amount: vnd(100000),
            from: owned('bank'),
            to: owned('momo'),
            occurredOn: _nov25,
          ),
          expense(
            'fee',
            amount: vnd(3300),
            account: owned('wallet'),
            origin: TransactionOrigin.fee,
            feeOf: 'ck',
            occurredOn: _nov25,
          ),
        ],
        [account('momo')],
      );

      final view = accountDays(snapshot, _wallet, range: _november);

      expect(view.days.single.entries.single.transaction.id, 'fee');
      expect(view.days.single.totals, _totals(0, 3300, 996700));
    });

    test('a refund takes off the outflow and adds to the balance', () {
      final snapshot = _ledger([
        expense(
          'refund',
          amount: vnd(-30000),
          account: owned('wallet'),
          occurredOn: _nov24,
        ),
        expense('chi', amount: vnd(50000), account: owned('wallet')),
      ]);

      final day = accountDays(
        snapshot,
        _wallet,
        range: _november,
      ).days.singleWhere((day) => day.day == _nov24);

      expect(day.totals, _totals(0, -30000, 1030000));
    });

    test('a reversal takes off the inflow', () {
      final view = accountDays(
        _ledger([income('rev', amount: vnd(-10000), account: owned('wallet'))]),
        _wallet,
        range: _november,
      );

      expect(view.totals, _totals(-10000, 0, 990000));
    });

    test('a debit card: income, a transfer from it and a transfer to it '
        'count on its own side, without a balance', () {
      final card = account(
        'card',
        type: AccountType.debitCard,
        linkedAccountId: 'bank',
      );
      final snapshot = _ledger(
        [
          income(
            'card-thu',
            amount: vnd(30000),
            account: owned('card'),
            occurredOn: _nov24,
          ),
          transfer(
            'card-out',
            amount: vnd(10000),
            from: owned('card'),
            to: owned('wallet'),
            occurredOn: _nov24,
          ),
          transfer(
            'card-in',
            amount: vnd(4000),
            from: owned('wallet'),
            to: owned('card'),
            occurredOn: _nov25,
          ),
        ],
        [card],
      );

      final view = accountDays(snapshot, card, range: _november);

      expect(view.totals, _totals(34000, 10000, null));
      expect(view.days.map((day) => day.day), [_nov25, _nov24]);
      expect(view.days[0].totals, _totals(4000, 0, null));
      expect(view.days[1].totals, _totals(30000, 10000, null));
      expect(
        view.days.expand((day) => day.entries).map((e) => e.transaction.id),
        unorderedEquals(['card-in', 'card-thu', 'card-out']),
      );
    });

    test('a debit card counts its own side, without a balance', () {
      final card = account(
        'card',
        type: AccountType.debitCard,
        linkedAccountId: 'bank',
      );
      final snapshot = _ledger(
        [
          expense(
            'card-chi',
            amount: vnd(200000),
            account: owned('card'),
            occurredOn: _nov24,
          ),
        ],
        [card],
      );

      final ofCard = accountDays(snapshot, card, range: _november);
      final ofBank = accountDays(snapshot, _bank, range: _november);

      expect(ofCard.totals, _totals(0, 200000, null));
      expect(ofCard.days.single.totals.closingBalance, isNull);
      expect(ofCard.days.single.entries.single.transaction.id, 'card-chi');
      expect(ofBank.totals, _totals(0, 200000, -200000));
      expect(ofBank.days.single.entries.single.transaction.id, 'card-chi');
    });

    test("a transfer with another member's private fund counts", () {
      final snapshot = _ledger([
        transfer(
          'to-fund',
          amount: vnd(50000),
          from: owned('wallet'),
          to: const AccountRef.privateFundOf('m2'),
          occurredOn: _nov24,
        ),
      ]);

      final view = accountDays(snapshot, _wallet, range: _november);

      expect(view.totals, _totals(0, 50000, 950000));
    });

    test('deleted transactions and those of deleted accounts are left out; '
        'a transfer to a deleted account still counts', () {
      final gone = account('gone', deletedAt: DateTime.utc(2026, 11, 2));
      final snapshot = _ledger(
        [
          expense(
            'deleted',
            amount: vnd(1000),
            account: owned('wallet'),
            deletedAt: DateTime.utc(2026, 11, 20),
          ),
          income('on-gone', amount: vnd(5000), account: owned('gone')),
          transfer(
            'to-gone',
            amount: vnd(7000),
            from: owned('wallet'),
            to: owned('gone'),
            occurredOn: _nov24,
          ),
        ],
        [gone],
      );

      final view = accountDays(snapshot, _wallet, range: _november);

      expect(
        view.days.expand((day) => day.entries).map((e) => e.transaction.id),
        ['to-gone'],
      );
      expect(view.totals, _totals(0, 7000, 993000));
    });

    test('a day outside the range is left out, its balance still counts', () {
      final snapshot = _ledger([
        income(
          'october',
          amount: vnd(10000),
          account: owned('wallet'),
          occurredOn: CalendarDay(2026, 10, 31),
        ),
      ]);

      final view = accountDays(snapshot, _wallet, range: _november);

      expect(view.days, isEmpty);
      expect(view.totals, _totals(0, 0, 1010000));
    });

    test('the balance at the end of the current period matches '
        'accountBalance without future transactions', () {
      final snapshot = _ledger(_matrix);

      final view = accountDays(snapshot, _wallet, range: _november);

      expect(
        view.totals.closingBalance,
        accountBalance(_wallet, snapshot).minor,
      );
      expect(accountBalanceAt(snapshot, _wallet, day: _nov24), 1150000);
    });
  });

  group('matchingAccountDays (Story 24.14)', () {
    final snapshot = _ledger(_matrix);
    final view = accountDays(snapshot, _wallet, range: _november);

    test('keeps the rows that match and their sums, the balance of the day '
        'and no day without a row', () {
      final days = matchingAccountDays(
        view,
        _wallet,
        snapshot,
        where: (transaction) => transaction.id == 'chi',
      );
      expect(days.single.day, _nov24);
      expect(days.single.totals, _totals(0, 50000, 1150000));
      expect(days.single.entries.single.transaction.id, 'chi');
    });

    test('a transfer comes with its fee; only the days of the range', () {
      final days = matchingAccountDays(
        view,
        _wallet,
        snapshot,
        where: (_) => true,
        range: DayRange(_nov25, _nov25),
      );
      expect(days, [view.days.first]);
      expect(days.single.totals.outflow, 103300);
    });

    test('nothing matches: no day', () {
      expect(
        matchingAccountDays(view, _wallet, snapshot, where: (_) => false),
        isEmpty,
      );
    });
  });

  group('ranges', () {
    test(
      'periods and years with start day 1 are calendar months and years',
      () {
        expect(
          periodRangeOf(_nov24, startDay: 1),
          DayRange(CalendarDay(2026, 11, 1), CalendarDay(2026, 11, 30)),
        );
        expect(
          yearRange(2026, startDay: 1),
          DayRange(CalendarDay(2026, 1, 1), CalendarDay(2026, 12, 31)),
        );
        expect(yearOf(CalendarDay(2026, 12, 31), startDay: 1), 2026);
      },
    );

    test('with start day 25, a period belongs to the year it starts in', () {
      final day = CalendarDay(2026, 1, 10);

      expect(
        periodRangeOf(day, startDay: 25),
        DayRange(CalendarDay(2025, 12, 25), CalendarDay(2026, 1, 24)),
      );
      expect(yearOf(day, startDay: 25), 2025);
      expect(yearOf(CalendarDay(2026, 1, 25), startDay: 25), 2026);
      expect(
        yearRange(2025, startDay: 25),
        DayRange(CalendarDay(2025, 1, 25), CalendarDay(2026, 1, 24)),
      );
    });

    test('shiftPeriod goes one period back and forth across years', () {
      final january = periodRangeOf(CalendarDay(2026, 1, 3), startDay: 1);

      expect(
        shiftPeriod(january, -1, startDay: 1),
        DayRange(CalendarDay(2025, 12, 1), CalendarDay(2025, 12, 31)),
      );
      expect(
        shiftPeriod(january, 1, startDay: 25),
        periodRangeOf(CalendarDay(2026, 2, 25), startDay: 25),
      );
    });
  });

  group('accountMonths', () {
    test('periods started by today or with a transaction, newest first', () {
      final snapshot = _ledger([
        ..._matrix,
        income(
          'december',
          amount: vnd(1000),
          account: owned('wallet'),
          occurredOn: CalendarDay(2026, 12, 5),
        ),
      ]);

      final view = accountMonths(
        snapshot,
        _wallet,
        year: 2026,
        startDay: 1,
        today: _nov24,
      );

      expect(view.rows.map((row) => row.range.first.month), [
        12,
        11,
        10,
        9,
        8,
        7,
        6,
        5,
        4,
        3,
        2,
        1,
      ]);
      expect(view.rows[1].totals, _totals(200000, 153300, 1046700));
      expect(view.rows[2].totals, _totals(0, 0, 1000000));
      expect(view.totals, _totals(201000, 153300, 1047700));
    });

    test('a future period without a transaction is left out', () {
      final view = accountMonths(
        _ledger(_matrix),
        _wallet,
        year: 2026,
        startDay: 1,
        today: _nov24,
      );

      expect(view.rows.first.range.first, CalendarDay(2026, 11, 1));
      expect(view.rows, hasLength(11));
    });

    test('with start day 25, 26/12/2025 is in the last period of 2025', () {
      final snapshot = _ledger([
        income(
          'late',
          amount: vnd(5000),
          account: owned('wallet'),
          occurredOn: CalendarDay(2025, 12, 26),
        ),
      ]);

      final view = accountMonths(
        snapshot,
        _wallet,
        year: 2025,
        startDay: 25,
        today: _nov24,
      );

      expect(
        view.rows.first.range,
        DayRange(CalendarDay(2025, 12, 25), CalendarDay(2026, 1, 24)),
      );
      expect(view.rows.first.totals, _totals(5000, 0, 1005000));
      expect(view.rows, hasLength(12));
    });
  });

  group('accountYears', () {
    test('from the earliest year with a transaction to this year', () {
      final snapshot = _ledger([
        income(
          'old',
          amount: vnd(5000),
          account: owned('wallet'),
          occurredOn: CalendarDay(2024, 6, 1),
        ),
        ..._matrix,
      ]);

      final view = accountYears(snapshot, _wallet, startDay: 1, today: _nov24);

      expect(view.rows.map((row) => row.range.first.year), [2026, 2025, 2024]);
      expect(view.rows[0].totals, _totals(200000, 153300, 1051700));
      expect(view.rows[1].totals, _totals(0, 0, 1005000));
      expect(view.rows[2].totals, _totals(5000, 0, 1005000));
      expect(view.totals, _totals(205000, 153300, 1051700));
    });

    test('without transactions, only this year', () {
      final view = accountYears(
        _ledger(const []),
        _wallet,
        startDay: 1,
        today: _nov24,
      );

      expect(view.rows.single.range, yearRange(2026, startDay: 1));
      expect(view.rows.single.totals, _totals(0, 0, 1000000));
    });

    test('only later transactions: this year too, up to the latest', () {
      final view = accountYears(
        _ledger([
          income(
            'next',
            amount: vnd(5000),
            account: owned('wallet'),
            occurredOn: CalendarDay(2027, 2, 1),
          ),
        ]),
        _wallet,
        startDay: 1,
        today: _nov24,
      );

      expect(view.rows.map((row) => row.range.first.year), [2027, 2026]);
      expect(view.rows[1].totals, _totals(0, 0, 1000000));
    });
  });

  group('accountStatement (Story 4.5)', () {
    /// Whether [statement] keeps the identity of FR-7.
    void expectBalanced(AccountStatement statement) {
      expect(
        statement.closing,
        statement.opening! +
            statement.income -
            statement.expense +
            statement.transferIn -
            statement.transferOut,
      );
    }

    test('the matrix from "Ví": opening, the four flows with their counts '
        'and the fee in "Chi", closing as at the end of the range', () {
      final snapshot = _ledger([
        ..._matrix,
        expense(
          'before',
          amount: vnd(10000),
          account: owned('wallet'),
          occurredOn: CalendarDay(2026, 11, 20),
        ),
        transfer(
          'in',
          amount: vnd(7000),
          from: owned('bank'),
          to: owned('wallet'),
          occurredOn: _nov25,
        ),
      ]);
      final range = DayRange(_nov24, _nov25);

      final statement = accountStatement(snapshot, _wallet, range: range);

      expect(statement.opening, 990000);
      expect(statement.income, 200000);
      expect(statement.incomeCount, 1);
      expect(statement.expense, 53300);
      expect(statement.expenseCount, 1);
      expect(statement.feeCount, 1);
      expect(statement.transferIn, 7000);
      expect(statement.transferInCount, 1);
      expect(statement.transferOut, 100000);
      expect(statement.transferOutCount, 1);
      expect(statement.closing, 1043700);
      expect(
        statement.closing,
        accountBalanceAt(snapshot, _wallet, day: range.last),
      );
      expect(
        statement.opening,
        accountBalanceAt(snapshot, _wallet, day: CalendarDay(2026, 11, 23)),
      );
      expectBalanced(statement);
    });

    test('a refund takes off "Chi" and the identity holds', () {
      final snapshot = _ledger([
        ..._matrix,
        expense(
          'refund',
          amount: vnd(-25000),
          account: owned('wallet'),
          occurredOn: _nov25,
        ),
      ]);

      final statement = accountStatement(snapshot, _wallet, range: _november);

      expect(statement.expense, 50000 + 3300 - 25000);
      expect(statement.expenseCount, 2);
      expectBalanced(statement);
    });

    test('a reversal (a negative income) takes off "Thu" and the identity '
        'holds', () {
      final snapshot = _ledger([
        ..._matrix,
        income(
          'reversal',
          amount: vnd(-30000),
          account: owned('wallet'),
          occurredOn: _nov25,
        ),
      ]);

      final statement = accountStatement(snapshot, _wallet, range: _november);

      expect(statement.income, 200000 - 30000);
      expect(statement.incomeCount, 2);
      expect(
        statement.closing,
        accountBalanceAt(snapshot, _wallet, day: _november.last),
      );
      expectBalanced(statement);
    });

    test('an account in another currency counts in its own currency', () {
      final dollars = account(
        'usd',
        name: 'USD',
        initialBalance: usd(10000),
      ).copyWith();
      final snapshot = _ledger(
        [
          expense(
            'usd-chi',
            amount: usd(2500),
            account: owned('usd'),
            fxToMain: '25000',
            occurredOn: _nov24,
          ),
          transfer(
            'usd-in',
            amount: vnd(250000),
            from: owned('wallet'),
            to: owned('usd'),
            toAmount: usd(1000),
            toFxToMain: '25000',
            occurredOn: _nov25,
          ),
        ],
        [dollars],
      );

      final statement = accountStatement(snapshot, dollars, range: _november);

      expect(statement.opening, 10000);
      expect(statement.expense, 2500);
      expect(statement.transferIn, 1000);
      expect(statement.closing, 8500);
      expectBalanced(statement);
    });

    test('a debit card has no balances', () {
      final card = account(
        'card',
        type: AccountType.debitCard,
        linkedAccountId: 'bank',
      );
      final snapshot = _ledger(
        [
          expense(
            'card-chi',
            amount: vnd(200000),
            account: owned('card'),
            occurredOn: _nov24,
          ),
        ],
        [card],
      );

      final statement = accountStatement(snapshot, card, range: _november);

      expect(statement.opening, isNull);
      expect(statement.closing, isNull);
      expect(statement.expense, 200000);
      expect(statement.expenseCount, 1);
    });

    test('toString keeps amounts out', () {
      final statement = accountStatement(
        _ledger(_matrix),
        _wallet,
        range: _november,
      );

      expect(statement.toString(), isNot(contains('200000')));
      expect(statement.toString(), isNot(contains('1046700')));
    });
  });

  test('toString keeps amounts out', () {
    final view = accountDays(_ledger(_matrix), _wallet, range: _november);

    expect(view.totals.toString(), isNot(contains('1046700')));
    expect(view.days.first.toString(), isNot(contains('103300')));
  });
}
