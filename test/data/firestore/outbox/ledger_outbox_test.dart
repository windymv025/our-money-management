import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/data/firestore/outbox/cache_epoch.dart';
import 'package:our_money/data/firestore/outbox/ledger_outbox.dart';
import 'package:our_money/data/firestore/outbox/outbox_entry.dart';
import 'package:our_money/data/firestore/outbox/outbox_storage.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/sync/background_tasks.dart';
import 'package:our_money/domain/sync/pending_changes_repository.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/services/error_reporter.dart';

import '../../../support/fake_error_reporter.dart';
import '../../../support/ledger_fixtures.dart';

final DateTime _t0 = DateTime.utc(2026, 12, 1, 8);

/// A planned batch creating account [id] in household [householdId].
PlannedBatch _batch(
  String writeId, {
  String id = 'A',
  String householdId = 'h1',
  DateTime? editedAt,
  int changes = 1,
}) => PlannedBatch(
  writeId: writeId,
  editedAt: editedAt ?? _t0,
  writes: [
    for (var i = 0; i < changes; i++)
      PlannedWrite(
        path: 'households/$householdId/accounts/$id$i',
        data: {
          LedgerFields.id: '$id$i',
          LedgerFields.writeId: writeId,
          LedgerFields.serverUpdatedAt: serverTime,
        },
        merge: false,
      ),
  ],
  changes: [
    for (var i = 0; i < changes; i++) AccountChange.create(account('$id$i')),
  ],
  lookups: 3,
);

/// A pending entry of an earlier session.
OutboxEntry _earlier(
  String writeId, {
  String householdId = 'h1',
  DateTime? editedAt,
  int cacheEpoch = 0,
  int changes = 1,
}) => OutboxEntry.fromPlanned(
  _batch(
    writeId,
    householdId: householdId,
    editedAt: editedAt,
    changes: changes,
  ),
  householdId: householdId,
  uid: 'u1',
  cacheEpoch: cacheEpoch,
);

/// An [OutboxServer] whose answers the test sets, recording each call.
final class _FakeServer implements OutboxServer {
  bool drained = true;
  int waits = 0;
  Duration? lastTimeout;
  final Map<String, OutboxCheck> marks = {};
  final List<String> read = [];
  final List<OutboxEntry> resent = [];
  OutboxCheck resendAnswer = const OutboxFound([]);
  Completer<void>? holdRead;

  @override
  Future<bool> waitForPendingWrites(Duration timeout) async {
    waits++;
    lastTimeout = timeout;
    return drained;
  }

  @override
  Future<OutboxCheck> readMarks(OutboxEntry entry) async {
    read.add(entry.writeId);
    await holdRead?.future;
    return marks[entry.writeId] ?? const OutboxFound([]);
  }

  @override
  Future<OutboxCheck> resend(OutboxEntry entry) async {
    resent.add(entry);
    return resendAnswer;
  }

  @override
  Future<List<OutboxReceipt>> committedReceipts(OutboxEntry entry) async => [
    for (final mark in entry.marks)
      OutboxReceipt(
        path: mark.path,
        editedAt: entry.editedAt,
        serverUpdatedAt: _t0.add(const Duration(seconds: 1)),
      ),
  ];
}

/// An [OutboxStorage] that calls [onWrite] before each write.
final class _SpyStorage implements OutboxStorage {
  final MemoryOutboxStorage inner = MemoryOutboxStorage();
  void Function(OutboxEntry entry)? onWrite;

  @override
  Future<List<OutboxEntry>> readAll() => inner.readAll();

  @override
  Future<bool> write(OutboxEntry entry) {
    onWrite?.call(entry);
    return inner.write(entry);
  }

  @override
  Future<void> remove(String householdId, String writeId) =>
      inner.remove(householdId, writeId);

  @override
  Future<void> removeAll() => inner.removeAll();
}

/// A lock always held elsewhere (another tab).
final class _BusyLock implements DeviceLock {
  @override
  Future<bool> tryRun(String name, Future<void> Function() action) async =>
      false;
}

void main() {
  late MemoryOutboxStorage storage;
  late MemoryCacheEpoch epoch;
  late _FakeServer server;
  late DateTime now;

  LedgerOutbox outbox({
    DeviceLock? lock,
    ErrorReporter? reporter,
    bool online = true,
    OutboxStorage? storageOverride,
  }) {
    final created = LedgerOutbox(
      storage: storageOverride ?? storage,
      epoch: epoch,
      server: server,
      lock: lock,
      reporter: reporter,
      clock: () => now,
      isOnline: () async => online,
    );
    addTearDown(created.close);
    return created;
  }

  setUp(() {
    storage = MemoryOutboxStorage();
    epoch = MemoryCacheEpoch();
    server = _FakeServer();
    now = _t0;
  });

  group('the writer side', () {
    test('a batch is kept as pending before its commit reaches the '
        'server', () async {
      final memory = MemoryLedgerServer();
      final spy = _SpyStorage();
      final kept = <OutboxStatus>[];
      spy.onWrite = (entry) {
        kept.add(entry.status);
        if (entry.status == OutboxStatus.pending) {
          expect(memory.document('households/h1/accounts/A'), isNull);
        }
      };
      final box = outbox(storageOverride: spy);
      final writer = MemoryLedgerWriter(
        server: memory,
        householdId: 'h1',
        uid: 'u1',
        membershipId: 'm1',
        accountLookup: (_) => null,
        outbox: box,
      );
      final batch = switch (await writer.write([
        LedgerOperation(AccountChange.create(account('A'))),
      ])) {
        Ok(:final value) => value.single,
        Err(:final error) => fail('$error'),
      };
      await batch.confirmed;
      await pumpEventQueue();

      expect(kept, [OutboxStatus.pending, OutboxStatus.confirmed]);
      expect(memory.document('households/h1/accounts/A'), isNotNull);
      final entry = box.entries.single;
      expect(entry.writeId, batch.writeId);
      expect(entry.receipts.single.serverUpdatedAt, isNotNull);
    });

    test('taken: confirmed with receipts; refused: rejected; failed: still '
        'pending, for settle', () async {
      final box = outbox();
      await box.record('h1', 'u1', _batch('w1'));
      await box.record('h1', 'u1', _batch('w2', id: 'B'));
      await box.record('h1', 'u1', _batch('w3', id: 'C'));
      expect(box.current.total, 3);
      expect(box.liveWriteIds, {'w1', 'w2', 'w3'});

      now = _t0.add(const Duration(minutes: 1));
      await box.committed('w1', CommitOutcome.taken);
      await box.committed('w2', CommitOutcome.refused);
      await box.committed('w3', CommitOutcome.failed);

      OutboxEntry entry(String id) =>
          box.entries.singleWhere((e) => e.writeId == id);
      expect(entry('w1').status, OutboxStatus.confirmed);
      expect(entry('w1').confirmedAt, now);
      expect(entry('w1').receipts.single.serverUpdatedAt, isNotNull);
      expect(entry('w2').status, OutboxStatus.rejected);
      expect(entry('w2').rejectedAt, now);
      expect(entry('w3').status, OutboxStatus.pending);
      expect(box.liveWriteIds, isEmpty);
      expect(box.current.total, 1);
      expect((await storage.readAll()).map((e) => e.status).toSet(), {
        OutboxStatus.confirmed,
        OutboxStatus.rejected,
        OutboxStatus.pending,
      });
    });

    test('a batch that cannot be kept is reported once, without content, '
        'and still counted', () async {
      final reporter = RecordingErrorReporter();
      storage.failWrites = true;
      final box = outbox(reporter: reporter);
      await box.record('h1', 'u1', _batch('w1'));
      await box.record('h1', 'u1', _batch('w2', id: 'B'));
      await pumpEventQueue();

      expect(box.current.total, 2);
      expect(reporter.recorded, hasLength(1));
      expect(reporter.recorded.single.error, const OutboxStorageError('write'));
      expect(reporter.recorded.single.reason, outboxStorageErrorReason);
    });

    test(
      'the count is by change, by household, with the oldest time',
      () async {
        final box = outbox();
        final changes = <PendingChanges>[];
        final watching = box.watch().listen(changes.add);
        addTearDown(watching.cancel);
        await pumpEventQueue();

        await box.record(
          'h1',
          'u1',
          _batch('w1', editedAt: _t0.add(const Duration(hours: 1)), changes: 2),
        );
        await box.record('h2', 'u1', _batch('w2', householdId: 'h2'));
        await pumpEventQueue();

        expect(changes.first.total, 0);
        final last = changes.last;
        expect(last.of('h1'), 2);
        expect(last.of('h2'), 1);
        expect(last.total, 3);
        expect(last.oldestPendingAt, _t0);
      },
    );

    test('the IDs of the documents of pending batches, fee companion '
        'included, by household; gone once taken or refused', () async {
      final box = outbox();
      final transferTx = transfer('t1', amount: vnd(2000000));
      final feeTx = fee('t1-fee', transferId: 't1', amount: vnd(3300));
      PlannedBatch transactionBatch(String writeId, List<Transaction> txs) =>
          PlannedBatch(
            writeId: writeId,
            editedAt: _t0,
            writes: [
              for (final tx in txs)
                PlannedWrite(
                  path: 'households/h1/transactions/${tx.id}',
                  data: {LedgerFields.id: tx.id},
                  merge: false,
                ),
            ],
            changes: [for (final tx in txs) TransactionChange.create(tx)],
            lookups: 2,
          );
      await box.record('h1', 'u1', transactionBatch('w1', [transferTx, feeTx]));
      await box.record(
        'h1',
        'u1',
        transactionBatch('w2', [expense('e1', amount: vnd(1))]),
      );
      await box.record('h2', 'u1', _batch('w3', householdId: 'h2'));

      expect(box.current.pendingIdsOf('h1'), {'t1', 't1-fee', 'e1'});
      expect(box.current.isPending('h1', 't1-fee'), isTrue);
      expect(box.current.isPending('h2', 'A0'), isTrue);
      expect(box.current.isPending('h2', 't1'), isFalse);

      await box.committed('w1', CommitOutcome.taken);
      expect(box.current.pendingIdsOf('h1'), {'e1'});
      await box.committed('w2', CommitOutcome.refused);
      expect(box.current.pendingIdsOf('h1'), isEmpty);
      expect(box.current.pendingIdsByHousehold.keys, ['h2']);
    });

    test('after close, late answers change nothing', () async {
      final box = outbox();
      await box.record('h1', 'u1', _batch('w1'));
      final writes = storage.writes;
      await box.close();
      await box.committed('w1', CommitOutcome.taken);
      expect(storage.writes, writes);
      expect((await storage.readAll()).single.status, OutboxStatus.pending);
    });
  });

  group('loading', () {
    test('receipts older than 30 days go; newer ones and pending batches '
        'stay', () async {
      final old = _earlier('old')
          .confirm(_t0.subtract(const Duration(days: 31)), const []);
      final recent = _earlier(
        'recent',
        editedAt: _t0,
      ).confirm(_t0.subtract(const Duration(days: 29)), const []);
      final pending = _earlier('pending');
      for (final entry in [old, recent, pending]) {
        await storage.write(entry);
      }

      final box = outbox();
      expect(await box.watchCount().first, 1);
      expect(box.entries.map((e) => e.writeId).toSet(), {'recent', 'pending'});
      expect((await storage.readAll()).map((e) => e.writeId).toSet(), {
        'recent',
        'pending',
      });

      // Two days later the next round drops the other receipt.
      now = _t0.add(const Duration(days: 2));
      await box.settle();
      expect(box.entries.map((e) => e.writeId), ['pending']);
    });
  });

  group('settle', () {
    test('checks the batches of an earlier session, oldest first; found is '
        'confirmed, missing or denied is rejected', () async {
      await storage.write(
        _earlier('w-late', editedAt: _t0.add(const Duration(minutes: 2))),
      );
      await storage.write(_earlier('w-early', editedAt: _t0));
      await storage.write(
        _earlier('w-mid', editedAt: _t0.add(const Duration(minutes: 1))),
      );
      server.marks['w-mid'] = const OutboxMissing();
      server.marks['w-late'] = const OutboxDenied();

      final box = outbox();
      await box.settle();

      expect(server.read, ['w-early', 'w-mid', 'w-late']);
      expect(server.lastTimeout, const Duration(seconds: 30));
      OutboxStatus status(String id) =>
          box.entries.singleWhere((e) => e.writeId == id).status;
      expect(status('w-early'), OutboxStatus.confirmed);
      expect(status('w-mid'), OutboxStatus.rejected);
      expect(status('w-late'), OutboxStatus.rejected);
      expect(box.current.total, 0);
      expect(server.resent, isEmpty);

      // A rejected batch is never checked or sent again.
      await box.settle();
      expect(server.read, hasLength(3));
      expect(server.resent, isEmpty);
    });

    test('unreachable stops the round; the rest stays pending', () async {
      await storage.write(_earlier('w1', editedAt: _t0));
      await storage.write(
        _earlier('w2', editedAt: _t0.add(const Duration(minutes: 1))),
      );
      server.marks['w1'] = const OutboxUnreachable();

      final box = outbox();
      await box.settle();

      expect(server.read, ['w1']);
      expect(box.current.total, 2);
    });

    test('a batch of another cache epoch is sent again, as it was, in this '
        'epoch', () async {
      final earlier = _earlier('w1');
      await storage.write(earlier);
      await epoch.bump();

      final box = outbox();
      await box.settle();

      expect(server.read, isEmpty);
      expect(server.resent.single.writeId, 'w1');
      expect(server.resent.single.cacheEpoch, 1);
      expect(
        server.resent.single.writes.single.path,
        earlier.writes.single.path,
      );
      expect(server.resent.single.editedAt, earlier.editedAt);
      final entry = box.entries.single;
      expect(entry.status, OutboxStatus.confirmed);
      expect(entry.cacheEpoch, 1);
    });

    test('sent again and refused: rejected; sent again and unreachable: '
        'pending in this epoch, checked by marks next time', () async {
      await storage.write(_earlier('w1'));
      await epoch.bump();
      server.resendAnswer = const OutboxDenied();
      final box = outbox();
      await box.settle();
      expect(box.entries.single.status, OutboxStatus.rejected);

      storage = MemoryOutboxStorage();
      server = _FakeServer()..resendAnswer = const OutboxUnreachable();
      await storage.write(_earlier('w2'));
      final second = outbox();
      await second.settle();
      expect(second.entries.single.status, OutboxStatus.pending);
      expect(second.entries.single.cacheEpoch, 1);
      expect(second.liveWriteIds, isEmpty);
      await second.settle();
      expect(server.read, ['w2']);
      expect(second.entries.single.status, OutboxStatus.confirmed);
    });

    test('a batch whose commit runs in this process is left to it', () async {
      final box = outbox();
      await box.record('h1', 'u1', _batch('w1'));
      await box.settle();
      expect(server.waits, 0);
      expect(server.read, isEmpty);

      await box.committed('w1', CommitOutcome.failed);
      await box.settle();
      expect(server.read, ['w1']);
      expect(box.entries.single.status, OutboxStatus.confirmed);
    });

    test(
      'the lock held elsewhere (another tab): the round is skipped',
      () async {
        await storage.write(_earlier('w1'));
        final box = outbox(lock: _BusyLock());
        await box.settle();
        expect(server.waits, 0);
        expect(server.read, isEmpty);
        expect(await box.watchCount().first, 1);
      },
    );

    test('one round at a time in this process', () async {
      await storage.write(_earlier('w1'));
      server.holdRead = Completer<void>();
      final box = outbox(lock: InProcessDeviceLock());
      final first = box.settle();
      await pumpEventQueue();
      await box.settle();
      expect(server.waits, 1);
      server.holdRead!.complete();
      await first;
      expect(box.current.total, 0);
    });

    test('offline, or the SDK still sending after 30 seconds: the round is '
        'skipped', () async {
      await storage.write(_earlier('w1'));
      final offline = outbox(online: false);
      await offline.settle();
      expect(server.waits, 0);
      expect(offline.current.total, 1);

      server.drained = false;
      final slow = outbox();
      await slow.settle();
      expect(server.waits, 1);
      expect(server.read, isEmpty);
      expect(slow.current.total, 1);
    });

    test('with nothing to check it waits for nothing', () async {
      final box = outbox();
      await box.settle();
      expect(server.waits, 0);
    });

    test('a batch dropped during the round is not brought back', () async {
      await storage.write(_earlier('w1'));
      server.holdRead = Completer<void>();
      final box = outbox();
      final round = box.settle();
      await pumpEventQueue();
      await box.discard('h1');
      server.holdRead!.complete();
      await round;
      expect(box.entries, isEmpty);
      expect(await storage.readAll(), isEmpty);
    });
  });

  group('discard and clear', () {
    test('discard drops the pending and rejected batches of one household, '
        'keeps its receipts and the other households', () async {
      await storage.write(_earlier('p1'));
      await storage.write(_earlier('r1').reject(_t0));
      await storage.write(_earlier('c1').confirm(_t0, const []));
      await storage.write(_earlier('p2', householdId: 'h2'));

      final box = outbox();
      await box.discard('h1');

      expect(box.entries.map((e) => e.writeId).toSet(), {'c1', 'p2'});
      expect((await storage.readAll()).map((e) => e.writeId).toSet(), {
        'c1',
        'p2',
      });
      expect(box.current.byHousehold, {'h2': 1});
    });

    test('clear forgets everything, kept batches included', () async {
      await storage.write(_earlier('p1'));
      await storage.write(_earlier('c1').confirm(_t0, const []));
      final box = outbox();
      await box.record('h1', 'u1', _batch('w1'));
      await box.clear();

      expect(box.entries, isEmpty);
      expect(box.liveWriteIds, isEmpty);
      expect(await storage.readAll(), isEmpty);
      expect(await box.watchCount().first, 0);
    });
  });
}
