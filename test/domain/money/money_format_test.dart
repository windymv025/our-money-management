import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';

const String nbsp = ' ';
const String minus = '−';

const AppLanguage vi = AppLanguage.vi;
const AppLanguage en = AppLanguage.en;

void main() {
  group('Money', () {
    test('compares by amount and currency', () {
      expect(const Money(20000, 'VND'), const Money(20000, 'VND'));
      expect(
        const Money(20000, 'VND').hashCode,
        const Money(20000, 'VND').hashCode,
      );
      expect(const Money(20000, 'VND'), isNot(const Money(20000, 'USD')));
      expect(const Money(20000, 'VND'), isNot(const Money(-20000, 'VND')));
    });

    test('minor digits: VND 0, USD and EUR 2, any other code 2', () {
      expect(minorDigitsOf('VND'), 0);
      expect(minorDigitsOf('USD'), 2);
      expect(minorDigitsOf('EUR'), 2);
      expect(minorDigitsOf('JPY'), 2);
    });
  });

  test("the app's own symbols", () {
    expect(currencySymbolOf('VND'), '₫');
    expect(currencySymbolOf('USD'), r'US$');
    expect(currencySymbolOf('EUR'), '€');
    expect(currencySymbolOf('THB'), 'THB');
  });

  group('formatMoney (FR-45)', () {
    test('Vietnamese: dot groups, comma decimals, symbol after a no-break '
        'space', () {
      expect(formatMoney(const Money(20000, 'VND'), vi), '20.000$nbsp₫');
      expect(
        formatMoney(const Money(150050, 'USD'), vi),
        '1.500,50${nbsp}US\$',
      );
      expect(
        formatMoney(const Money(-5000, 'USD'), vi),
        '${minus}50,00${nbsp}US\$',
      );
      expect(formatMoney(const Money(1999, 'EUR'), vi), '19,99$nbsp€');
    });

    test('English: comma groups, dot decimals, symbol first', () {
      expect(formatMoney(const Money(20000, 'VND'), en), '₫20,000');
      expect(formatMoney(const Money(150050, 'USD'), en), r'US$1,500.50');
      expect(formatMoney(const Money(-5000, 'USD'), en), '${minus}US\$50.00');
      expect(formatMoney(const Money(1999, 'EUR'), en), '€19.99');
    });

    test('negative amounts use U+2212, never a hyphen', () {
      final text = formatMoney(const Money(-20000, 'VND'), vi);
      expect(text, '${minus}20.000$nbsp₫');
      expect(text.contains('-'), isFalse);
      expect(formatMoney(const Money(-20000, 'VND'), en), '$minus₫20,000');
    });

    test('small amounts keep their leading zeros', () {
      expect(formatMoney(const Money(5, 'USD'), en), r'US$0.05');
      expect(formatMoney(const Money(0, 'USD'), vi), '0,00${nbsp}US\$');
      expect(formatMoney(const Money(0, 'VND'), vi), '0$nbsp₫');
    });

    test('another currency shows its code', () {
      expect(formatMoney(const Money(100000, 'THB'), vi), '1.000,00${nbsp}THB');
      expect(formatMoney(const Money(100000, 'THB'), en), 'THB${nbsp}1,000.00');
    });

    test('the largest amount stays exact', () {
      expect(
        formatMoney(const Money(maxMinorAmount, 'VND'), en),
        '₫9,007,199,254,740,991',
      );
      expect(
        formatMoney(const Money(maxMinorAmount, 'USD'), vi),
        '90.071.992.547.409,91${nbsp}US\$',
      );
    });
  });

  group('formatMoneyNumber', () {
    test('the absolute number, grouped by language, without symbol', () {
      expect(formatMoneyNumber(const Money(392000, 'VND'), vi), '392.000');
      expect(formatMoneyNumber(const Money(392000, 'VND'), en), '392,000');
      expect(formatMoneyNumber(const Money(-200000, 'VND'), vi), '200.000');
      expect(formatMoneyNumber(const Money(150050, 'USD'), vi), '1.500,50');
      expect(formatMoneyNumber(const Money(150050, 'USD'), en), '1,500.50');
      expect(formatMoneyNumber(const Money(5, 'EUR'), en), '0.05');
      expect(formatMoneyNumber(const Money(0, 'VND'), vi), '0');
    });

    test('trimZeroFraction leaves out a fraction of only zeros', () {
      expect(
        formatMoneyNumber(
          const Money(150000, 'USD'),
          vi,
          trimZeroFraction: true,
        ),
        '1.500',
      );
      expect(formatMoneyNumber(const Money(150000, 'USD'), vi), '1.500,00');
      expect(
        formatMoneyNumber(
          const Money(150050, 'USD'),
          en,
          trimZeroFraction: true,
        ),
        '1,500.50',
      );
      expect(
        formatMoneyNumber(
          const Money(392000, 'VND'),
          vi,
          trimZeroFraction: true,
        ),
        '392.000',
      );
    });
  });

  group('parseMoneyInput', () {
    Money vnd(int minor) => Money(minor, 'VND');
    Money usd(int minor) => Money(minor, 'USD');

    test('VND takes both dot and comma as thousands separators', () {
      for (final language in AppLanguage.values) {
        expect(
          parseMoneyInput('20.000', 'VND', language),
          Ok<Money, AmountInputError>(vnd(20000)),
        );
        expect(
          parseMoneyInput('20,000', 'VND', language),
          Ok<Money, AmountInputError>(vnd(20000)),
        );
        expect(
          parseMoneyInput('1.000.000', 'VND', language),
          Ok<Money, AmountInputError>(vnd(1000000)),
        );
        expect(
          parseMoneyInput('20.000,5', 'VND', language),
          Ok<Money, AmountInputError>(vnd(200005)),
        );
      }
    });

    test('USD: comma decimals in Vietnamese, dot decimals in English', () {
      expect(
        parseMoneyInput('1.500,5', 'USD', vi),
        Ok<Money, AmountInputError>(usd(150050)),
      );
      expect(
        parseMoneyInput('1,500.5', 'USD', en),
        Ok<Money, AmountInputError>(usd(150050)),
      );
      expect(
        parseMoneyInput('1500', 'USD', en),
        Ok<Money, AmountInputError>(usd(150000)),
      );
      expect(
        parseMoneyInput('0,05', 'USD', vi),
        Ok<Money, AmountInputError>(usd(5)),
      );
      expect(
        parseMoneyInput(',5', 'USD', vi),
        Ok<Money, AmountInputError>(usd(50)),
      );
      expect(
        parseMoneyInput('12.', 'USD', en),
        Ok<Money, AmountInputError>(usd(1200)),
      );
    });

    test('USD: too many decimals', () {
      expect(
        parseMoneyInput('1,505', 'USD', vi),
        const Err<Money, AmountInputError>(
          AmountInputError.tooManyFractionDigits,
        ),
      );
      expect(
        parseMoneyInput('1.505', 'USD', en),
        const Err<Money, AmountInputError>(
          AmountInputError.tooManyFractionDigits,
        ),
      );
    });

    test('USD: more than one decimal mark, or a separator in the decimals', () {
      expect(
        parseMoneyInput('1,2,3', 'USD', vi),
        const Err<Money, AmountInputError>(AmountInputError.invalid),
      );
      expect(
        parseMoneyInput('1.2.3', 'USD', en),
        const Err<Money, AmountInputError>(AmountInputError.invalid),
      );
      expect(
        parseMoneyInput('1,5.0', 'USD', vi),
        const Err<Money, AmountInputError>(AmountInputError.invalid),
      );
    });

    test('spaces, no-break spaces included, are ignored', () {
      expect(
        parseMoneyInput(' 20 000 ', 'VND', vi),
        Ok<Money, AmountInputError>(vnd(20000)),
      );
      expect(
        parseMoneyInput('20${nbsp}000', 'VND', vi),
        Ok<Money, AmountInputError>(vnd(20000)),
      );
      expect(
        parseMoneyInput('1 500,50', 'USD', vi),
        Ok<Money, AmountInputError>(usd(150050)),
      );
    });

    test('one leading minus, hyphen or U+2212, makes it negative', () {
      expect(
        parseMoneyInput('-5000', 'VND', vi),
        Ok<Money, AmountInputError>(vnd(-5000)),
      );
      expect(
        parseMoneyInput('${minus}50,00', 'USD', vi),
        Ok<Money, AmountInputError>(usd(-5000)),
      );
      expect(
        parseMoneyInput('- 50.00', 'USD', en),
        Ok<Money, AmountInputError>(usd(-5000)),
      );
    });

    test('errors: empty, invalid, too large', () {
      const empty = Err<Money, AmountInputError>(AmountInputError.empty);
      const invalid = Err<Money, AmountInputError>(AmountInputError.invalid);
      const tooLarge = Err<Money, AmountInputError>(AmountInputError.tooLarge);
      expect(parseMoneyInput('', 'VND', vi), empty);
      expect(parseMoneyInput('  ', 'VND', vi), empty);
      expect(parseMoneyInput(nbsp, 'USD', en), empty);
      expect(parseMoneyInput('12a', 'VND', vi), invalid);
      expect(parseMoneyInput('--5', 'VND', vi), invalid);
      expect(parseMoneyInput('-', 'VND', vi), invalid);
      expect(parseMoneyInput('5-', 'VND', vi), invalid);
      expect(parseMoneyInput('.,', 'VND', vi), invalid);
      expect(parseMoneyInput('₫20.000', 'VND', vi), invalid);
      expect(parseMoneyInput('1e5', 'USD', en), invalid);
      expect(parseMoneyInput('12345678901234567890', 'VND', vi), tooLarge);
      expect(parseMoneyInput('90071992547409,92', 'USD', vi), tooLarge);
    });

    test('the largest amount is accepted', () {
      expect(
        parseMoneyInput('9.007.199.254.740.991', 'VND', vi),
        Ok<Money, AmountInputError>(vnd(maxMinorAmount)),
      );
      expect(
        parseMoneyInput('-90,071,992,547,409.91', 'USD', en),
        Ok<Money, AmountInputError>(usd(-maxMinorAmount)),
      );
    });

    test('reads back what formatMoney writes, without the symbol', () {
      for (final language in AppLanguage.values) {
        for (final money in [
          const Money(150050, 'USD'),
          const Money(20000, 'VND'),
          const Money(1999, 'EUR'),
        ]) {
          final symbol = currencySymbolOf(money.currency);
          final text = formatMoney(money, language).replaceAll(symbol, '');
          expect(
            parseMoneyInput(text, money.currency, language),
            Ok<Money, AmountInputError>(money),
            reason: text,
          );
        }
      }
    });
  });

  test('each language builds its number format once', () {
    for (final language in AppLanguage.values) {
      expect(
        identical(
          numberFormatOfForTest(language),
          numberFormatOfForTest(language),
        ),
        isTrue,
      );
    }
    expect(formatMoney(const Money(-1500, 'VND'), vi), '${minus}1.500$nbsp₫');
    expect(formatMoney(const Money(150050, 'USD'), en), r'US$1,500.50');
  });
}
