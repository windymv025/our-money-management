import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/device/shared_preferences_usage_marker_store.dart';
import 'package:our_money/domain/admin/usage_marker.dart';
import 'package:our_money/domain/admin/usage_marker_ports.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

final UsageMarkerState _state = UsageMarkerState.empty
    .afterActive('2026-12-15')
    .afterRecorded('2026-12-16');

/// What every [UsageMarkerStore] does.
void _contract(String name, UsageMarkerStore Function() create) {
  group(name, () {
    late UsageMarkerStore store;

    setUp(() => store = create());

    test('is empty for a user it knows nothing about', () async {
      final state = await store.read('u1');

      expect(state.lastActiveDay, isNull);
      expect(state.lastRecordedDay, isNull);
      expect(state.writesOn('2026-12-16'), 0);
    });

    test('keeps the state of each user apart', () async {
      await store.write('u1', _state);
      await store.write('u2', UsageMarkerState.empty.afterActive('2026-12-01'));

      final first = await store.read('u1');
      expect(first.lastActiveDay, '2026-12-15');
      expect(first.lastRecordedDay, '2026-12-16');
      expect(first.writesOn('2026-12-16'), 1);
      expect((await store.read('u2')).lastActiveDay, '2026-12-01');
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

  _contract('MemoryUsageMarkerStore', MemoryUsageMarkerStore.new);
  _contract(
    'SharedPreferencesUsageMarkerStore',
    () => SharedPreferencesUsageMarkerStore(preferences: () => preferences),
  );

  test('the stored text holds days and one count only', () async {
    final store = SharedPreferencesUsageMarkerStore(
      preferences: () => preferences,
    );
    await store.write('u1', _state);

    final text = await preferences.getString(usageMarkerStateKey);

    expect(await preferences.getKeys(), {usageMarkerStateKey});
    expect(
      RegExp(r'\d{4}-\d{2}-\d{2}').allMatches(text!).length,
      greaterThanOrEqualTo(3),
    );
    // Survives a restart.
    final again = SharedPreferencesUsageMarkerStore(
      preferences: () => preferences,
    );
    expect((await again.read('u1')).lastRecordedDay, '2026-12-16');
  });

  test(
    'unreadable text gives an empty state and a write still works',
    () async {
      await preferences.setString(usageMarkerStateKey, 'not json');
      final store = SharedPreferencesUsageMarkerStore(
        preferences: () => preferences,
      );

      expect((await store.read('u1')).lastActiveDay, isNull);
      await store.write('u1', _state);
      expect((await store.read('u1')).lastActiveDay, '2026-12-15');
    },
  );

  test('a value that is not a day is ignored', () async {
    await preferences.setString(
      usageMarkerStateKey,
      '{"u1":{"last_active_day":"yesterday","writes_on_day":-3}}',
    );
    final store = SharedPreferencesUsageMarkerStore(
      preferences: () => preferences,
    );

    final state = await store.read('u1');

    expect(state.lastActiveDay, isNull);
    expect(state.writesOnDay, 0);
  });
}
