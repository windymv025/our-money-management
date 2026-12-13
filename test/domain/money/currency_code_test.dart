import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/money.dart';

const _id = '018f1b6e-7c3a-7d2b-9a4e-0123456789ab';

void main() {
  group('parseCurrencyCode', () {
    test('reads ISO codes', () {
      final vnd = (parseCurrencyCode('VND') as Ok).value as CurrencyCode;
      expect(vnd, isA<IsoCurrencyCode>());
      expect(vnd.minorDigits, 0);
      final usd = (parseCurrencyCode('USD') as Ok).value as CurrencyCode;
      expect(usd.minorDigits, 2);
    });

    test('reads a gold code', () {
      final code =
          (parseCurrencyCode('XAU-LUONG-$_id') as Ok).value as CurrencyCode;
      expect(code, isA<GoldCurrencyCode>());
      expect((code as GoldCurrencyCode).unit, GoldUnit.luong);
      expect(code.id, _id);
      expect(code.minorDigits, 3);
      expect(code.code, 'XAU-LUONG-$_id');
    });

    test('refuses bad codes', () {
      for (final bad in [
        'XAU',
        'vnd',
        'US',
        'USDD',
        '',
        'XAU-LUONG',
        'XAU-OUNCE-$_id',
        'xau-luong-$_id',
        'XAU-CHI-${_id.toUpperCase()}',
        // Version 4, not 7.
        'XAU-CHI-018f1b6e-7c3a-4d2b-9a4e-0123456789ab',
        // Bad variant.
        'XAU-CHI-018f1b6e-7c3a-7d2b-1a4e-0123456789ab',
        'XAU-CHI-$_id ',
      ]) {
        expect(
          parseCurrencyCode(bad),
          const Err<CurrencyCode, Failure>(InvalidDataFailure()),
          reason: bad,
        );
      }
    });
  });

  test('goldCodeFor builds and checks the code', () {
    expect(
      goldCodeFor(GoldUnit.chi, _id),
      const Ok<String, Failure>('XAU-CHI-$_id'),
    );
    expect(
      goldCodeFor(GoldUnit.chi, 'nope'),
      const Err<String, Failure>(InvalidDataFailure()),
    );
  });

  test('minorDigitsOf knows gold units', () {
    expect(minorDigitsOf('XAU-CHI-$_id'), 2);
    expect(minorDigitsOf('XAU-LUONG-$_id'), 3);
    expect(minorDigitsOf('XAU-GRAM-$_id'), 2);
    expect(minorDigitsOf('VND'), 0);
    expect(minorDigitsOf('EUR'), 2);
  });

  group('convertGoldQuantity', () {
    test('1.25 luong is 12.5 chi and 46.88 g', () {
      expect(
        convertGoldQuantity(1250, from: GoldUnit.luong, to: GoldUnit.chi),
        1250,
      );
      expect(
        convertGoldQuantity(1250, from: GoldUnit.luong, to: GoldUnit.gram),
        4688,
      );
    });

    test('keeps 0.01 chi exactly', () {
      expect(convertGoldQuantity(1, from: GoldUnit.chi, to: GoldUnit.chi), 1);
      expect(convertGoldQuantity(1, from: GoldUnit.chi, to: GoldUnit.luong), 1);
    });

    test('rounds half to even, also below zero', () {
      // 0.01 chi = 0.0375 g, shown as 0.04 g.
      expect(convertGoldQuantity(1, from: GoldUnit.chi, to: GoldUnit.gram), 4);
      // 1 g = 0.2667 chi, shown as 0.27.
      expect(
        convertGoldQuantity(100, from: GoldUnit.gram, to: GoldUnit.chi),
        27,
      );
      expect(
        convertGoldQuantity(-1250, from: GoldUnit.luong, to: GoldUnit.gram),
        -4688,
      );
    });

    test('one luong is ten chi and 37.5 g', () {
      expect(
        convertGoldQuantity(1000, from: GoldUnit.luong, to: GoldUnit.chi),
        1000,
      );
      expect(
        convertGoldQuantity(1000, from: GoldUnit.luong, to: GoldUnit.gram),
        3750,
      );
    });
  });
}
