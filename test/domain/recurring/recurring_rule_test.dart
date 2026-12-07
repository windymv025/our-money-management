import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

void main() {
  group('RecurrenceUnit and RecurrenceShowMode', () {
    test('read back from their wire names, and only those', () {
      for (final unit in RecurrenceUnit.values) {
        expect(RecurrenceUnit.fromWire(unit.wireName), unit);
      }
      expect(RecurrenceUnit.fromWire('decade'), isNull);
      expect(RecurrenceUnit.fromWire(null), isNull);
      expect(RecurrenceUnit.month.wireName, 'month');
      for (final mode in RecurrenceShowMode.values) {
        expect(RecurrenceShowMode.fromWire(mode.wireName), mode);
      }
      expect(RecurrenceShowMode.fromWire('never'), isNull);
      expect(RecurrenceShowMode.fromPeriodStart.wireName, 'from_period_start');
    });
  });

  group('validateRecurringRule', () {
    bool valid(RecurringRule rule) => validateRecurringRule(rule).isOk;

    test('accepts an expense, an income and a transfer', () {
      expect(valid(recurringRule('r')), isTrue);
      expect(valid(recurringRule('r', kind: TransactionKind.income)), isTrue);
      expect(valid(recurringRule('r', kind: TransactionKind.transfer)), isTrue);
    });

    test('returns the rule itself, or InvalidDataFailure', () {
      final rule = recurringRule('r');
      expect(validateRecurringRule(rule), Ok<RecurringRule, Failure>(rule));
      expect(
        validateRecurringRule(rule.copyWith(interval: 0)),
        const Err<RecurringRule, Failure>(InvalidDataFailure()),
      );
    });

    test('the interval is 1 to 999', () {
      expect(valid(recurringRule('r')), isTrue);
      expect(valid(recurringRule('r', interval: 999)), isTrue);
      expect(valid(recurringRule('r', interval: 0)), isFalse);
      expect(valid(recurringRule('r', interval: -1)), isFalse);
      expect(valid(recurringRule('r', interval: 1000)), isFalse);
    });

    test('the version is at least 1', () {
      expect(valid(recurringRule('r', version: 2)), isTrue);
      expect(valid(recurringRule('r', version: 0)), isFalse);
    });

    test('the amount is not zero, and above zero for a transfer', () {
      expect(valid(recurringRule('r', amount: vnd(0))), isFalse);
      expect(valid(recurringRule('r', amount: vnd(-5000))), isTrue);
      expect(
        valid(
          recurringRule(
            'r',
            kind: TransactionKind.transfer,
            amount: vnd(-5000),
          ),
        ),
        isFalse,
      );
      expect(
        valid(recurringRule('r', amount: const Money(9007199254740992, 'VND'))),
        isFalse,
      );
    });

    test('income and expense need a category and no destination', () {
      expect(valid(recurringRule('r').copyWith(categoryId: null)), isFalse);
      expect(valid(recurringRule('r').copyWith(categoryId: ' ')), isFalse);
      expect(valid(recurringRule('r').copyWith(toAccountId: 'bank')), isFalse);
    });

    test('a transfer needs a destination other than its source, and no '
        'category', () {
      final transfer = recurringRule('r', kind: TransactionKind.transfer);
      expect(valid(transfer.copyWith(toAccountId: null)), isFalse);
      expect(valid(transfer.copyWith(toAccountId: 'wallet')), isFalse);
      expect(valid(transfer.copyWith(categoryId: 'food')), isFalse);
    });

    test('tags and note have the transaction limits', () {
      expect(valid(recurringRule('r', tags: [' '])), isFalse);
      expect(
        valid(recurringRule('r', tags: [for (var i = 0; i < 21; i++) 't$i'])),
        isFalse,
      );
      expect(valid(recurringRule('r', note: 'x' * 1001)), isFalse);
      expect(valid(recurringRule('r', note: 'x' * 1000)), isTrue);
    });
  });
}
