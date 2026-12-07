import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/firestore_currency_rates_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_rates.dart';

void main() {
  group('normalizeRateInput', () {
    test('gives the canonical decimal string', () {
      expect(normalizeRateInput('25000'), '25000');
      expect(normalizeRateInput(' 25000.50 '), '25000.5');
      expect(normalizeRateInput('25000.0'), '25000');
      expect(normalizeRateInput('0025000,25'), '25000.25');
      expect(normalizeRateInput('0.5'), '0.5');
      expect(normalizeRateInput('.5'), isNull);
    });

    test('refuses what is not a rate above zero', () {
      for (final text in ['', '0', '0.0', '-1', '1e3', '1.', 'abc', '1 000']) {
        expect(normalizeRateInput(text), isNull, reason: text);
      }
    });

    test('refuses more than ten decimals or twenty-four characters', () {
      expect(normalizeRateInput('1.1234567890'), '1.123456789');
      expect(normalizeRateInput('1.12345678901'), isNull);
      expect(normalizeRateInput('1' * 25), isNull);
    });
  });

  test('addableCurrencies leaves out the main and the ones in use', () {
    expect(addableCurrencies('VND', const []), ['USD', 'EUR']);
    expect(addableCurrencies('VND', ['USD']), ['EUR']);
    expect(addableCurrencies('USD', const []), ['EUR', 'VND']);
    expect(addableCurrencies('VND', ['USD', 'EUR']), isEmpty);
  });

  group('FirestoreCurrencyRatesRepository.saveRates', () {
    final repository = FirestoreCurrencyRatesRepository();

    test('refuses an unknown code or a rate not in canonical form', () async {
      const invalid = Err<void, Failure>(InvalidDataFailure());
      expect(await repository.saveRates('h1', {'JPY': '170'}), invalid);
      expect(await repository.saveRates('h1', {'USD': '25000.50'}), invalid);
      expect(await repository.saveRates('h1', {'USD': '0'}), invalid);
      expect(
        await repository.saveRates('h1', {'USD': '25000', 'EUR': 'x'}),
        invalid,
      );
    });

    test('writes nothing for no rates', () async {
      expect(
        await repository.saveRates('h1', const {}),
        const Ok<void, Failure>(null),
      );
    });
  });

  test('UnavailableCurrencyRates has no rates and refuses a save', () async {
    const repository = UnavailableCurrencyRates();
    expect(await repository.watchRates('h1').first, isEmpty);
    expect(
      await repository.saveRates('h1', {'USD': '25000'}),
      const Err<void, Failure>(SyncRejectedFailure()),
    );
  });
}
