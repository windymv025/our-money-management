import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/sync/sync_marks.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  test('the key names the household, the zone and the collection', () {
    expect(
      ledgerMarkKey('h1', sharedZone, 'transactions'),
      'ourmoney.ledger_mark.h1.shared.transactions',
    );
    expect(
      ledgerMarkKey('h1', 'm1', 'transfer_sides'),
      'ourmoney.ledger_mark.h1.m1.transfer_sides',
    );
  });

  group('usableMark', () {
    test('is 0 without a saved mark', () {
      expect(usableMark(null, 10), 0);
    });

    test('is the saved mark while the cache holds as many documents', () {
      expect(usableMark(const SyncMark(500, 3), 3), 500);
      expect(usableMark(const SyncMark(500, 3), 4), 500);
    });

    test('is 0 when the cache lost documents (cleared, or a memory cache)', () {
      expect(usableMark(const SyncMark(500, 3), 2), 0);
      expect(usableMark(const SyncMark(500, 3), 0), 0);
    });
  });

  group('MemorySyncMarks', () {
    test('reads what it wrote; clearAll removes only ledger marks', () async {
      final marks = MemorySyncMarks();
      await marks.write(
        'ourmoney.ledger_mark.h1.shared.accounts',
        const SyncMark(1, 2),
      );
      marks.marks['other.key'] = const SyncMark(3, 4);
      expect(
        await marks.read('ourmoney.ledger_mark.h1.shared.accounts'),
        const SyncMark(1, 2),
      );
      await marks.clearAll();
      expect(marks.marks.keys, ['other.key']);
    });
  });

  group('SharedPreferencesSyncMarks', () {
    late SharedPreferencesAsync preferences;

    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      preferences = SharedPreferencesAsync();
    });

    test('keeps a mark as a string without user data', () async {
      final marks = SharedPreferencesSyncMarks();
      final key = ledgerMarkKey('h1', sharedZone, 'transactions');
      expect(await marks.read(key), isNull);
      await marks.write(key, const SyncMark(1764475200123456, 42));
      expect(await preferences.getString(key), '1764475200123456:42');
      expect(await marks.read(key), const SyncMark(1764475200123456, 42));
    });

    test('a broken value reads as no mark', () async {
      final marks = SharedPreferencesSyncMarks();
      for (final broken in ['', '1', '1:2:3', 'a:1', '-1:2']) {
        await preferences.setString('ourmoney.ledger_mark.x', broken);
        expect(await marks.read('ourmoney.ledger_mark.x'), isNull);
      }
    });

    test('clearAll removes every ledger mark and nothing else', () async {
      final marks = SharedPreferencesSyncMarks();
      await marks.write(
        ledgerMarkKey('h1', sharedZone, 'accounts'),
        const SyncMark(1, 1),
      );
      await marks.write(
        ledgerMarkKey('h2', 'm1', 'transactions'),
        const SyncMark(2, 2),
      );
      await preferences.setString('ourmoney.other', 'kept');
      await marks.clearAll();
      expect(await preferences.getKeys(), {'ourmoney.other'});
    });

    test('never throws when shared_preferences is missing', () async {
      final marks = SharedPreferencesSyncMarks(
        preferences: () => throw StateError('no plugin'),
      );
      expect(await marks.read('k'), isNull);
      await marks.write('k', const SyncMark(1, 1));
      await marks.clearAll();
    });
  });
}
