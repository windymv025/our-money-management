import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/market_rates.dart';
import 'package:our_money/domain/money/market_snapshot.dart';
import 'package:our_money/domain/money/money.dart';

final DateTime _now = DateTime.utc(2026, 12, 13, 12);

DateTime _ago(int hours) => _now.subtract(Duration(hours: hours));

MarketSnapshot _snapshot({int hours = 1}) => MarketSnapshot(
  gold: {
    'sjc': MarketGoldPrice(
      priceKey: 'sjc',
      labelVi: 'SJC',
      labelEn: 'SJC',
      buy: '8600000',
      sell: '8700000',
      source: 'sjc',
      fetchedAt: _ago(hours),
    ),
  },
  fx: {
    'USD': MarketFxRate(
      code: 'USD',
      vndPerUnit: '25000',
      source: 'vcb',
      fetchedAt: _ago(hours),
    ),
    'EUR': MarketFxRate(
      code: 'EUR',
      vndPerUnit: '27000',
      source: 'vcb',
      fetchedAt: _ago(hours),
    ),
  },
  updatedAt: _ago(hours),
);

const String _goldCode = 'XAU-CHI-0190a8f0-2a3b-7c4d-8e5f-0123456789ab';

GoldType _gold({
  String price = '8000000',
  DateTime? changedAt,
  GoldTypeVisibility visibility = const GoldTypeVisibility.shared(),
  String? priceKey = 'sjc',
}) => GoldType(
  code: _goldCode,
  label: 'SJC',
  unit: GoldUnit.chi,
  fxToMain: price,
  visibility: visibility,
  priceKey: priceKey,
  changedAt: changedAt,
);

void main() {
  group('marketRateToMain', () {
    test('gold in VND: chi, luong and gram', () {
      String? rate(GoldUnit unit) => marketRateToMain(
        _snapshot(),
        mainCurrency: 'VND',
        priceKey: 'sjc',
        unit: unit,
      )?.rate;
      expect(rate(GoldUnit.chi), '8600000');
      expect(rate(GoldUnit.luong), '86000000');
      expect(rate(GoldUnit.gram), '2293333.3333333333');
    });

    test('gold in USD goes through the household VND rate', () {
      final quote = marketRateToMain(
        _snapshot(),
        mainCurrency: 'USD',
        priceKey: 'sjc',
        unit: GoldUnit.chi,
        vndRate: '0.00004',
      );
      expect(quote?.rate, '344');
      expect(quote?.fetchedAt, _ago(1));
      expect(
        marketRateToMain(
          _snapshot(),
          mainCurrency: 'USD',
          priceKey: 'sjc',
          unit: GoldUnit.chi,
        ),
        isNull,
      );
    });

    test('gold without a price gives null', () {
      expect(
        marketRateToMain(
          _snapshot(),
          mainCurrency: 'VND',
          priceKey: 'other',
          unit: GoldUnit.chi,
        ),
        isNull,
      );
    });

    test('FX in VND, cross rate, VND in USD', () {
      expect(
        marketRateToMain(_snapshot(), mainCurrency: 'VND', code: 'USD')?.rate,
        '25000',
      );
      expect(
        marketRateToMain(_snapshot(), mainCurrency: 'USD', code: 'EUR')?.rate,
        '1.08',
      );
      expect(
        marketRateToMain(_snapshot(), mainCurrency: 'USD', code: 'VND')?.rate,
        '0.00004',
      );
    });

    test('FX with no price, or the main currency itself, gives null', () {
      expect(
        marketRateToMain(_snapshot(), mainCurrency: 'VND', code: 'JPY'),
        isNull,
      );
      expect(
        marketRateToMain(_snapshot(), mainCurrency: 'JPY', code: 'USD'),
        isNull,
      );
      expect(
        marketRateToMain(_snapshot(), mainCurrency: 'USD', code: 'USD'),
        isNull,
      );
    });

    test('rounds half to even at 10 digits', () {
      final snapshot = MarketSnapshot(
        fx: {
          'USD': MarketFxRate(
            code: 'USD',
            vndPerUnit: '25400',
            source: 'vcb',
            fetchedAt: _ago(1),
          ),
        },
      );
      expect(
        marketRateToMain(snapshot, mainCurrency: 'USD', code: 'VND')?.rate,
        '0.0000393701',
      );
    });
  });

  group('priceFreshness', () {
    test('never fetched shows nothing', () {
      expect(priceFreshness(null, _now), isNull);
    });
    test('24 h and 72 h are the limits', () {
      expect(priceFreshness(_ago(23), _now), PriceFreshness.fresh);
      expect(priceFreshness(_ago(24), _now), PriceFreshness.fresh);
      expect(priceFreshness(_ago(25), _now), PriceFreshness.stale);
      expect(priceFreshness(_ago(72), _now), PriceFreshness.stale);
      expect(priceFreshness(_ago(73), _now), PriceFreshness.expired);
    });
  });

  group('effectiveRate', () {
    CurrencyRateDoc doc({DateTime? changedAt}) =>
        CurrencyRateDoc(rate: '24000', changedAt: changedAt ?? _ago(100));
    MarketQuote quote(int hours) => (rate: '25400', fetchedAt: _ago(hours));

    test('auto-apply on uses the snapshot at 23 h and 25 h', () {
      expect(effectiveRate(doc(), quote(23), _now, autoApply: true), '25400');
      expect(effectiveRate(doc(), quote(25), _now, autoApply: true), '25400');
    });

    test('73 h old falls back to the document', () {
      expect(effectiveRate(doc(), quote(73), _now, autoApply: true), '24000');
    });

    test('a manual change after the snapshot wins', () {
      expect(
        effectiveRate(doc(changedAt: _ago(1)), quote(5), _now, autoApply: true),
        '24000',
      );
    });

    test('auto-apply off or no quote gives the document rate', () {
      expect(effectiveRate(doc(), quote(1), _now, autoApply: false), '24000');
      expect(effectiveRate(doc(), null, _now, autoApply: true), '24000');
    });

    test('an unknown change time keeps the document rate', () {
      expect(
        effectiveRate(
          const CurrencyRateDoc(rate: '24000'),
          quote(1),
          _now,
          autoApply: true,
        ),
        '24000',
      );
    });
  });

  group('effectiveRates and effectiveGoldTypes', () {
    test('follow the snapshot only with auto-apply on', () {
      final docs = {'USD': CurrencyRateDoc(rate: '24000', changedAt: _ago(99))};
      Map<String, String> rates({required bool on}) => effectiveRates(
        docs,
        snapshot: _snapshot(),
        mainCurrency: 'VND',
        now: _now,
        autoApply: on,
      );
      expect(rates(on: true), {'USD': '25000'});
      expect(rates(on: false), {'USD': '24000'});
    });

    test('gold value follows the effective price, private types do not', () {
      final shared = _gold(changedAt: _ago(99));
      final private = _gold(
        visibility: const GoldTypeVisibility.private('m1'),
        changedAt: _ago(99),
      );
      final types = effectiveGoldTypes(
        [shared, private],
        snapshot: _snapshot(),
        mainCurrency: 'VND',
        vndRate: null,
        now: _now,
        autoApply: true,
      );
      expect(types[0].fxToMain, '8600000');
      expect(types[1].fxToMain, '8000000');
      final value = valueOfGold(const Money(1000, _goldCode), types[0], 'VND');
      expect((value as Ok<Money, dynamic>).value.minor, 86000000);
    });
  });

  group('priceSuggestions', () {
    List<PriceSuggestion> rows(MarketSnapshot snapshot, GoldType type) =>
        priceSuggestions(
          docs: {
            'USD': const CurrencyRateDoc(rate: '25000'),
            'EUR': const CurrencyRateDoc(rate: '26000'),
          },
          goldTypes: [type],
          snapshot: snapshot,
          mainCurrency: 'VND',
          now: _now,
        );

    test('lists only what differs, selectable when fresh', () {
      final list = rows(_snapshot(), _gold());
      expect([for (final row in list) row.code], ['EUR', _goldCode]);
      expect(list.every((row) => row.selectable), isTrue);
      expect(list.first.marketRate, '27000');
    });

    test('an expired row is listed but not selectable', () {
      final list = rows(_snapshot(hours: 80), _gold());
      expect(list, isNotEmpty);
      expect(list.every((row) => !row.selectable), isTrue);
      expect(list.first.blocked, SuggestionBlock.expired);
    });

    test('a type without a price is listed with noPrice', () {
      final list = rows(_snapshot(), _gold(priceKey: 'other'));
      expect(list.last.blocked, SuggestionBlock.noPrice);
    });

    test('a manual-only or private type is not listed', () {
      expect(rows(_snapshot(), _gold(priceKey: null)).map((r) => r.code), [
        'EUR',
      ]);
      expect(
        rows(
          _snapshot(),
          _gold(visibility: const GoldTypeVisibility.private('m1')),
        ).map((r) => r.code),
        ['EUR'],
      );
    });

    test('never fetched shows nothing', () {
      expect(rows(const MarketSnapshot(), _gold()), isEmpty);
    });
  });
}
