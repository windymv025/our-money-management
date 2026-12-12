import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

const Result<Transaction, Failure> _invalid = Err(InvalidDataFailure());

void main() {
  group('Transaction', () {
    test('has exactly three kinds, matched exhaustively', () {
      // No default branch: the switch compiles only when these three cover
      // every transaction.
      String describe(Transaction transaction) => switch (transaction) {
        Income() => 'income',
        Expense() => 'expense',
        Transfer() => 'transfer',
      };

      expect(describe(income('1', amount: vnd(1))), 'income');
      expect(describe(expense('2', amount: vnd(1))), 'expense');
      expect(describe(transfer('3', amount: vnd(1))), 'transfer');
      expect(income('1', amount: vnd(1)).kind, TransactionKind.income);
      expect(expense('2', amount: vnd(1)).kind, TransactionKind.expense);
      expect(transfer('3', amount: vnd(1)).kind, TransactionKind.transfer);
    });

    test(
      'an account side is owned or a private fund, matched exhaustively',
      () {
        String describe(AccountRef side) => switch (side) {
          Owned(:final accountId) => 'owned $accountId',
          PrivateFundOf(:final membershipId) => 'fund of $membershipId',
        };

        expect(describe(const AccountRef.owned('A')), 'owned A');
        expect(describe(const AccountRef.privateFundOf('m2')), 'fund of m2');
        expect(const AccountRef.owned('A'), const AccountRef.owned('A'));
        expect(
          const AccountRef.owned('m2'),
          isNot(const AccountRef.privateFundOf('m2')),
        );
      },
    );

    test('has defaults for note, tags and origin', () {
      final transaction = Transaction.income(
        id: '1',
        amount: vnd(1000),
        occurredOn: fixedDay,
        occurredAt: fixedMoment,
        account: const AccountRef.owned('A'),
        categoryId: 'salary',
        createdBy: 'u1',
        createdAt: fixedMoment,
        updatedBy: 'u1',
        editedAt: fixedMoment,
      );
      expect(transaction.note, '');
      expect(transaction.tags, isEmpty);
      expect(transaction.origin, TransactionOrigin.normal);
      expect(transaction.fxToMain, isNull);
      expect(transaction.deletedAt, isNull);
    });

    test('is immutable and compared by value', () {
      final a = income('1', amount: vnd(1000), tags: ['trip']);
      final b = income('1', amount: vnd(1000), tags: ['trip']);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(() => a.tags.add('x'), throwsUnsupportedError);
      expect(a.copyWith(note: 'lunch'), isNot(a));
    });
  });

  group('wire names', () {
    test('kinds', () {
      expect(TransactionKind.values.map((kind) => kind.wireName), [
        'income',
        'expense',
        'transfer',
      ]);
      for (final kind in TransactionKind.values) {
        expect(TransactionKind.fromWire(kind.wireName), kind);
      }
      expect(TransactionKind.fromWire('fee'), isNull);
    });

    test('origins', () {
      expect(TransactionOrigin.values.map((origin) => origin.wireName), [
        'normal',
        'adjustment',
        'fee',
        'recurring',
        'copy',
        'import',
        'ai',
      ]);
      for (final origin in TransactionOrigin.values) {
        expect(TransactionOrigin.fromWire(origin.wireName), origin);
      }
      expect(TransactionOrigin.fromWire(null), isNull);
    });
  });

  group('compareByOccurrence', () {
    test('sorts by day, then moment, then ID', () {
      final day = CalendarDay(2026, 11, 30);
      final early = DateTime.utc(2026, 11, 30, 1);
      final late = DateTime.utc(2026, 11, 30, 9);
      final list = [
        expense('c', amount: vnd(1), occurredOn: day, occurredAt: late),
        expense('b', amount: vnd(1), occurredOn: day, occurredAt: early),
        expense('a', amount: vnd(1), occurredOn: day, occurredAt: late),
        expense(
          'z',
          amount: vnd(1),
          occurredOn: day.addDays(-1),
          occurredAt: late,
        ),
      ]..sort(compareByOccurrence);
      expect(list.map((transaction) => transaction.id), ['z', 'b', 'a', 'c']);
    });

    test('a moment on another UTC day never moves the day', () {
      // Recorded on 2026-11-30 at 06:30 in Viet Nam: 23:30 UTC the day
      // before. It stays on 2026-11-30, after a transaction of 2026-11-29.
      final morning = expense(
        'morning',
        amount: vnd(1),
        occurredOn: CalendarDay(2026, 11, 30),
        occurredAt: DateTime.utc(2026, 11, 29, 23, 30),
      );
      final dayBefore = expense(
        'before',
        amount: vnd(1),
        occurredOn: CalendarDay(2026, 11, 29),
        occurredAt: DateTime.utc(2026, 11, 29, 23, 45),
      );
      final list = [morning, dayBefore]..sort(compareByOccurrence);
      expect(list.map((transaction) => transaction.id), ['before', 'morning']);
      expect(morning.occurredOn.iso, '2026-11-30');
    });
  });

  group('validateTransaction', () {
    test('returns a valid transaction itself', () {
      final valid = [
        income('1', amount: vnd(5000000), tags: ['salary']),
        expense('2', amount: vnd(-25000)),
        expense('3', amount: usd(1000), fxToMain: '25000.5'),
        fee('4', transferId: '5', amount: vnd(3300)),
        transfer('5', amount: vnd(2000000)),
        transfer(
          '6',
          amount: usd(10000),
          to: owned('V'),
          toAmount: vnd(2500000),
          toFxToMain: '1',
        ),
        transfer('7', amount: vnd(1), to: const AccountRef.privateFundOf('m2')),
        expense('8', amount: vnd(maxMinorAmount)),
      ];
      for (final transaction in valid) {
        expect(
          validateTransaction(transaction),
          Ok<Transaction, Failure>(transaction),
          reason: transaction.id,
        );
      }
    });

    test('a transfer between the same side is invalid', () {
      expect(
        validateTransaction(
          transfer('1', amount: vnd(1), from: owned('A'), to: owned('A')),
        ),
        _invalid,
      );
      expect(
        validateTransaction(
          transfer(
            '2',
            amount: vnd(1),
            from: const AccountRef.privateFundOf('m2'),
            to: const AccountRef.privateFundOf('m2'),
          ),
        ),
        _invalid,
      );
    });

    test('a transfer of zero or less is invalid', () {
      expect(validateTransaction(transfer('1', amount: vnd(0))), _invalid);
      expect(validateTransaction(transfer('2', amount: vnd(-5))), _invalid);
    });

    test('a destination amount needs its rate and another currency', () {
      expect(
        validateTransaction(
          transfer(
            '1',
            amount: vnd(1000),
            toAmount: vnd(1000),
            toFxToMain: '1',
          ),
        ),
        _invalid,
      );
      expect(
        validateTransaction(
          transfer('2', amount: usd(100), toAmount: vnd(2500000)),
        ),
        _invalid,
      );
      expect(
        validateTransaction(transfer('3', amount: usd(100), toFxToMain: '1')),
        _invalid,
      );
      expect(
        validateTransaction(
          transfer('4', amount: usd(100), toAmount: vnd(0), toFxToMain: '1'),
        ),
        _invalid,
      );
      expect(
        validateTransaction(
          transfer(
            '5',
            amount: usd(100),
            toAmount: vnd(2500000),
            toFxToMain: '1,0',
          ),
        ),
        _invalid,
      );
      expect(
        validateTransaction(
          transfer(
            '6',
            amount: usd(100),
            toAmount: vnd(maxMinorAmount + 1),
            toFxToMain: '1',
          ),
        ),
        _invalid,
      );
      final largest = transfer(
        '7',
        amount: usd(100),
        toAmount: vnd(maxMinorAmount),
        toFxToMain: '1',
      );
      expect(validateTransaction(largest), Ok<Transaction, Failure>(largest));
    });

    test('the fee origin goes with an expense that has feeOf', () {
      expect(
        validateTransaction(
          expense('1', amount: vnd(3300), origin: TransactionOrigin.fee),
        ),
        _invalid,
      );
      expect(
        validateTransaction(expense('2', amount: vnd(3300), feeOf: 'T')),
        _invalid,
      );
      expect(
        validateTransaction(
          income('3', amount: vnd(3300), origin: TransactionOrigin.fee),
        ),
        _invalid,
      );
      expect(
        validateTransaction(
          transfer('4', amount: vnd(3300), origin: TransactionOrigin.fee),
        ),
        _invalid,
      );
      expect(
        validateTransaction(
          expense(
            '5',
            amount: vnd(3300),
            origin: TransactionOrigin.fee,
            feeOf: '',
          ),
        ),
        _invalid,
      );
    });

    test('income and expense never name a private fund alias', () {
      const fund = AccountRef.privateFundOf('m2');
      expect(
        validateTransaction(income('1', amount: vnd(1), account: fund)),
        _invalid,
      );
      expect(
        validateTransaction(expense('2', amount: vnd(1), account: fund)),
        _invalid,
      );
    });

    test('income and expense need a category', () {
      expect(
        validateTransaction(income('1', amount: vnd(1), categoryId: '')),
        _invalid,
      );
      expect(
        validateTransaction(expense('2', amount: vnd(1), categoryId: '  ')),
        _invalid,
      );
    });

    test('a blank tag is invalid', () {
      expect(
        validateTransaction(income('1', amount: vnd(1), tags: ['trip', ''])),
        _invalid,
      );
      expect(
        validateTransaction(expense('2', amount: vnd(1), tags: [' '])),
        _invalid,
      );
    });

    test('a note or a tag list over the limits is invalid', () {
      final tags = [for (var i = 0; i < maxTagCount; i++) 'tag$i'];
      expect(
        validateTransaction(income('1', amount: vnd(1), tags: tags)).isOk,
        isTrue,
      );
      expect(
        validateTransaction(
          income('1', amount: vnd(1), tags: [...tags, 'one more']),
        ),
        _invalid,
      );
      expect(
        validateTransaction(
          expense('2', amount: vnd(1), note: 'a' * maxNoteLength),
        ).isOk,
        isTrue,
      );
      expect(
        validateTransaction(
          expense('2', amount: vnd(1), note: 'a' * (maxNoteLength + 1)),
        ),
        _invalid,
      );
    });

    test('an invalid rate is invalid', () {
      for (final rate in ['', '0', '-1', '1e3', '1,5', 'abc']) {
        expect(
          validateTransaction(income('1', amount: usd(1), fxToMain: rate)),
          _invalid,
          reason: rate,
        );
      }
    });

    test('an amount beyond the largest amount is invalid', () {
      expect(
        validateTransaction(expense('1', amount: vnd(maxMinorAmount + 1))),
        _invalid,
      );
      expect(
        validateTransaction(income('2', amount: vnd(-maxMinorAmount - 1))),
        _invalid,
      );
    });

    test('the smallest 64-bit amount is invalid', () {
      // 1 << 63 is the smallest int on the VM, where abs() overflows.
      expect(validateTransaction(expense('1', amount: vnd(1 << 63))), _invalid);
    }, skip: identical(1, 1.0) ? 'ints are 64-bit only on the VM' : false);
  });
}
