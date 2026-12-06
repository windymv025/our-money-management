import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/credit_card.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

void main() {
  group('statementDateIn', () {
    test('keeps a day the month has', () {
      expect(statementDateIn(2027, 3, 20), 20);
      expect(statementDateIn(2027, 3, 31), 31);
      expect(statementDateIn(2027, 1, 1), 1);
    });

    test('falls back to the last day of a shorter month', () {
      expect(statementDateIn(2027, 2, 31), 28);
      expect(statementDateIn(2027, 2, 29), 28);
      expect(statementDateIn(2028, 2, 30), 29);
      expect(statementDateIn(2027, 4, 31), 30);
      expect(statementDateIn(2027, 12, 31), 31);
    });
  });

  group('isValidCreditCardDay', () {
    test('accepts 1 to 31 only', () {
      expect(isValidCreditCardDay(1), isTrue);
      expect(isValidCreditCardDay(31), isTrue);
      expect(isValidCreditCardDay(0), isFalse);
      expect(isValidCreditCardDay(32), isFalse);
      expect(isValidCreditCardDay(null), isFalse);
    });
  });

  group('creditCardDebt', () {
    test('is the balance sign-flipped and unsigned', () {
      expect(
        creditCardDebt(const Money(-3500000, 'VND')),
        const Money(3500000, 'VND'),
      );
    });

    test('is 0 for a card in credit or at 0', () {
      expect(creditCardDebt(const Money(200000, 'VND')), const Money(0, 'VND'));
      expect(creditCardDebt(const Money(0, 'VND')), const Money(0, 'VND'));
    });
  });

  group('creditCardStatement', () {
    Account card({int? statementDay = 20, int? dueDay = 5}) => account(
      'visa',
      type: AccountType.creditCard,
      statementDay: statementDay,
      dueDay: dueDay,
    );

    Transaction spend(
      String id,
      int minor,
      CalendarDay day, {
      DateTime? gone,
    }) => expense(
      id,
      amount: vnd(minor),
      account: owned('visa'),
      occurredOn: day,
      deletedAt: gone,
    );

    Transaction pay(String id, int minor, CalendarDay day) => transfer(
      id,
      amount: vnd(minor),
      from: owned('bank'),
      to: owned('visa'),
      occurredOn: day,
    );

    CreditCardStatement? statement(
      List<Transaction> transactions,
      CalendarDay today, {
      Account? of,
    }) {
      final c = of ?? card();
      return creditCardStatement(
        c,
        LedgerSnapshot(
          accounts: [c, account('bank')],
          transactions: transactions,
        ),
        today,
      );
    }

    test('closed cycle: cycle, due date and amount', () {
      final s = statement([
        spend('a', 2500000, CalendarDay(2027, 3, 1)),
        spend('before', 700000, CalendarDay(2027, 2, 20)),
        spend('after', 300000, CalendarDay(2027, 3, 21)),
      ], CalendarDay(2027, 3, 25))!;
      expect(s.cycleStart, CalendarDay(2027, 2, 21));
      expect(s.cycleEnd, CalendarDay(2027, 3, 20));
      expect(s.dueDate, CalendarDay(2027, 4, 5));
      expect(s.spend, vnd(2500000));
      // Spend after the cycle raises the debt, but the amount stays the
      // cycle's.
      expect(s.amountDue, vnd(2500000));
    });

    test('the cycle includes its first and last day', () {
      final s = statement([
        spend('a', 100, CalendarDay(2027, 2, 21)),
        spend('b', 200, CalendarDay(2027, 3, 20)),
      ], CalendarDay(2027, 3, 25))!;
      expect(s.spend, vnd(300));
    });

    test('before the closing day the last closed cycle is the one before', () {
      final s = statement([], CalendarDay(2027, 3, 20))!;
      expect(s.cycleEnd, CalendarDay(2027, 2, 20));
      expect(s.cycleStart, CalendarDay(2027, 1, 21));
    });

    test('a due day not after the closing date falls in the next month', () {
      final s = statement([], CalendarDay(2027, 3, 25))!;
      expect(s.dueDate, CalendarDay(2027, 4, 5));
      final later = statement(
        [],
        CalendarDay(2027, 3, 25),
        of: card(dueDay: 25),
      )!;
      expect(later.dueDate, CalendarDay(2027, 3, 25));
    });

    test('a part payment after the closing date lowers the amount', () {
      final s = statement([
        spend('a', 2500000, CalendarDay(2027, 3, 1)),
        pay('p', 1000000, CalendarDay(2027, 3, 22)),
      ], CalendarDay(2027, 3, 25))!;
      expect(s.paid, vnd(1000000));
      expect(s.amountDue, vnd(1500000));
    });

    test('a payment within the cycle is not counted as paid', () {
      final s = statement([
        spend('a', 2500000, CalendarDay(2027, 3, 1)),
        pay('p', 1000000, CalendarDay(2027, 3, 10)),
      ], CalendarDay(2027, 3, 25))!;
      expect(s.paid, vnd(0));
      // The debt is lower by the payment, so it caps the amount.
      expect(s.amountDue, vnd(1500000));
    });

    test('overpaid is 0', () {
      final s = statement([
        spend('a', 2500000, CalendarDay(2027, 3, 1)),
        pay('p', 3000000, CalendarDay(2027, 3, 22)),
      ], CalendarDay(2027, 3, 25))!;
      expect(s.amountDue, vnd(0));
    });

    test('short month: day 31 closes on the last day', () {
      final s = statement(
        [],
        CalendarDay(2027, 3, 5),
        of: card(statementDay: 31),
      )!;
      expect(s.cycleEnd, CalendarDay(2027, 2, 28));
      expect(s.cycleStart, CalendarDay(2027, 2, 1));
    });

    test('deleted spend is ignored', () {
      final s = statement([
        spend('a', 2500000, CalendarDay(2027, 3, 1)),
        spend('b', 900000, CalendarDay(2027, 3, 2), gone: DateTime.utc(2027)),
      ], CalendarDay(2027, 3, 25))!;
      expect(s.spend, vnd(2500000));
    });

    test('no statement without a statement day or a due day', () {
      expect(
        statement([], CalendarDay(2027, 3, 25), of: card(statementDay: null)),
        isNull,
      );
      expect(
        statement([], CalendarDay(2027, 3, 25), of: card(dueDay: null)),
        isNull,
      );
    });
  });
}
