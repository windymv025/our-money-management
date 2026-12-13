import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_market_prices_repository.dart';
import 'package:our_money/domain/money/market_prices_repository.dart';
import 'package:our_money/domain/money/market_snapshot.dart';

import '../../contract/market_prices_contract.dart';

class _Harness implements MarketPricesHarness {
  new() : repository = MemoryMarketPricesRepository();

  @override
  final MemoryMarketPricesRepository repository;

  @override
  Future<void> publish(MarketSnapshot snapshot) async =>
      repository.publish(snapshot);
}

void main() {
  marketPricesContract('memory', () async => _Harness());

  test('closes the listener when the app stops listening', () async {
    final repository = MemoryMarketPricesRepository();
    expect(repository.listenerCount, 0);
    final subscription = repository.watch().listen((_) {});
    await pumpEventQueue();
    expect(repository.listenerCount, 1);
    await subscription.cancel();
    expect(repository.listenerCount, 0);
  });

  test('UnavailableMarketPrices never has a price', () async {
    final snapshot = await const UnavailableMarketPrices().watch().first;
    expect(snapshot.isEmpty, isTrue);
  });
}
