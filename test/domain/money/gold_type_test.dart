import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';

const _sjc = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';
const _mine = 'XAU-LUONG-018f1b6e-7c3a-7d2b-9a4e-0123456789ac';

GoldType _type(
  String code, {
  String price = '7000000',
  GoldTypeVisibility visibility = const GoldTypeVisibility.shared(),
  String label = 'SJC',
}) {
  final parsed = (parseCurrencyCode(code) as Ok).value as GoldCurrencyCode;
  return GoldType(
    code: code,
    label: label,
    unit: parsed.unit,
    fxToMain: price,
    visibility: visibility,
  );
}

void main() {
  goldTextTests();
  test('valueOfGold is quantity times the document price', () {
    // 12.5 chi at 7,000,000 VND per chi.
    final value = valueOfGold(const Money(1250, _sjc), _type(_sjc), 'VND');
    expect(value, const Ok<Money, Failure>(Money(87500000, 'VND')));
  });

  test('valueOfGold handles luong digits', () {
    // 1.25 luong at 70,000,000 VND per luong.
    final value = valueOfGold(
      const Money(1250, _mine),
      _type(_mine, price: '70000000'),
      'VND',
    );
    expect(value, const Ok<Money, Failure>(Money(87500000, 'VND')));
  });

  test('valueOfGold refuses another code', () {
    expect(
      valueOfGold(const Money(1, 'VND'), _type(_sjc), 'VND'),
      const Err<Money, Failure>(InvalidDataFailure()),
    );
  });

  test('changing the price changes the value only', () {
    final low = valueOfGold(
      const Money(100, _sjc),
      _type(_sjc, price: '1'),
      'VND',
    );
    final high = valueOfGold(
      const Money(100, _sjc),
      _type(_sjc, price: '2'),
      'VND',
    );
    expect(low, const Ok<Money, Failure>(Money(1, 'VND')));
    expect(high, const Ok<Money, Failure>(Money(2, 'VND')));
  });

  test('lookupGoldType prefers the Household type', () {
    final shared = _type(_sjc, label: 'Shared');
    final private = _type(
      _sjc,
      label: 'Private',
      visibility: const GoldTypeVisibility.private('m1'),
    );
    expect(lookupGoldType(_sjc, [shared], [private])?.label, 'Shared');
    expect(lookupGoldType(_sjc, const [], [private])?.label, 'Private');
    expect(lookupGoldType(_mine, [shared], [private]), isNull);
  });

  group('validateGoldTypeInput', () {
    test('trims and normalises', () {
      expect(
        validateGoldTypeInput(label: ' SJC ', priceText: '7000000,50'),
        const Ok<GoldTypeInput, Failure>((label: 'SJC', fxToMain: '7000000.5')),
      );
    });

    test('refuses an empty or long label and a bad price', () {
      for (final (label, price) in [
        ('', '1'),
        ('  ', '1'),
        ('a' * 41, '1'),
        ('SJC', '0'),
        ('SJC', 'abc'),
        ('SJC', '-1'),
      ]) {
        expect(
          validateGoldTypeInput(label: label, priceText: price).isErr,
          isTrue,
          reason: '$label/$price',
        );
      }
      expect(
        validateGoldTypeInput(label: 'a' * 40, priceText: '1').isOk,
        isTrue,
      );
    });
  });

  test('valueGoldHoldings sums priced gold and reports unpriced', () {
    final result = valueGoldHoldings(
      const [
        Money(100, _sjc),
        Money(50, _sjc),
        Money(5, _mine),
        Money(999, 'VND'),
      ],
      'VND',
      {_sjc: _type(_sjc, price: '1000000')},
    );
    expect(result.value, const Money(1500000, 'VND'));
    expect(result.unpriced, [_mine]);
  });
}

void goldTextTests() {
  group('gold type text in files', () {
    final shared = _type(_sjc);
    final private = _type(
      _mine,
      label: 'Nhẫn',
      visibility: const GoldTypeVisibility.private('m1'),
    );

    test('prints the label and the unit', () {
      expect(goldCurrencyText(shared), 'SJC (chi)');
      expect(currencyText(_sjc, {_sjc: shared}), 'SJC (chi)');
      expect(currencyText('VND', {_sjc: shared}), 'VND');
      expect(currencyText(_mine, {_sjc: shared}), _mine);
    });

    test('reads it back ignoring case, Household types first', () {
      expect(goldTypeFromText('sjc (CHI)', [shared], [private]), shared);
      expect(goldTypeFromText(' nhẫn (luong) ', [shared], [private]), private);
      expect(goldTypeFromText('SJC (luong)', [shared], [private]), isNull);
      final clash = _type(
        _mine,
        visibility: const GoldTypeVisibility.private('m1'),
      );
      expect(
        goldTypeFromText('SJC (chi)', [shared], [clash]),
        shared,
        reason: 'the Household type wins',
      );
    });
  });
}
