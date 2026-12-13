import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

NutritionSettings _settings({required bool enabled}) =>
    NutritionSettings(editedAt: DateTime.utc(2026, 12), enabled: enabled);

void main() {
  late MemoryNutritionBackend backend;
  late ProviderContainer container;
  late LedgerScope? scope;

  ProviderContainer make() => ProviderContainer(
    overrides: [
      nutritionBackendProvider.overrideWithValue(backend),
      ledgerScopeProvider.overrideWithValue(scope),
    ],
  );

  setUp(() {
    backend = MemoryNutritionBackend(MemoryNutritionServer());
    scope = const LedgerScope(householdId: 'h1', uid: 'u1', membershipId: 'm1');
    container = make();
    addTearDown(container.dispose);
  });

  test('there is no store or writer until the module is enabled', () async {
    container
      ..listen(nutritionStoreProvider, (_, _) {})
      ..listen(nutritionSettingsProvider, (_, _) {});
    await _settle();
    expect(container.read(nutritionStoreProvider), isNull);
    expect(container.read(nutritionWriterProvider), isNull);

    backend.setSettings(_settings(enabled: true));
    await _settle();
    expect(container.read(nutritionStoreProvider), isNotNull);
    expect(container.read(nutritionWriterProvider), isNotNull);
  });

  test('turning the module off drops the store and its listeners', () async {
    container
      ..listen(nutritionStoreProvider, (_, _) {})
      ..listen(nutritionSettingsProvider, (_, _) {});
    backend.setSettings(_settings(enabled: true));
    await _settle();
    final store = container.read(nutritionStoreProvider)!;

    backend.setSettings(_settings(enabled: false));
    await _settle();
    expect(container.read(nutritionStoreProvider), isNull);
    // The old store no longer follows the household.
    final states = <NutritionState>[];
    final subscription = store.watch().listen(states.add);
    await _settle();
    final before = states.length;
    backend
      ..setOnline(online: false)
      ..setOnline(online: true);
    await _settle();
    expect(states.length, before);
    await subscription.cancel();
  });

  test('without a household there is no store', () async {
    scope = null;
    final other = make();
    addTearDown(other.dispose);
    other
      ..listen(nutritionStoreProvider, (_, _) {})
      ..listen(nutritionSettingsProvider, (_, _) {});
    backend.setSettings(_settings(enabled: true));
    await _settle();
    expect(other.read(nutritionScopeProvider), isNull);
    expect(other.read(nutritionStoreProvider), isNull);
  });

  test(
    'no store opens for a household whose settings are still loading',
    () async {
      final scopeA = scope;
      final live = ProviderContainer(
        overrides: [
          nutritionBackendProvider.overrideWithValue(backend),
          ledgerScopeProvider.overrideWithValue(scopeA),
        ],
      );
      addTearDown(live.dispose);
      live
        ..listen(nutritionStoreProvider, (_, _) {})
        ..listen(nutritionSettingsProvider, (_, _) {});
      backend.setSettings(_settings(enabled: true));
      await _settle();
      expect(live.read(nutritionStoreProvider), isNotNull);

      // Household B: its settings have not arrived; A's value is still held.
      live.updateOverrides([
        nutritionBackendProvider.overrideWithValue(backend),
        ledgerScopeProvider.overrideWithValue(
          const LedgerScope(householdId: 'h2', uid: 'u1', membershipId: 'm2'),
        ),
      ]);
      await _settle();
      expect(live.read(nutritionScopeProvider)?.householdId, 'h2');
      expect(live.read(nutritionStoreProvider), isNull);

      backend.setSettings(_settings(enabled: true));
      await _settle();
      expect(live.read(nutritionStoreProvider), isNotNull);
    },
  );
}
