import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/money/cross_currency.dart';
import 'package:our_money/domain/money/money.dart';

void main() {
  group('derivedPairRate', () {
    test('VND to USD and back', () {
      expect(
        derivedPairRate(const Money(2500000, 'VND'), const Money(10000, 'USD')),
        '0.00004',
      );
      expect(
        derivedPairRate(const Money(10000, 'USD'), const Money(2500000, 'VND')),
        '25000',
      );
    });

    test('keeps ten decimals, rounded half up', () {
      expect(
        derivedPairRate(const Money(9800, 'USD'), const Money(2500000, 'VND')),
        '25510.2040816327',
      );
    });

    test('an amount not above zero has no rate', () {
      expect(
        derivedPairRate(const Money(0, 'USD'), const Money(1, 'VND')),
        isNull,
      );
      expect(
        derivedPairRate(const Money(1, 'USD'), const Money(-1, 'VND')),
        isNull,
      );
    });
  });

  group('pairRateFromCurrent', () {
    const rates = {'USD': '25000', 'EUR': '27500'};

    test('main to secondary and back', () {
      expect(
        pairRateFromCurrent(from: 'VND', to: 'USD', main: 'VND', rates: rates),
        '0.00004',
      );
      expect(
        pairRateFromCurrent(from: 'USD', to: 'VND', main: 'VND', rates: rates),
        '25000',
      );
    });

    test('between two secondary currencies', () {
      expect(
        pairRateFromCurrent(from: 'USD', to: 'EUR', main: 'VND', rates: rates),
        '0.9090909091',
      );
    });

    test('a missing rate gives null', () {
      expect(
        pairRateFromCurrent(from: 'VND', to: 'GBP', main: 'VND', rates: rates),
        isNull,
      );
    });
  });

  group('transferRatesOf', () {
    const rates = {'USD': '25000', 'EUR': '27500'};

    test('into the main currency', () {
      final result = transferRatesOf(
        amount: const Money(10000, 'USD'),
        toAmount: const Money(2500000, 'VND'),
        main: 'VND',
        rates: rates,
      );
      expect(result, (fxToMain: '25000', toFxToMain: '1'));
    });

    test('out of the main currency', () {
      final result = transferRatesOf(
        amount: const Money(2600000, 'VND'),
        toAmount: const Money(10000, 'USD'),
        main: 'VND',
        rates: rates,
      );
      expect(result, (fxToMain: null, toFxToMain: '26000'));
    });

    test('between two secondary currencies uses the current rates', () {
      final result = transferRatesOf(
        amount: const Money(10000, 'USD'),
        toAmount: const Money(9000, 'EUR'),
        main: 'VND',
        rates: rates,
      );
      expect(result, (fxToMain: '25000', toFxToMain: '27500'));
    });

    test('between two secondary currencies the rates of a stored transfer '
        'win over the current ones', () {
      final result = transferRatesOf(
        amount: const Money(10000, 'USD'),
        toAmount: const Money(9000, 'EUR'),
        main: 'VND',
        rates: rates,
        keepFxToMain: '24000',
        keepToFxToMain: '26000',
      );
      expect(result, (fxToMain: '24000', toFxToMain: '26000'));
    });

    test('a missing current rate, or the same currency, gives null', () {
      expect(
        transferRatesOf(
          amount: const Money(10000, 'USD'),
          toAmount: const Money(9000, 'EUR'),
          main: 'VND',
          rates: const {'USD': '25000'},
        ),
        isNull,
      );
      expect(
        transferRatesOf(
          amount: const Money(100, 'USD'),
          toAmount: const Money(100, 'USD'),
          main: 'VND',
          rates: rates,
        ),
        isNull,
      );
    });
  });
}
