import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

void main() {
  group('validateTransaction and eventId (Story 15.1)', () {
    bool ok(Transaction t) => validateTransaction(t).isOk;

    test('an income and an expense may carry an event ID or none', () {
      expect(ok(income('i', amount: vnd(5), eventId: 'E')), isTrue);
      expect(ok(expense('e', amount: vnd(5), eventId: 'E')), isTrue);
      expect(ok(expense('e', amount: vnd(5))), isTrue);
      expect(ok(expense('e', amount: vnd(5), eventId: 'x' * 36)), isTrue);
    });

    test('an event ID is not empty and at most 36 characters', () {
      expect(ok(income('i', amount: vnd(5), eventId: '')), isFalse);
      expect(ok(expense('e', amount: vnd(5), eventId: 'x' * 37)), isFalse);
    });

    test('a fee never carries one', () {
      expect(
        ok(
          expense(
            'f',
            amount: vnd(5),
            feeOf: 't',
            origin: TransactionOrigin.fee,
            eventId: 'E',
          ),
        ),
        isFalse,
      );
      expect(
        ok(
          expense(
            'f',
            amount: vnd(5),
            feeOf: 't',
            origin: TransactionOrigin.fee,
          ),
        ),
        isTrue,
      );
    });

    test('an edit with copyWith keeps the event ID', () {
      final tx = expense('e', amount: vnd(5), eventId: 'E');
      expect((tx.copyWith(note: 'x') as Expense).eventId, 'E');
    });
  });
}
