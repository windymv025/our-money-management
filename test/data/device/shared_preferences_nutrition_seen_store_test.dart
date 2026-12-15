import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/device/shared_preferences_nutrition_seen_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  late SharedPreferencesAsync preferences;
  late SharedPreferencesNutritionSeenStore store;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    preferences = SharedPreferencesAsync();
    store = SharedPreferencesNutritionSeenStore(preferences: () => preferences);
  });

  test('a profile is unseen until it is marked', () async {
    expect(await store.wasSeen('p1'), isFalse);
    await store.markSeen('p1');
    expect(await store.wasSeen('p1'), isTrue);
    expect(await store.wasSeen('p2'), isFalse);
    expect(await preferences.getStringList(nutritionSeenProfilesKey), ['p1']);
  });

  test('marking twice keeps one ID', () async {
    await store.markSeen('p1');
    await store.markSeen('p1');
    expect(await preferences.getStringList(nutritionSeenProfilesKey), ['p1']);
  });

  test('past the cap the oldest IDs go first', () async {
    for (var i = 0; i <= nutritionSeenProfilesMax; i++) {
      await store.markSeen('p$i');
    }
    final ids = await preferences.getStringList(nutritionSeenProfilesKey);
    expect(ids, hasLength(nutritionSeenProfilesMax));
    expect(await store.wasSeen('p0'), isFalse);
    expect(await store.wasSeen('p$nutritionSeenProfilesMax'), isTrue);
  });
}
