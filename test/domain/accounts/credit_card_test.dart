import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/credit_card.dart';
import 'package:our_money/domain/money/money.dart';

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
}
