import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_market_prices_repository.dart';

import '../contract/market_prices_contract.dart';
import '../support/fake_auth_service.dart';

Future<ProviderContainer> _container(
  MemoryMarketPricesRepository repository, {
  required bool signedIn,
}) async {
  final container = ProviderContainer(
    overrides: [
      authStateProvider.overrideWith(
        (ref) => Stream.value(signedIn ? testUser : null),
      ),
      marketPricesRepositoryProvider.overrideWithValue(repository),
    ],
  );
  addTearDown(container.dispose);
  container
    ..listen(authStateProvider, (_, _) {})
    ..listen(marketSnapshotProvider, (_, _) {});
  await pumpEventQueue();
  return container;
}

void main() {
  final taken = DateTime.utc(2026, 12, 13, 3);

  test('a signed-in user gets the snapshot, with one listener', () async {
    final repository = MemoryMarketPricesRepository(contractSnapshot(taken));
    final container = await _container(repository, signedIn: true);
    expect(
      container.read(marketSnapshotProvider).value,
      contractSnapshot(taken),
    );
    expect(repository.listenerCount, 1);
    repository.publish(contractSnapshot(taken, buy: '13300000'));
    await pumpEventQueue();
    expect(
      container.read(marketSnapshotProvider).value?.gold['sjc_bar']?.buy,
      '13300000',
    );
    expect(repository.listenerCount, 1);
  });

  test(
    'a signed-out app shows an empty snapshot and listens to nothing',
    () async {
      final repository = MemoryMarketPricesRepository(contractSnapshot(taken));
      final container = await _container(repository, signedIn: false);
      expect(container.read(marketSnapshotProvider).value?.isEmpty, isTrue);
      expect(repository.listenerCount, 0);
    },
  );

  test('the default repository never has a price', () async {
    final container = ProviderContainer(
      overrides: [
        authStateProvider.overrideWith((ref) => Stream.value(testUser)),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(authStateProvider, (_, _) {})
      ..listen(marketSnapshotProvider, (_, _) {});
    await pumpEventQueue();
    expect(container.read(marketSnapshotProvider).value?.isEmpty, isTrue);
  });
}
