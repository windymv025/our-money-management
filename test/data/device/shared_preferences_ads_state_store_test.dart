import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/device/shared_preferences_ads_state_store.dart';
import 'package:our_money/data/memory/memory_ads_state_store.dart';
import 'package:our_money/domain/ads/ads_state_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

final AdsState _state = AdsState(
  saveCount: 3,
  lastInterstitialAt: DateTime.utc(2026, 12, 16, 3),
  interstitialDay: '2026-12-16',
  interstitialsToday: 2,
  nativeDismissedAt: DateTime.utc(2026, 12, 16, 4),
);

/// What every [AdsStateStore] does.
void _contract(String name, AdsStateStore Function() create) {
  group(name, () {
    late AdsStateStore store;

    setUp(() => store = create());

    test('is empty for a user it knows nothing about', () async {
      expect(await store.read('u1'), AdsState.empty);
      expect(AdsState.empty.isEmpty, isTrue);
    });

    test('keeps the state of each user apart', () async {
      await store.write('u1', _state);
      await store.write('u2', const AdsState(saveCount: 1));

      expect(await store.read('u1'), _state);
      expect(await store.read('u2'), const AdsState(saveCount: 1));
    });

    test('clear removes the state of every user', () async {
      await store.write('u1', _state);
      await store.write('u2', _state);

      await store.clear();

      expect(await store.read('u1'), AdsState.empty);
      expect(await store.read('u2'), AdsState.empty);
    });
  });
}

void main() {
  late SharedPreferencesAsync preferences;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    preferences = SharedPreferencesAsync();
  });

  _contract('MemoryAdsStateStore', MemoryAdsStateStore.new);
  _contract(
    'SharedPreferencesAdsStateStore',
    () => SharedPreferencesAdsStateStore(preferences: () => preferences),
  );

  test('the stored text holds counters and times only', () async {
    final store = SharedPreferencesAdsStateStore(
      preferences: () => preferences,
    );
    await store.write('u1', _state);

    final text = await preferences.getString(adsStateKey);

    expect(text, isNotNull);
    expect(await preferences.getKeys(), {adsStateKey});
    // Survives a restart.
    final again = SharedPreferencesAdsStateStore(
      preferences: () => preferences,
    );
    expect(await again.read('u1'), _state);
  });

  test(
    'unreadable text gives an empty state and a write still works',
    () async {
      await preferences.setString(adsStateKey, 'not json');
      final store = SharedPreferencesAdsStateStore(
        preferences: () => preferences,
      );

      expect(await store.read('u1'), AdsState.empty);
      await store.write('u1', _state);
      expect(await store.read('u1'), _state);
    },
  );
}
