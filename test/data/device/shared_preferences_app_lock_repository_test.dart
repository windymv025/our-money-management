import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/device/shared_preferences_app_lock_repository.dart';
import 'package:our_money/data/memory/memory_app_lock_repository.dart';
import 'package:our_money/domain/applock/app_lock.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  late SharedPreferencesAsync preferences;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    preferences = SharedPreferencesAsync();
  });

  SharedPreferencesAppLockRepository repository() =>
      SharedPreferencesAppLockRepository(preferences: () => preferences);

  final config = AppLockConfig.forPin(
    '2468',
    timeout: AppLockTimeout.fifteenMinutes,
    random: Random(7),
    biometric: true,
  );

  test('the lock is off until one is saved', () async {
    expect(await repository().read(), isNull);
  });

  test('reads what it saved, also from a new repository', () async {
    expect(await repository().save(config), isTrue);
    final read = await repository().read();
    expect(read, config);
    expect(read!.accepts('2468'), isTrue);
  });

  test('keeps the hash, never the PIN', () async {
    await repository().save(config);
    final stored = await preferences.getString(appLockKey);
    expect(stored, isNotNull);
    expect(stored, isNot(contains('2468')));
  });

  test('clear turns the lock off', () async {
    await repository().save(config);
    await repository().clear();
    expect(await repository().read(), isNull);
  });

  test('a damaged value reads as the lock being off', () async {
    for (final text in [
      '',
      'a|b',
      'a|b|forever|1',
      '|b|oneHour|1',
      'a|b|c|d|e',
    ]) {
      await preferences.setString(appLockKey, text);
      expect(await repository().read(), isNull, reason: text);
    }
  });

  test('a store that fails reads as off and never throws', () async {
    final broken = SharedPreferencesAppLockRepository(
      preferences: () => throw StateError('no storage'),
    );
    expect(await broken.read(), isNull);
    expect(await broken.save(config), isFalse);
    await broken.clear();
  });

  test('MemoryAppLockRepository keeps the lock in memory', () async {
    final memory = MemoryAppLockRepository();
    expect(await memory.read(), isNull);
    await memory.save(config);
    expect(await memory.read(), config);
    await memory.clear();
    expect(await memory.read(), isNull);
  });
}
