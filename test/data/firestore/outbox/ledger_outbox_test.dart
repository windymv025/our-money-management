import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/data/firestore/outbox/cache_epoch.dart';
import 'package:our_money/data/firestore/outbox/ledger_outbox.dart';
import 'package:our_money/data/firestore/outbox/outbox_entry.dart';
import 'package:our_money/data/firestore/outbox/outbox_storage.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_outbox_server.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/sync/background_tasks.dart';
import 'package:our_money/domain/sync/pending_changes_repository.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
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

  /// The facts of each refused batch by `writeId`; none: unreachable.
  final Map<String, RejectionFacts> facts = {};
  final List<String> factsRead = [];

  /// The server time [serverNow] answers; `null`: unreachable.
  DateTime? serverTimeNow;
  int clockReads = 0;

  /// What [writeRejectedVersion] answers.
  bool versionWritten = true;
  final List<List<PlannedWrite>> versions = [];

  @override
  Future<RejectionFacts?> readRejectionFacts(OutboxEntry entry) async {
    factsRead.add(entry.writeId);
    return facts[entry.writeId];
  }

  @override
  Future<DateTime?> serverNow(String uid) async {
    clockReads++;
    return serverTimeNow;
  }

  @override
  Future<bool> writeRejectedVersion(
    OutboxEntry entry,
    List<PlannedWrite> writes,
  ) async {
    versions.add(writes);
    return versionWritten;
  }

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
      // The round a refusal starts must not settle w3 here.
      server.drained = false;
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

  group('unsyncedTransactionsOf (Story 5.1)', () {
    /// An entry of batch [writeId] creating [transaction] in [householdId],
    /// made at [editedAt], as [LedgerWritePlanner] plans it.
    OutboxEntry created(
      String writeId,
      Transaction transaction, {
      String householdId = 'h1',
      DateTime? editedAt,
    }) {
      final planner = LedgerWritePlanner(
        householdId: householdId,
        uid: 'u1',
        membershipId: 'm1',
        accountLookup: account,
        clock: () => editedAt ?? _t0,
        newWriteId: () => writeId,
      );
      final batch = switch (planner.plan([
        LedgerOperation(TransactionChange.create(transaction)),
      ])) {
        Ok(:final value) => value.single,
        Err(:final error) => fail('$error'),
      };
      return OutboxEntry.fromPlanned(
        batch,
        householdId: householdId,
        uid: 'u1',
        cacheEpoch: 0,
      );
    }

    test(
      'returns the transactions of the pending and refused batches of '
      'one household, oldest batch first, a pf: side as PrivateFundOf',
      () async {
        await storage.write(
          created(
            'w2',
            expense('t2', amount: vnd(2000)),
            editedAt: _t0.add(const Duration(minutes: 2)),
          ),
        );
        await storage.write(
          created(
            'w1',
            transfer(
              't1',
              amount: vnd(1000),
              to: const AccountRef.privateFundOf('m2'),
            ),
          ).reject(_t0),
        );
        await storage.write(
          created(
            'w3',
            expense('t3', amount: vnd(3000)),
          ).confirm(_t0, const []),
        );
        await storage.write(
          created('w4', expense('t4', amount: vnd(4000)), householdId: 'h2'),
        );
        final box = outbox();

        final transactions = await box.unsyncedTransactionsOf('h1');

        expect([for (final t in transactions) t.id], ['t1', 't2']);
        expect(
          (transactions.first as Transfer).to,
          const AccountRef.privateFundOf('m2'),
        );
        expect(transactions.last.amount, vnd(2000));
        // Exporting drops nothing.
        expect(box.current.of('h1'), 1);
        expect(box.currentIssues.rejected, hasLength(1));
      },
    );

    test('is empty for a household with nothing unsynced', () async {
      final box = outbox();
      await box.record('h1', 'u1', _batch('w1'));

      expect(await box.unsyncedTransactionsOf('h2'), isEmpty);
      // An account change has no transaction.
      expect(await box.unsyncedTransactionsOf('h1'), isEmpty);
    });
  });

  group('refused batches (Story 3.12)', () {
    /// A refused update of expense t1 (note "mine") in household h1, made
    /// at [editedAt], as [LedgerWritePlanner] plans it.
    PlannedBatch refusedBatch(String writeId, {DateTime? editedAt}) {
      final planner = LedgerWritePlanner(
        householdId: 'h1',
        uid: 'u1',
        membershipId: 'm1',
        accountLookup: account,
        clock: () => editedAt ?? _t0,
        newWriteId: () => writeId,
      );
      final stored = expense('t1', amount: vnd(5000));
      return switch (planner.plan([
        LedgerOperation(
          TransactionChange.update(
            before: stored,
            after: stored.copyWith(note: 'mine'),
          ),
        ),
      ])) {
        Ok(:final value) => value.single,
        Err(:final error) => fail('$error'),
      };
    }

    OutboxEntry refusedEdit(String writeId, {DateTime? editedAt}) =>
        OutboxEntry.fromPlanned(
          refusedBatch(writeId, editedAt: editedAt),
          householdId: 'h1',
          uid: 'u1',
          cacheEpoch: 0,
        ).reject(_t0.add(const Duration(seconds: 1)));

    RejectionFacts facts({
      bool canWrite = true,
      Duration ahead = Duration.zero,
      DateTime? serverEditedAt,
    }) => RejectionFacts(
      canWrite: canWrite,
      minWriteSchema: 1,
      batchSchema: 1,
      targetDeleted: false,
      batchEditedAt: _t0,
      serverNow: _t0.subtract(ahead),
      serverEditedAt: serverEditedAt,
      isUpdate: true,
    );

    OutboxEntry? entry(LedgerOutbox box, String id) {
      for (final e in box.entries) {
        if (e.writeId == id) return e;
      }
      return null;
    }

    test('settling tells why: the reason and the clock lead are kept; '
        'unreachable leaves it unknown', () async {
      await storage.write(refusedEdit('w1'));
      await storage.write(
        refusedEdit('w2', editedAt: _t0.add(const Duration(minutes: 1))),
      );
      server.facts['w1'] = facts(canWrite: false);
      now = _t0.add(const Duration(seconds: 30));
      final box = outbox();
      await box.settle();

      expect(entry(box, 'w1')!.reason, RejectReason.lostPermission);
      expect(entry(box, 'w1')!.clockOffset, const Duration(seconds: 30));
      // No facts for w2: the round stops, the reason stays unknown.
      expect(entry(box, 'w2')!.reason, isNull);
      final stored = await storage.readAll();
      expect(
        stored.singleWhere((e) => e.writeId == 'w1').reason,
        RejectReason.lostPermission,
      );
      final issues = await box.watchIssues().first;
      expect(issues.rejected.map((c) => c.reason).toSet(), {
        RejectReason.lostPermission,
        null,
      });
    });

    test('offline: nothing is read', () async {
      await storage.write(refusedEdit('w1'));
      server.facts['w1'] = facts();
      final box = outbox(online: false);
      await box.settle();
      expect(server.factsRead, isEmpty);
      expect(entry(box, 'w1')!.reason, isNull);
    });

    test('a refusal in the session starts a round that tells why', () async {
      final box = outbox();
      await box.record('h1', 'u1', refusedBatch('w1'));
      server.facts['w1'] = facts(serverEditedAt: _t0);
      await box.committed('w1', CommitOutcome.refused);
      await pumpEventQueue();
      expect(entry(box, 'w1')!.reason, RejectReason.olderEdit);
      expect(entry(box, 'w1')!.rejectedVersionWritten, isTrue);
    });

    test('an older edit: its version is written once; a failure is tried '
        'again next round; seen and written, it is dropped', () async {
      await storage.write(refusedEdit('w1'));
      server
        ..facts['w1'] = facts(
          serverEditedAt: _t0.add(const Duration(seconds: 1)),
        )
        ..versionWritten = false;
      final box = outbox();
      await box.settle();
      expect(entry(box, 'w1')!.reason, RejectReason.olderEdit);
      expect(entry(box, 'w1')!.rejectedVersionWritten, isFalse);
      expect(server.versions, hasLength(1));
      expect(
        server.versions.single.single.path,
        'households/h1/history/${companionId('t1', 'rejected:w1')}',
      );

      await box.markSeen('h1', 't1');
      expect(entry(box, 'w1')!.seenAt, isNotNull);

      server.versionWritten = true;
      await box.settle();
      expect(server.versions, hasLength(2));
      expect(entry(box, 'w1'), isNull);
      expect(await storage.readAll(), isEmpty);
      // Nothing left to do: no more writes.
      await box.settle();
      expect(server.versions, hasLength(2));
    });

    test('an older edit written and not seen stays until seen', () async {
      await storage.write(refusedEdit('w1'));
      server.facts['w1'] = facts(serverEditedAt: _t0);
      final box = outbox();
      await box.settle();
      expect(entry(box, 'w1')!.rejectedVersionWritten, isTrue);
      expect(box.currentIssues.rejected.single.rejectedVersionWritten, isTrue);

      await box.markSeen('h1', 'other');
      expect(entry(box, 'w1'), isNotNull);
      await box.markSeen('h2', 't1');
      expect(entry(box, 'w1'), isNotNull);
      await box.markSeen('h1', 't1');
      expect(entry(box, 'w1'), isNull);
    });

    test('a fast clock: kept while the clock is fast, then sent again as a '
        'new batch with the real time; the old one is gone', () async {
      await storage.write(refusedEdit('w1'));
      // The device runs 10 minutes ahead of the server.
      server
        ..facts['w1'] = facts(ahead: const Duration(minutes: 10))
        ..serverTimeNow = _t0.subtract(const Duration(minutes: 10));
      var ids = 0;
      final box = LedgerOutbox(
        storage: storage,
        epoch: epoch,
        server: server,
        clock: () => now,
        newWriteId: () => 'new-${ids++}',
      );
      addTearDown(box.close);
      await box.settle();
      expect(entry(box, 'w1')!.reason, RejectReason.clockSkew);
      expect(entry(box, 'w1')!.clockOffset, const Duration(minutes: 10));
      expect(server.resent, isEmpty);

      // Still 5 minutes fast: kept.
      server.serverTimeNow = _t0.subtract(const Duration(minutes: 5));
      await box.settle();
      expect(server.resent, isEmpty);
      expect(entry(box, 'w1'), isNotNull);

      // 4 minutes: sent again.
      server
        ..serverTimeNow = _t0.subtract(const Duration(minutes: 4))
        ..resendAnswer = const OutboxFound([]);
      await box.settle();
      expect(server.resent, hasLength(1));
      final sent = server.resent.single;
      expect(sent.writeId, 'new-0');
      expect(sent.editedAt, _t0.subtract(const Duration(minutes: 10)));
      expect(sent.writes.first.data[LedgerFields.writeId], 'new-0');
      expect(entry(box, 'w1'), isNull);
      expect(entry(box, 'new-0')!.status, OutboxStatus.confirmed);
      expect((await storage.readAll()).map((e) => e.writeId), ['new-0']);
    });

    test(
      'a fast clock sent again and refused again is told why again',
      () async {
        await storage.write(refusedEdit('w1'));
        server
          ..facts['w1'] = facts(ahead: const Duration(minutes: 10))
          ..serverTimeNow = _t0
          ..resendAnswer = const OutboxDenied()
          ..facts['new'] = facts(
            serverEditedAt: _t0.add(const Duration(hours: 1)),
          );
        final box = LedgerOutbox(
          storage: storage,
          epoch: epoch,
          server: server,
          clock: () => now,
          newWriteId: () => 'new',
        );
        addTearDown(box.close);
        await box.settle();

        expect(entry(box, 'w1'), isNull);
        expect(entry(box, 'new')!.status, OutboxStatus.rejected);
        expect(entry(box, 'new')!.reason, RejectReason.olderEdit);
      },
    );

    test('a clock set right before telling why: still a fast clock, the '
        'lead from the batch, sent again with the real time', () async {
      // Edited at real time _t0 by a clock 10 minutes fast, refused a
      // second later; the clock was set right just before the device could
      // tell why (device = server = _t0 + 1 s).
      final editedAt = _t0.add(const Duration(minutes: 10));
      await storage.write(
        OutboxEntry.fromPlanned(
          refusedBatch('w1', editedAt: editedAt),
          householdId: 'h1',
          uid: 'u1',
          cacheEpoch: 0,
        ).reject(editedAt.add(const Duration(seconds: 1))),
      );
      now = _t0.add(const Duration(seconds: 1));
      server
        ..facts['w1'] = RejectionFacts(
          canWrite: true,
          minWriteSchema: 1,
          batchSchema: 1,
          targetDeleted: false,
          batchEditedAt: editedAt,
          serverNow: now,
          isUpdate: true,
        )
        ..serverTimeNow = now
        ..resendAnswer = const OutboxFound([]);
      final box = LedgerOutbox(
        storage: storage,
        epoch: epoch,
        server: server,
        clock: () => now,
        newWriteId: () => 'new',
      );
      addTearDown(box.close);
      await box.settle();

      expect(server.resent, hasLength(1));
      final sent = server.resent.single;
      // The real time of the edit, give or take the second until refused.
      expect(
        sent.editedAt.difference(_t0).abs(),
        lessThanOrEqualTo(const Duration(seconds: 1)),
      );
      expect(entry(box, 'new')!.status, OutboxStatus.confirmed);
    });

    test('told why an hour after a refusal in the session, the clock still '
        '10 minutes fast: a fast clock', () async {
      final editedAt = _t0.add(const Duration(minutes: 10));
      await storage.write(
        OutboxEntry.fromPlanned(
          refusedBatch('w1', editedAt: editedAt),
          householdId: 'h1',
          uid: 'u1',
          cacheEpoch: 0,
        ).reject(editedAt.add(const Duration(seconds: 1))),
      );
      // An hour later on both clocks, the device still 10 minutes ahead.
      now = editedAt.add(const Duration(hours: 1, seconds: 1));
      final serverNow = now.subtract(const Duration(minutes: 10));
      server
        ..facts['w1'] = RejectionFacts(
          canWrite: true,
          minWriteSchema: 1,
          batchSchema: 1,
          targetDeleted: false,
          batchEditedAt: editedAt,
          serverNow: serverNow,
          isUpdate: true,
        )
        ..serverTimeNow = serverNow;
      final box = outbox();
      await box.settle();

      final kept = entry(box, 'w1')!;
      expect(kept.reason, RejectReason.clockSkew);
      expect(kept.clockOffset, const Duration(minutes: 10));
      expect(server.resent, isEmpty);
    });

    test('rejectionFactsOf: an update of an account has no history, so it is '
        'not an older edit', () {
      final planner = LedgerWritePlanner(
        householdId: 'h1',
        uid: 'u1',
        membershipId: 'm1',
        accountLookup: account,
        clock: () => _t0,
        newWriteId: () => 'w1',
      );
      final stored = account('A');
      final batch = switch (planner.plan([
        LedgerOperation(
          AccountChange.update(
            before: stored,
            after: stored.copyWith(name: 'New'),
          ),
        ),
      ])) {
        Ok(:final value) => value.single,
        Err(:final error) => fail('$error'),
      };
      final refused = OutboxEntry.fromPlanned(
        batch,
        householdId: 'h1',
        uid: 'u1',
        cacheEpoch: 0,
      ).reject(_t0);
      final facts = rejectionFactsOf(
        refused,
        canWrite: true,
        minWriteSchema: 1,
        targets: {
          'households/h1/accounts/A': {
            LedgerFields.editedAt: _t0.add(const Duration(minutes: 1)),
          },
        },
        serverNow: _t0,
      );
      expect(facts.isUpdate, isFalse);
      expect(facts.serverEditedAt, isNull);
      expect(classifyRejection(facts), RejectReason.unknown);
    });

    test('a refused move (Story 6.5) reads as an edit of its transaction: '
        'from the document it moves out of, never the tombstone; its '
        'transaction is the one of its new zone; the history cannot keep '
        'it', () {
      final planner = LedgerWritePlanner(
        householdId: 'h1',
        uid: 'u1',
        membershipId: 'm1',
        accountLookup: (id) => id == 'F'
            ? account(
                'F',
                type: AccountType.fund,
                visibility: const AccountVisibility.private('m1'),
              )
            : account(id),
        clock: () => _t0,
        newWriteId: () => 'w1',
      );
      final shared = expense('t1', amount: vnd(5), account: owned('A'));
      final batch = switch (planner.plan([
        LedgerOperation(
          TransactionChange.move(
            before: shared,
            after: (shared as Expense).copyWith(account: owned('F')),
            overTombstone: false,
          ),
        ),
      ])) {
        Ok(:final value) => value.single,
        Err(:final error) => fail('$error'),
      };
      final refused = OutboxEntry.fromPlanned(
        batch,
        householdId: 'h1',
        uid: 'u1',
        cacheEpoch: 0,
      ).reject(_t0);
      const from = 'households/h1/transactions/t1';
      const to = 'households/h1/private/m1/transactions/t1';
      expect(refused.marks.single.path, to);
      expect(movedOutPathOf(refused, 't1'), from);
      expect(rejectionTargetPaths(refused), [to, from]);
      expect(refused.historyKeepsEveryTransaction, isFalse);
      expect(
        transactionsOf(refused).single,
        isA<Expense>().having((tx) => tx.account, 'account', owned('F')),
      );

      // Another member edited it later in the shared book: an older edit.
      final older = rejectionFactsOf(
        refused,
        canWrite: true,
        minWriteSchema: 1,
        targets: {
          to: null,
          from: {LedgerFields.editedAt: _t0.add(const Duration(minutes: 1))},
        },
        serverNow: _t0.add(const Duration(minutes: 2)),
      );
      expect(older.isUpdate, isTrue);
      expect(classifyRejection(older), RejectReason.olderEdit);

      // Deleted meanwhile: deleted.
      final deleted = rejectionFactsOf(
        refused,
        canWrite: true,
        minWriteSchema: 1,
        targets: {
          to: null,
          from: {LedgerFields.deletedAt: _t0},
        },
        serverNow: _t0,
      );
      expect(classifyRejection(deleted), RejectReason.deleted);
    });

    test('MemoryOutboxServer reads a refused move from the document it moves '
        'out of: edited later there, an older edit; deleted there, '
        'deleted', () async {
      final planner = LedgerWritePlanner(
        householdId: 'h1',
        uid: 'u1',
        membershipId: 'm1',
        accountLookup: (id) => id == 'F'
            ? account(
                'F',
                type: AccountType.fund,
                visibility: const AccountVisibility.private('m1'),
              )
            : account(id),
        clock: () => _t0,
        newWriteId: () => 'w1',
      );
      final shared = expense('t1', amount: vnd(5), account: owned('A'));
      final batch = switch (planner.plan([
        LedgerOperation(
          TransactionChange.move(
            before: shared,
            after: (shared as Expense).copyWith(account: owned('F')),
            overTombstone: false,
          ),
        ),
      ])) {
        Ok(:final value) => value.single,
        Err(:final error) => fail('$error'),
      };
      final refused = OutboxEntry.fromPlanned(
        batch,
        householdId: 'h1',
        uid: 'u1',
        cacheEpoch: 0,
      ).reject(_t0);
      const from = 'households/h1/transactions/t1';
      final memory =
          MemoryLedgerServer(clock: () => _t0.add(const Duration(minutes: 2)))
            ..patch(from, {
              LedgerFields.editedAt: _t0.add(const Duration(minutes: 1)),
            });
      final server = MemoryOutboxServer(memory);

      final older = await server.readRejectionFacts(refused);
      expect(older!.isUpdate, isTrue);
      expect(classifyRejection(older), RejectReason.olderEdit);

      memory.patch(from, {LedgerFields.deletedAt: _t0});
      final deleted = await server.readRejectionFacts(refused);
      expect(classifyRejection(deleted!), RejectReason.deleted);
    });

    test('rejectionFactsOf: a restore of a deleted document is not '
        '"deleted"; 10 minutes ahead it is a fast clock', () {
      final planner = LedgerWritePlanner(
        householdId: 'h1',
        uid: 'u1',
        membershipId: 'm1',
        accountLookup: account,
        clock: () => _t0.add(const Duration(minutes: 10)),
        newWriteId: () => 'w1',
      );
      final deleted = expense('t1', amount: vnd(5), deletedAt: _t0);
      final batch = switch (planner.plan([
        LedgerOperation(TransactionChange.restore(deleted)),
      ])) {
        Ok(:final value) => value.single,
        Err(:final error) => fail('$error'),
      };
      final refused = OutboxEntry.fromPlanned(
        batch,
        householdId: 'h1',
        uid: 'u1',
        cacheEpoch: 0,
      ).reject(_t0);
      final facts = rejectionFactsOf(
        refused,
        canWrite: true,
        minWriteSchema: 1,
        targets: {
          'households/h1/transactions/t1': {LedgerFields.deletedAt: _t0},
        },
        serverNow: _t0,
      );
      expect(facts.targetDeleted, isFalse);
      expect(classifyRejection(facts), RejectReason.clockSkew);
    });

    test('an edit the server took, then overwritten by another member who '
        'edited before it reached the server: overwritten', () async {
      var deviceNow = _t0.subtract(const Duration(minutes: 1));
      final memory = MemoryLedgerServer(
        clock: () => _t0.add(const Duration(seconds: 1)),
      );
      final box = LedgerOutbox(
        storage: storage,
        epoch: epoch,
        server: MemoryOutboxServer(memory),
        clock: () => deviceNow,
      );
      addTearDown(box.close);
      final writer = MemoryLedgerWriter(
        server: memory,
        householdId: 'h1',
        uid: 'u1',
        membershipId: 'm1',
        accountLookup: account,
        outbox: box,
        clock: () => deviceNow,
      );
      Future<Transaction> write(LedgerChange change) async {
        final batch = switch (await writer.write([LedgerOperation(change)])) {
          Ok(:final value) => value.single,
          Err(:final error) => fail('$error'),
        };
        await batch.confirmed;
        await pumpEventQueue();
        return (batch.changes.single as TransactionChange).after;
      }

      final created = await write(
        TransactionChange.create(expense('t1', amount: vnd(5))),
      );
      deviceNow = _t0;
      final mine = await write(
        TransactionChange.update(
          before: created,
          after: created.copyWith(note: 'mine'),
        ),
      );
      final receipt = box.currentIssues.receipts.lastWhere(
        (r) => r.documentId == 't1' && r.editedAt == _t0,
      );
      expect(receipt.serverUpdatedAt, isNotNull);

      // Lan edited at _t0 + 0.5 s, before mine reached the server.
      final lans = mine.copyWith(
        note: 'Lan',
        updatedBy: 'u2',
        editedAt: _t0.add(const Duration(milliseconds: 500)),
      );
      final review = syncReview(
        box.currentIssues.of('h1'),
        LedgerSnapshot(accounts: [account('A')], transactions: [lans]),
        'u1',
      );
      expect(review.overwrittenIds, ['t1']);
      expect(review.overwrittenEdits, {'t1': _t0});
    });

    test('a refused create: its transaction, nothing else', () {
      final planner = LedgerWritePlanner(
        householdId: 'h1',
        uid: 'u1',
        membershipId: 'm1',
        accountLookup: account,
        clock: () => _t0,
        newWriteId: () => 'w1',
      );
      final batch = switch (planner.plan([
        LedgerOperation(
          TransactionChange.create(expense('t1', amount: vnd(7), note: 'n')),
        ),
      ])) {
        Ok(:final value) => value.single,
        Err(:final error) => fail('$error'),
      };
      final change = rejectedChangeOf(
        OutboxEntry.fromPlanned(
          batch,
          householdId: 'h1',
          uid: 'u1',
          cacheEpoch: 0,
        ).reject(_t0),
      );
      expect(change.transactions.single.id, 't1');
      expect(change.transactions.single.amount, vnd(7));
      expect(change.transactions.single.note, 'n');
      expect(change.otherCount, 0);
      expect(change.documentIds, ['t1']);
    });

    test('markAnnounced, drop, and what a refused batch shows', () async {
      await storage.write(refusedEdit('w1'));
      await storage.write(
        _earlier('c1').confirm(_t0, [
          OutboxReceipt(
            path: 'households/h1/transactions/t9',
            editedAt: _t0,
            serverUpdatedAt: _t0.add(const Duration(seconds: 2)),
          ),
        ]),
      );
      final box = outbox();
      final first = await box.watchIssues().first;
      final change = first.rejected.single;
      expect(change.documentIds, ['t1']);
      expect(change.transactions.single.note, 'mine');
      expect(change.transactions.single.id, 't1');
      expect(change.changeCount, 1);
      expect(change.otherCount, 0);
      expect(change.reason, isNull);
      expect(first.receipts.single.documentId, 't9');
      expect(first.receipts.single.announced, isFalse);

      await box.markAnnounced('h1', {'w1', 't9'});
      expect(box.currentIssues.rejected.single.announced, isTrue);
      expect(box.currentIssues.receipts.single.announced, isTrue);

      await box.markSeen('h1', 't9');
      expect(box.currentIssues.receipts.single.seen, isTrue);

      await box.drop('h2', 'w1');
      expect(box.currentIssues.rejected, hasLength(1));
      await box.drop('h1', 'c1');
      expect(entry(box, 'c1'), isNotNull, reason: 'only refused batches');
      await box.drop('h1', 'w1');
      expect(box.currentIssues.rejected, isEmpty);
      expect((await storage.readAll()).map((e) => e.writeId), ['c1']);
    });
  });
}
