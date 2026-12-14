import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/gold_quantity.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';

const _id = '0190a7b2-3c4d-7e5f-8a6b-7c8d9e0f1a2b';
const _chi = 'XAU-CHI-$_id';
const _luong = 'XAU-LUONG-$_id';
const _gram = 'XAU-GRAM-$_id';

void main() {
  group('parseGoldQuantity', () {
    test('reads the decimal mark of the language', () {
      expect(
        parseGoldQuantity('0,5', _chi, AppLanguage.vi),
        const Ok<Money, AmountInputError>(Money(50, _chi)),
      );
      expect(
        parseGoldQuantity('0.5', _chi, AppLanguage.en),
        const Ok<Money, AmountInputError>(Money(50, _chi)),
      );
    });

    test('luong has three digits', () {
      expect(
        parseGoldQuantity('1,255', _luong, AppLanguage.vi),
        const Ok<Money, AmountInputError>(Money(1255, _luong)),
      );
    });

    test('refuses more digits than the unit has', () {
      expect(
        parseGoldQuantity('0,555', _chi, AppLanguage.vi),
        const Err<Money, AmountInputError>(
          AmountInputError.tooManyFractionDigits,
        ),
      );
    });

    test('refuses letters', () {
      expect(
        parseGoldQuantity('abc', _chi, AppLanguage.vi),
        const Err<Money, AmountInputError>(AmountInputError.invalid),
      );
    });
  });

  group('goldQuantityText', () {
    test('trims trailing zeros and uses the mark of the language', () {
      expect(goldQuantityText(const Money(1250, _chi), AppLanguage.vi), '12,5');
      expect(goldQuantityText(const Money(1250, _chi), AppLanguage.en), '12.5');
      expect(goldQuantityText(const Money(300, _chi), AppLanguage.vi), '3');
      expect(goldQuantityText(const Money(5, _chi), AppLanguage.vi), '0,05');
      expect(goldQuantityText(const Money(0, _chi), AppLanguage.vi), '');
    });
  });

  test('goldUnitEquivalents gives the other two units', () {
    // 1.25 luong = 12.5 chi = 46.88 g.
    final lines = goldUnitEquivalents(const Money(1250, _luong));
    expect(lines.map((m) => m.minor), [1250, 4688]);
    expect(lines.map((m) => minorDigitsOf(m.currency)), [2, 2]);
    expect(goldUnitEquivalents(const Money(100, 'VND')), isEmpty);
  });

  group('goldQuantityFor', () {
    test('2 chi for 17.040.000 at 8.520.000 per chi', () {
      expect(
        goldQuantityFor(const Money(17040000, 'VND'), '8520000', _chi),
        const Money(200, _chi),
      );
    });

    test('refuses a result of zero and bad input', () {
      expect(
        goldQuantityFor(const Money(1000, 'VND'), '8520000', _chi),
        isNull,
      );
      expect(goldQuantityFor(const Money(0, 'VND'), '100', _chi), isNull);
      expect(goldQuantityFor(const Money(10, 'VND'), '0', _chi), isNull);
      expect(goldQuantityFor(const Money(10, 'VND'), 'x', _chi), isNull);
    });

    test('works for gram', () {
      expect(
        goldQuantityFor(const Money(2000000, 'VND'), '2000000', _gram),
        const Money(100, _gram),
      );
    });
  });

  group('formatMoney of gold', () {
    test('reads the quantity with its unit in both languages', () {
      expect(formatMoney(const Money(1250, _chi), AppLanguage.vi), '12,50 chỉ');
      expect(formatMoney(const Money(1250, _chi), AppLanguage.en), '12.50 chi');
      expect(formatMoney(const Money(-300, _gram), AppLanguage.vi), '−3,00 g');
    });
  });
}
