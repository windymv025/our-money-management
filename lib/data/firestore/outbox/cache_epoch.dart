import 'package:shared_preferences/shared_preferences.dart';

/// The key of the cache epoch on the device.
const String cacheEpochKey = 'ourmoney.cache_epoch';

/// A number that grows each time the Firestore cache, and with it the
/// SDK's queue of pending writes, is cleared or found lost (AD-20): when
/// the local data is cleared, and when a ledger channel finds fewer
/// documents in the cache than its saved mark counted (a memory cache on
/// web included).
///
/// The outbox remembers the epoch of each batch: a batch of an older epoch
/// is no longer in the SDK's queue, so the outbox sends it again. No method
/// throws.
abstract interface class CacheEpoch {
  /// The epoch now; 0 when none was ever kept or it cannot be read.
  Future<int> read();

  /// Moves the epoch on by one.
  Future<void> bump();
}

/// [CacheEpoch] in memory, for tests and the memory backend.
final class MemoryCacheEpoch implements CacheEpoch {
  /// Creates the epoch [value].
  new({this.value = 0});

  /// The epoch now.
  int value;

  @override
  Future<int> read() async => value;

  @override
  Future<void> bump() async => value++;
}

/// [CacheEpoch] in `shared_preferences` (`localStorage` on web), as an
/// integer at [cacheEpochKey]. A failed read reads as 0, a failed bump
/// changes nothing.
final class SharedPreferencesCacheEpoch implements CacheEpoch {
  /// Creates the epoch; [preferences] defaults to a `SharedPreferencesAsync`,
  /// created at the first use.
  new({SharedPreferencesAsync Function()? preferences})
    : _create = preferences ?? SharedPreferencesAsync.new;

  final SharedPreferencesAsync Function() _create;
  SharedPreferencesAsync? _preferences;

  SharedPreferencesAsync get _store => _preferences ??= _create();

  @override
  Future<int> read() async {
    try {
      return await _store.getInt(cacheEpochKey) ?? 0;
    } on Object {
      return 0;
    }
  }

  @override
  Future<void> bump() async {
    try {
      final now = await _store.getInt(cacheEpochKey) ?? 0;
      await _store.setInt(cacheEpochKey, now + 1);
    } on Object {
      // Not kept: a batch lost with the cache is then checked as if the
      // SDK still had it, and counts as refused when the server lacks it.
    }
  }
}
