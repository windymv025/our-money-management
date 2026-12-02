import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/data/firestore/outbox/cache_epoch.dart';
import 'package:our_money/data/firestore/outbox/outbox_entry.dart';
import 'package:our_money/data/firestore/outbox/outbox_storage.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../../support/fake_error_reporter.dart';

OutboxEntry _entry(String householdId, String writeId) => OutboxEntry(
  writeId: writeId,
  householdId: householdId,
  uid: 'u1',
  editedAt: DateTime.utc(2026, 12, 1, 8),
  cacheEpoch: 0,
  status: OutboxStatus.pending,
  writes: [
    PlannedWrite(
      path: 'households/$householdId/accounts/A',
      data: {
        LedgerFields.id: 'A',
        LedgerFields.writeId: writeId,
        LedgerFields.editedAt: DateTime.utc(2026, 12, 1, 8),
        LedgerFields.serverUpdatedAt: serverTime,
      },
      merge: false,
    ),
  ],
  marks: [
    OutboxMark(op: WriteOp.create, path: 'households/$householdId/accounts/A'),
  ],
  changeCount: 1,
);

void main() {
  test('the key names the household and the write_id', () {
    expect(outboxKey('h1', 'w1'), 'ourmoney.outbox.h1.w1');
  });

  group('SharedPreferencesOutboxStorage', () {
    late SharedPreferencesAsync preferences;

    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      preferences = SharedPreferencesAsync();
    });

    test('keeps one key per batch and reads back only outbox keys', () async {
      final storage = SharedPreferencesOutboxStorage();
      expect(await storage.write(_entry('h1', 'w1')), isTrue);
      expect(await storage.write(_entry('h2', 'w2')), isTrue);
      await preferences.setString('ourmoney.ledger_mark.h1.shared.x', '1:1');
      await preferences.setInt(cacheEpochKey, 4);

      expect(await preferences.getKeys(), {
        'ourmoney.outbox.h1.w1',
        'ourmoney.outbox.h2.w2',
        'ourmoney.ledger_mark.h1.shared.x',
        cacheEpochKey,
      });
      final read = await storage.readAll();
      expect(read.map((e) => e.writeId).toSet(), {'w1', 'w2'});
      final first = read.singleWhere((e) => e.writeId == 'w1');
      expect(
        first.writes.single.data[LedgerFields.serverUpdatedAt],
        serverTime,
      );
    });

    test('writing again replaces the batch', () async {
      final storage = SharedPreferencesOutboxStorage();
      final entry = _entry('h1', 'w1');
      await storage.write(entry);
      await storage.write(entry.reject(DateTime.utc(2026, 12, 2)));
      final read = await storage.readAll();
      expect(read.single.status, OutboxStatus.rejected);
    });

    test('broken records are left out and reported once, without key or '
        'content', () async {
      final reporter = RecordingErrorReporter();
      final storage = SharedPreferencesOutboxStorage(reporter: reporter);
      await storage.write(_entry('h1', 'w1'));
      await preferences.setString('ourmoney.outbox.h1.bad', 'not json');
      await preferences.setString('ourmoney.outbox.h1.w9', '{"version":1}');
      // A batch under another batch's key.
      await preferences.setString(
        'ourmoney.outbox.h1.w8',
        jsonEncode(_entry('h1', 'w7').toJson()),
      );

      final read = await storage.readAll();
      expect(read.map((e) => e.writeId), ['w1']);
      await storage.readAll();

      expect(reporter.recorded, hasLength(1));
      final report = reporter.recorded.single;
      expect(report.error, const OutboxStorageError('broken'));
      expect(report.reason, outboxStorageErrorReason);
      expect('${report.error}', isNot(contains('h1')));
      expect('${report.error}', isNot(contains('w8')));
    });

    test('remove and removeAll forget only outbox keys', () async {
      final storage = SharedPreferencesOutboxStorage();
      await storage.write(_entry('h1', 'w1'));
      await storage.write(_entry('h1', 'w2'));
      await preferences.setString('ourmoney.other', 'kept');

      await storage.remove('h1', 'w1');
      expect((await storage.readAll()).map((e) => e.writeId), ['w2']);

      await storage.removeAll();
      expect(await storage.readAll(), isEmpty);
      expect(await preferences.getKeys(), {'ourmoney.other'});
    });

    test('never throws when shared_preferences is missing', () async {
      final reporter = RecordingErrorReporter();
      final storage = SharedPreferencesOutboxStorage(
        preferences: () => throw StateError('no plugin'),
        reporter: reporter,
      );
      expect(await storage.readAll(), isEmpty);
      expect(await storage.write(_entry('h1', 'w1')), isFalse);
      await storage.remove('h1', 'w1');
      await storage.removeAll();
      expect(reporter.recorded, isEmpty);
    });
  });

  group('SessionAwareOutboxStorage', () {
    test(
      'keeping data on the device: batches go to the device storage',
      () async {
        final device = MemoryOutboxStorage();
        final storage = SessionAwareOutboxStorage(
          device,
          keepOnDevice: () => true,
        );
        expect(await storage.write(_entry('h1', 'w1')), isTrue);
        expect(device.entries.keys, ['ourmoney.outbox.h1.w1']);
        expect((await storage.readAll()).single.writeId, 'w1');
      },
    );

    test('on a shared computer: batches stay in memory, never on the '
        'device; batches already on the device are still read and '
        'removed', () async {
      final device = MemoryOutboxStorage();
      await device.write(_entry('h1', 'w0'));
      var keep = false;
      final storage = SessionAwareOutboxStorage(
        device,
        keepOnDevice: () => keep,
      );

      expect(await storage.write(_entry('h1', 'w1')), isTrue);
      expect(device.entries.keys, ['ourmoney.outbox.h1.w0']);
      expect((await storage.readAll()).map((e) => e.writeId).toSet(), {
        'w0',
        'w1',
      });

      await storage.remove('h1', 'w0');
      await storage.remove('h1', 'w1');
      expect(await storage.readAll(), isEmpty);

      // Checked at each write.
      keep = true;
      await storage.write(_entry('h1', 'w2'));
      expect(device.entries.keys, ['ourmoney.outbox.h1.w2']);
      await storage.removeAll();
      expect(await storage.readAll(), isEmpty);
    });

    test('a check that throws keeps data on the device', () async {
      final device = MemoryOutboxStorage();
      final storage = SessionAwareOutboxStorage(
        device,
        keepOnDevice: () => throw StateError('no app'),
      );
      await storage.write(_entry('h1', 'w1'));
      expect(device.entries, hasLength(1));
    });
  });

  group('cache epoch', () {
    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
    });

    test('starts at 0 and moves on by one', () async {
      final epoch = SharedPreferencesCacheEpoch();
      expect(await epoch.read(), 0);
      await epoch.bump();
      await epoch.bump();
      expect(await epoch.read(), 2);
      expect(await SharedPreferencesCacheEpoch().read(), 2);
    });

    test('never throws when shared_preferences is missing', () async {
      final epoch = SharedPreferencesCacheEpoch(
        preferences: () => throw StateError('no plugin'),
      );
      expect(await epoch.read(), 0);
      await epoch.bump();
    });

    test('the memory epoch moves on too', () async {
      final epoch = MemoryCacheEpoch(value: 3);
      await epoch.bump();
      expect(await epoch.read(), 4);
    });
  });
}
