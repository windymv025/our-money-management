import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/device/shared_preferences_announcement_stores.dart';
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

  group('SharedPreferencesDismissedAnnouncementStore', () {
    test('keeps the IDs, in order, across restarts', () async {
      final store = SharedPreferencesDismissedAnnouncementStore(
        preferences: () => preferences,
      );
      expect(await store.read(), isEmpty);
      await store.write(['a', 'b']);
      expect(await store.read(), ['a', 'b']);
      expect(await preferences.getStringList(dismissedAnnouncementsKey), [
        'a',
        'b',
      ]);
      final again = SharedPreferencesDismissedAnnouncementStore(
        preferences: () => preferences,
      );
      expect(await again.read(), ['a', 'b']);
    });
  });

  group('SharedPreferencesAnnouncementPreferenceStore', () {
    test('is on until the user turns it off, and says every change', () async {
      final store = SharedPreferencesAnnouncementPreferenceStore(
        preferences: () => preferences,
      );
      final seen = <bool>[];
      final subscription = store.watch().listen(seen.add);
      await pumpEventQueue();
      expect(seen, [true]);

      await store.save(enabled: false);
      await pumpEventQueue();
      expect(seen, [true, false]);
      expect(await preferences.getBool(announcementPushKey), isFalse);

      final again = SharedPreferencesAnnouncementPreferenceStore(
        preferences: () => preferences,
      );
      expect(await again.watch().first, isFalse);
      await subscription.cancel();
    });
  });
}
