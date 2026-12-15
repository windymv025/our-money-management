import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/money/market_prices_repository.dart';
import 'package:our_money/domain/money/market_snapshot.dart';

/// One backend under the market prices contract (AD-14, AD-31): the
/// repository the app reads, and a way to do what the server does.
abstract interface class MarketPricesHarness {
  /// The repository under test.
  MarketPricesRepository get repository;

  /// Writes the snapshot as the server would.
  Future<void> publish(MarketSnapshot snapshot);
}

/// A snapshot with one gold price and one rate, taken at [fetchedAt].
MarketSnapshot contractSnapshot(DateTime fetchedAt, {String buy = '13200000'}) {
  return MarketSnapshot(
    updatedAt: fetchedAt,
    gold: {
      'sjc_bar': MarketGoldPrice(
        priceKey: 'sjc_bar',
        labelVi: 'Vàng miếng SJC',
        labelEn: 'SJC gold bar',
        buy: buy,
        sell: '13600000',
        source: 'sjc',
        fetchedAt: fetchedAt,
        sourceTime: fetchedAt,
      ),
    },
    fx: {
      'USD': MarketFxRate(
        code: 'USD',
        vndPerUnit: '25870',
        source: 'vietcombank',
        fetchedAt: fetchedAt,
        sourceTime: fetchedAt,
      ),
    },
    sources: {
      'sjc': MarketSourceStatus(
        id: 'sjc',
        ok: true,
        consecutiveFailures: 0,
        lastSuccessAt: fetchedAt,
      ),
    },
  );
}

/// The behaviour every [MarketPricesRepository] must have. [create] gives a
/// fresh backend with no snapshot written yet.
void marketPricesContract(
  String name,
  Future<MarketPricesHarness> Function() create,
) {
  group('market prices contract: $name', () {
    final first = DateTime.utc(2026, 12, 13, 3);
    final second = DateTime.utc(2026, 12, 13, 4);

    test('a snapshot that was never written is empty', () async {
      final harness = await create();
      final snapshot = await harness.repository.watch().first;
      expect(snapshot.isEmpty, isTrue);
      expect(snapshot.updatedAt, isNull);
    });

    test('gives the snapshot and then every change', () async {
      final harness = await create();
      final seen = <MarketSnapshot>[];
      final subscription = harness.repository.watch().listen(seen.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();
      expect(seen.single.isEmpty, isTrue);

      await harness.publish(contractSnapshot(first));
      await pumpEventQueue();
      expect(seen.last, contractSnapshot(first));

      await harness.publish(contractSnapshot(second, buy: '13300000'));
      await pumpEventQueue();
      expect(seen.last.gold['sjc_bar']?.buy, '13300000');
      expect(seen.last.updatedAt, second);
    });

    test('a new listener gets the latest snapshot at once', () async {
      final harness = await create();
      await harness.publish(contractSnapshot(first));
      expect(await harness.repository.watch().first, contractSnapshot(first));
    });

    test(
      'keeps prices as decimal strings and the time of each price',
      () async {
        final harness = await create();
        await harness.publish(contractSnapshot(first));
        final snapshot = await harness.repository.watch().first;
        expect(snapshot.fx['USD']?.vndPerUnit, '25870');
        expect(snapshot.gold['sjc_bar']?.fetchedAt, first);
        expect(snapshot.sources['sjc']?.consecutiveFailures, 0);
      },
    );
  });
}
