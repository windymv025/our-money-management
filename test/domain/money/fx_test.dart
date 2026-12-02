import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';

void main() {
  group('isValidRate', () {
    test('accepts plain decimals above zero', () {
      for (final rate in ['1', '25000.5', '0.00004', '007', '1.000']) {
        expect(isValidRate(rate), isTrue, reason: rate);
      }
    });

    test('rejects anything else', () {
      for (final rate in [
        '',
        '-1',
        '0',
        '0.000',
        '1e3',
        '1,5',
        'abc',
        '.5',
        '5.',
        ' 1',
        '+1',
        '1.2.3',
      ]) {
        expect(isValidRate(rate), isFalse, reason: rate);
      }
    });
  });

  group('convertMoney', () {
    test('from 2 decimals to 0 rounds half to even', () {
      // 1,500.50 USD × 25,000.5 = 37,513,250.25 VND.
      expect(
        convertMoney(
          const Money(150050, 'USD'),
          rate: '25000.5',
          toCurrency: 'VND',
        ),
        const Ok<Money, Failure>(Money(37513250, 'VND')),
      );
    });

    test('an exact half goes to the even neighbour, negative too', () {
      Money? convert(int minor) => convertMoney(
        Money(minor, 'USD'),
        rate: '1',
        toCurrency: 'VND',
      ).fold((money) => money, (_) => null);

      expect(convert(250), const Money(2, 'VND'));
      expect(convert(350), const Money(4, 'VND'));
      expect(convert(-250), const Money(-2, 'VND'));
      expect(convert(-350), const Money(-4, 'VND'));
      expect(convert(251), const Money(3, 'VND'));
      expect(convert(-249), const Money(-2, 'VND'));
      expect(convert(-251), const Money(-3, 'VND'));
    });

    test('from 0 decimals to 2', () {
      expect(
        convertMoney(
          const Money(25000, 'VND'),
          rate: '0.00004',
          toCurrency: 'USD',
        ),
        const Ok<Money, Failure>(Money(100, 'USD')),
      );
    });

    test('between two currencies with decimals', () {
      expect(
        convertMoney(
          const Money(10000, 'EUR'),
          rate: '1.08',
          toCurrency: 'USD',
        ),
        const Ok<Money, Failure>(Money(10800, 'USD')),
      );
    });

    test('the same currency returns the amount, whatever the rate', () {
      for (final rate in ['1', '2.5', '', 'abc']) {
        expect(
          convertMoney(const Money(500, 'VND'), rate: rate, toCurrency: 'VND'),
          const Ok<Money, Failure>(Money(500, 'VND')),
          reason: rate,
        );
      }
    });

    test('an invalid rate is invalid data', () {
      for (final rate in ['', '-1', '0', '1e3', '1,5', 'abc']) {
        expect(
          convertMoney(const Money(500, 'USD'), rate: rate, toCurrency: 'VND'),
          const Err<Money, Failure>(InvalidDataFailure()),
          reason: rate,
        );
      }
    });

    test('a result beyond the largest amount is invalid data', () {
      for (final minor in [maxMinorAmount, -maxMinorAmount]) {
        expect(
          convertMoney(Money(minor, 'VND'), rate: '1', toCurrency: 'USD'),
          const Err<Money, Failure>(InvalidDataFailure()),
          reason: '$minor',
        );
      }
    });

    test('the largest amount itself is accepted', () {
      expect(
        convertMoney(
          const Money(maxMinorAmount, 'USD'),
          rate: '1',
          toCurrency: 'EUR',
        ),
        const Ok<Money, Failure>(Money(maxMinorAmount, 'EUR')),
      );
    });
  });
}
