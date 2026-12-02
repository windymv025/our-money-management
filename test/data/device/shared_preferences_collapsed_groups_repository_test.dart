import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/device/shared_preferences_collapsed_groups_repository.dart';
import 'package:our_money/data/memory/memory_collapsed_groups_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  test('the key names the user and the household', () {
    expect(collapsedGroupsKey('u1', 'h1'), 'ourmoney.collapsed_groups.u1.h1');
  });

  group('SharedPreferencesCollapsedGroupsRepository', () {
    late SharedPreferencesAsync preferences;

    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      preferences = SharedPreferencesAsync();
    });

    test('reads what it saved, per user and household', () async {
      final repository = SharedPreferencesCollapsedGroupsRepository(
        preferences: () => preferences,
      );
      expect(await repository.read('u1', 'h1'), isEmpty);
      await repository.save('u1', 'h1', {'g2', 'g1'});
      expect(await repository.read('u1', 'h1'), {'g1', 'g2'});
      expect(await repository.read('u2', 'h1'), isEmpty);
      expect(await repository.read('u1', 'h2'), isEmpty);
      expect(
        await preferences.getStringList('ourmoney.collapsed_groups.u1.h1'),
        ['g1', 'g2'],
      );
      // A new repository on the same device: kept across restarts.
      final again = SharedPreferencesCollapsedGroupsRepository(
        preferences: () => preferences,
      );
      expect(await again.read('u1', 'h1'), {'g1', 'g2'});
    });

    test('saving nothing removes the key', () async {
      final repository = SharedPreferencesCollapsedGroupsRepository(
        preferences: () => preferences,
      );
      await repository.save('u1', 'h1', {'g1'});
      await repository.save('u1', 'h1', {});
      expect(
        await preferences.getStringList('ourmoney.collapsed_groups.u1.h1'),
        isNull,
      );
      expect(await repository.read('u1', 'h1'), isEmpty);
    });

    test('never throws when shared_preferences fails: every section in its '
        'default state', () async {
      final repository = SharedPreferencesCollapsedGroupsRepository(
        preferences: () => throw StateError('no plugin'),
      );
      await repository.save('u1', 'h1', {'g1'});
      expect(await repository.read('u1', 'h1'), isEmpty);
    });
  });

  group('SessionAwareCollapsedGroupsRepository', () {
    test('a shared computer keeps the state in memory only', () async {
      final device = MemoryCollapsedGroupsRepository();
      var keep = false;
      final repository = SessionAwareCollapsedGroupsRepository(
        device,
        keepOnDevice: () => keep,
      );
      await repository.save('u1', 'h1', {'g1'});
      expect(await repository.read('u1', 'h1'), {'g1'});
      expect(device.stored, isEmpty);

      keep = true;
      await repository.save('u1', 'h1', {'g2'});
      expect(device.stored, {
        'u1/h1': {'g2'},
      });
      expect(await repository.read('u1', 'h1'), {'g2'});
    });

    test('a failing check keeps the state on the device', () async {
      final device = MemoryCollapsedGroupsRepository();
      final repository = SessionAwareCollapsedGroupsRepository(
        device,
        keepOnDevice: () => throw StateError('no Firestore'),
      );
      await repository.save('u1', 'h1', {'g1'});
      expect(device.stored, {
        'u1/h1': {'g1'},
      });
    });
  });
}
