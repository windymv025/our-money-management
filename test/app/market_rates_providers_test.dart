import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_gold_type_repository.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_market_prices_repository.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/gold_type_use_cases.dart';
import 'package:our_money/domain/money/market_snapshot.dart';

import '../support/fake_auth_service.dart';
import '../support/fake_currency_rates_repository.dart';
import '../support/fake_household_repository.dart';

const String _code = 'XAU-CHI-0190a7b2-3c4d-7e5f-8a6b-7c8d9e0f1a2b';

// Ahead of the real clock: the memory gold repository stamps its documents
// with it, and the snapshots must be newer than those.
final DateTime _now = DateTime.now().toUtc().add(const Duration(hours: 2));
DateTime _ago(int hours) => _now.subtract(Duration(hours: hours));

MarketSnapshot _snapshot(DateTime taken, {String usd = '25400'}) =>
    MarketSnapshot(
      gold: {
        'sjc': MarketGoldPrice(
          priceKey: 'sjc',
          labelVi: 'SJC',
          labelEn: 'SJC',
          buy: '8600000',
          sell: '8700000',
          source: 'sjc',
          fetchedAt: taken,
        ),
      },
      fx: {
        'USD': MarketFxRate(
          code: 'USD',
          vndPerUnit: usd,
          source: 'vcb',
          fetchedAt: taken,
        ),
      },
      updatedAt: taken,
    );

const GoldType _sjc = GoldType(
  code: _code,
  label: 'SJC',
  unit: GoldUnit.chi,
  fxToMain: '8000000',
  visibility: GoldTypeVisibility.shared(),
  priceKey: 'sjc',
);

class _Setup {
  new({
    required this.container,
    required this.rates,
    required this.market,
    required this.server,
  });

  final ProviderContainer container;
  final FakeCurrencyRatesRepository rates;
  final MemoryMarketPricesRepository market;
  final MemoryLedgerServer server;
}

Future<_Setup> _setup({
  HouseholdRole role = HouseholdRole.owner,
  bool autoApply = false,
  MarketSnapshot? snapshot,
  String main = 'VND',
  Map<String, String> stored = const {'USD': '24000'},
}) async {
  final server = MemoryLedgerServer();
  await MemoryGoldTypeRepository(server)
      .createHouseholdType(testHouseholdId, _sjc);
  // The documents changed 100 hours ago, long before any snapshot.
  final rates = FakeCurrencyRatesRepository(stored, _ago(100), autoApply);
  final market = MemoryMarketPricesRepository(snapshot ?? _snapshot(_ago(1)));
  final container = ProviderContainer(
    overrides: <Override>[
      authStateProvider.overrideWith((ref) => Stream.value(testUser)),
      currentHouseholdProvider.overrideWith(
        (ref) => Stream.value(testHousehold(role: role, mainCurrency: main)),
      ),
      currencyRatesRepositoryProvider.overrideWithValue(rates),
      marketPricesRepositoryProvider.overrideWithValue(market),
      goldTypeRepositoryProvider.overrideWithValue(
        MemoryGoldTypeRepository(server),
      ),
      appClockProvider.overrideWithValue(() => _now),
    ],
  );
  addTearDown(container.dispose);
  container
    ..listen(currencyRatesProvider, (_, _) {})
    ..listen(goldTypesByCodeProvider, (_, _) {})
    ..listen(priceSuggestionsProvider, (_, _) {})
    ..listen(priceStripCountProvider, (_, _) {})
    ..listen(autoApplyMarketPricesProvider, (_, _) {})
    ..listen(marketSnapshotProvider, (_, _) {});
  await pumpEventQueue();
  return _Setup(
    container: container,
    rates: rates,
    market: market,
    server: server,
  );
}

void main() {
  _usdMainTests();
  group('with auto-apply off', () {
    test('rates and gold prices are the stored ones', () async {
      final setup = await _setup();
      expect(setup.container.read(currencyRatesProvider).value, {
        'USD': '24000',
      });
      expect(
        setup.container.read(goldTypesByCodeProvider)[_code]?.fxToMain,
        '8000000',
      );
    });

    test('the owner gets suggestions and the strip counts them', () async {
      final setup = await _setup();
      final rows = setup.container.read(priceSuggestionsProvider);
      expect([for (final row in rows) row.code], ['USD', _code]);
      expect(setup.container.read(priceStripCountProvider), 2);
    });

    test('an editor sees no suggestion and no strip', () async {
      final setup = await _setup(role: HouseholdRole.editor);
      expect(setup.container.read(priceSuggestionsProvider), isEmpty);
      expect(setup.container.read(priceStripCountProvider), 0);
    });

    test('never fetched shows nothing', () async {
      final setup = await _setup(snapshot: const MarketSnapshot());
      expect(setup.container.read(priceSuggestionsProvider), isEmpty);
      expect(setup.container.read(priceStripCountProvider), 0);
    });

    test('a snapshot older than 72 h is listed but not counted', () async {
      final setup = await _setup(snapshot: _snapshot(_ago(80)));
      expect(setup.container.read(priceSuggestionsProvider), hasLength(2));
      expect(setup.container.read(priceStripCountProvider), 0);
    });

    test('"Để sau" hides the strip until a newer snapshot', () async {
      final setup = await _setup();
      final updatedAt = setup.container
          .read(marketSnapshotProvider)
          .value
          ?.updatedAt;
      setup.container
          .read(priceStripDismissedProvider.notifier)
          .dismiss(updatedAt);
      expect(setup.container.read(priceStripCountProvider), 0);
      setup.market.publish(_snapshot(_ago(0), usd: '25500'));
      await pumpEventQueue();
      expect(setup.container.read(priceStripCountProvider), 2);
    });
  });

  group('with auto-apply on', () {
    test('valuations follow the newer snapshot, nothing is written', () async {
      final setup = await _setup(autoApply: true);
      expect(setup.container.read(currencyRatesProvider).value, {
        'USD': '25400',
      });
      expect(
        setup.container.read(goldTypesByCodeProvider)[_code]?.fxToMain,
        '8600000',
      );
      expect(setup.rates.saves, isEmpty);
      expect(setup.rates.applies, isEmpty);
      expect(setup.rates.rates, {'USD': '24000'});
      expect(setup.container.read(priceStripCountProvider), 0);
    });

    test('a newer snapshot changes the rate again', () async {
      final setup = await _setup(autoApply: true);
      setup.market.publish(_snapshot(_ago(0), usd: '25500'));
      await pumpEventQueue();
      expect(setup.container.read(currencyRatesProvider).value, {
        'USD': '25500',
      });
    });

    test('a snapshot over 72 h old gives back the stored price', () async {
      final setup = await _setup(
        autoApply: true,
        snapshot: _snapshot(_ago(80)),
      );
      expect(setup.container.read(currencyRatesProvider).value, {
        'USD': '24000',
      });
      expect(
        setup.container.read(goldTypesByCodeProvider)[_code]?.fxToMain,
        '8000000',
      );
    });

    test('a manual change after the snapshot wins', () async {
      final setup = await _setup(autoApply: true);
      setup.rates.now = () => _ago(0);
      await setup.rates.saveRates('h', {'USD': '24500'});
      await pumpEventQueue();
      expect(setup.container.read(currencyRatesProvider).value, {
        'USD': '24500',
      });
    });

    test('turning it off returns to the stored rate', () async {
      final setup = await _setup(autoApply: true);
      await setup.rates.setAutoApply('h', false);
      await pumpEventQueue();
      expect(setup.container.read(currencyRatesProvider).value, {
        'USD': '24000',
      });
    });
  });

  test('applying a price changes the stored rate and the gold value', () async {
    final setup = await _setup();
    final rows = setup.container.read(priceSuggestionsProvider);
    setup.rates.now = () => _ago(0);
    final cases = _useCases(setup);
    final result = await cases.applyMarketPrices(rows, setup.rates);
    expect(result.toString(), contains('2'));
    await pumpEventQueue();
    expect(setup.rates.docs['USD']?.fromMarket, isTrue);
    expect(setup.container.read(currencyRatesProvider).value, {'USD': '25400'});
    expect(
      setup.container.read(goldTypesByCodeProvider)[_code]?.fxToMain,
      '8600000',
    );
    // Nothing differs any more.
    expect(setup.container.read(priceSuggestionsProvider), isEmpty);
  });
}

/// The gold type use cases on the memory server of [_Setup].
GoldTypeUseCases _useCases(_Setup setup) => GoldTypeUseCases(
  repository: MemoryGoldTypeRepository(setup.server),
  writer: MemoryLedgerWriter(
    server: setup.server,
    householdId: testHouseholdId,
    uid: 'u1',
    membershipId: 'm1',
    accountLookup: (_) => null,
  ),
  householdId: testHouseholdId,
  membershipId: 'm1',
);

void _usdMainTests() {
  group('USD main currency with gold and auto-apply on', () {
    test('the quote and the suggestion use the VND rate in force', () async {
      // The stored VND rate is 0.00005; the snapshot (USD 25400 VND) puts
      // 1/25400 in force, and the gold quote must use that one.
      final setup = await _setup(
        autoApply: true,
        main: 'USD',
        stored: const {'VND': '0.00005'},
      );
      final vnd = setup.container.read(currencyRatesProvider).value?['VND'];
      expect(vnd, '0.0000393701');
      final quote = setup.container.read(marketQuoteProvider(_code));
      // 8.600.000 per chi x 0.0000393701 (0.00005 would give 430).
      expect(quote?.rate, '338.58286');
      final row = setup.container
          .read(priceSuggestionsProvider)
          .firstWhere((row) => row.code == _code);
      expect(row.marketRate, quote?.rate);
    });
  });
}
