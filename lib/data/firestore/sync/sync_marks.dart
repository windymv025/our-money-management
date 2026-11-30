import 'package:meta/meta.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How far the sync of one ledger channel got (AD-21), kept on the device
/// with the Firestore cache.
@immutable
final class SyncMark {
  /// Creates a mark.
  const new(this.micros, this.count);

  /// The highest `server_updated_at` (microseconds since the epoch) of a
  /// snapshot from the server; the listener asks only for documents at or
  /// after it. 0 reads everything.
  final int micros;

  /// How many documents the channel had when the mark was saved. A cache
  /// holding fewer has lost data, and the mark is not used.
  final int count;

  @override
  bool operator ==(Object other) =>
      other is SyncMark && other.micros == micros && other.count == count;

  @override
  int get hashCode => Object.hash(micros, count);

  @override
  String toString() => 'SyncMark($micros, $count)';
}

/// The start of every ledger mark key.
const String ledgerMarkPrefix = 'ourmoney.ledger_mark.';

/// The key of the mark of [collection] in [zone] of household
/// [householdId]: `ourmoney.ledger_mark.{hid}.{zone}.{collection}`, where
/// [zone] is `shared` or a membership ID. It holds no user data.
String ledgerMarkKey(String householdId, String zone, String collection) =>
    '$ledgerMarkPrefix$householdId.$zone.$collection';

/// The zone name of the shared book in [ledgerMarkKey].
const String sharedZone = 'shared';

/// The mark the listener starts from: the micros of [saved], or 0 when
/// nothing was saved or the cache holds fewer documents ([cachedCount])
/// than when it was saved (AD-21).
int usableMark(SyncMark? saved, int cachedCount) {
  if (saved == null || cachedCount < saved.count) return 0;
  return saved.micros;
}

/// Where the ledger marks are kept on the device. Cleared whenever the
/// Firestore cache is cleared (AD-15, AD-21). No method throws.
abstract interface class SyncMarks {
  /// The mark at [key], or `null`.
  Future<SyncMark?> read(String key);

  /// Keeps [mark] at [key].
  Future<void> write(String key, SyncMark mark);

  /// Removes every ledger mark (keys starting with [ledgerMarkPrefix]).
  Future<void> clearAll();
}

/// [SyncMarks] in memory, for tests and the memory backend.
final class MemorySyncMarks implements SyncMarks {
  /// Creates an empty store.
  new();

  /// The marks by key.
  final Map<String, SyncMark> marks = {};

  @override
  Future<SyncMark?> read(String key) async => marks[key];

  @override
  Future<void> write(String key, SyncMark mark) async => marks[key] = mark;

  @override
  Future<void> clearAll() async =>
      marks.removeWhere((key, _) => key.startsWith(ledgerMarkPrefix));
}

/// [SyncMarks] in `shared_preferences` (`localStorage` on web), each mark a
/// string `{micros}:{count}`. A failure reads as no mark and writes
/// nothing, which only makes the next start read more.
final class SharedPreferencesSyncMarks implements SyncMarks {
  /// Creates the store; [preferences] defaults to a `SharedPreferencesAsync`,
  /// created at the first use.
  new({SharedPreferencesAsync Function()? preferences})
    : _create = preferences ?? SharedPreferencesAsync.new;

  final SharedPreferencesAsync Function() _create;
  SharedPreferencesAsync? _preferences;

  SharedPreferencesAsync get _store => _preferences ??= _create();

  @override
  Future<SyncMark?> read(String key) async {
    try {
      final value = await _store.getString(key);
      return value == null ? null : _parse(value);
    } on Object {
      return null;
    }
  }

  @override
  Future<void> write(String key, SyncMark mark) async {
    try {
      await _store.setString(key, '${mark.micros}:${mark.count}');
    } on Object {
      // Not kept: the next start reads from 0.
    }
  }

  @override
  Future<void> clearAll() async {
    try {
      final keys = await _store.getKeys();
      for (final key in keys) {
        if (key.startsWith(ledgerMarkPrefix)) await _store.remove(key);
      }
    } on Object {
      // A mark left behind is not used once the cache holds fewer
      // documents than its count (usableMark).
    }
  }

  static SyncMark? _parse(String value) {
    final parts = value.split(':');
    if (parts.length != 2) return null;
    final micros = int.tryParse(parts[0]);
    final count = int.tryParse(parts[1]);
    if (micros == null || count == null || micros < 0 || count < 0) {
      return null;
    }
    return SyncMark(micros, count);
  }
}
