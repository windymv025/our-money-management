import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/device/shared_preferences_device_id_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

final RegExp _uuidV7 = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

void main() {
  late SharedPreferencesAsync preferences;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    preferences = SharedPreferencesAsync();
  });

  SharedPreferencesDeviceIdStore store() =>
      SharedPreferencesDeviceIdStore(preferences: () => preferences);

  test('makes a UUID v7 once and keeps it', () async {
    final first = await store().read();
    expect(_uuidV7.hasMatch(first), isTrue);
    expect(await store().read(), first);
    expect(await preferences.getString(deviceIdKey), first);
  });

  test('keeps the ID it already has', () async {
    await preferences.setString(deviceIdKey, 'saved-id');
    expect(await store().read(), 'saved-id');
  });

  test('a device that cannot store still gets an ID for this run', () async {
    final failing = SharedPreferencesDeviceIdStore(
      preferences: () => throw StateError('no storage'),
      makeId: () => 'run-id',
    );
    expect(await failing.read(), 'run-id');
    expect(await failing.read(), 'run-id');
  });
}
