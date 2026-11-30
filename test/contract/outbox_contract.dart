import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/outbox/ledger_outbox.dart';
import 'package:our_money/data/firestore/outbox/outbox_entry.dart';
import 'package:our_money/data/firestore/outbox/outbox_storage.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/sync/pending_changes_repository.dart';

import '../support/ledger_fixtures.dart';

/// One backend under the outbox contract (AD-14, AD-20): a fresh household
/// whose owner is [uid], the app's writer ([OptimisticLedgerWriter] on the
/// backend's writer, which keeps its batches in [outbox]), and a way to
/// reach the server, to close the app and to lose the cache.
abstract interface class OutboxHarness {
  /// The uid of the signed-in user.
  String get uid;

  /// The household of the case.
  String get householdId;

  /// The outbox of the app now open.
  LedgerOutbox get outbox;

  /// Where every outbox of the case keeps its batches: it outlives
  /// [reopen].
  OutboxStorage get storage;

  /// The store of the app now open.
  LedgerStore get store;

  /// The writer of the app now open.
  LedgerWriter get writer;

  /// Cuts the device off the server.
  Future<void> goOffline();

  /// Connects the device to the server again.
  Future<void> goOnline();

  /// Closes the app (its outbox and store, without waiting for any
  /// commit), then opens it again: a new outbox and store on the same
  /// [storage]. The SDK's queue of pending writes, in the cache, stays.
  Future<void> reopen();

  /// Loses the cache with the SDK's queue of pending writes, and moves the
  /// cache epoch on, as clearing it does. Call it offline, then [reopen].
  Future<void> loseCache();

  /// Merges [fields] into the server document at [path] (relative to the
  /// household), skipping every check, with the server time, as another
  /// device would.
  Future<void> serverWrite(String path, Map<String, Object?> fields);

  /// The document at [path] (relative to the household) as the server has
  /// it; `null` when there is none.
  Future<Map<String, Object?>?> serverDoc(String path);

  /// The IDs of every server document of [collection] (relative to the
  /// household).
  Future<List<String>> serverIds(String collection);

  /// Sets the device clock of the writer.
  void setClock(DateTime now);

  /// Closes everything and leaves the backend online.
  Future<void> dispose();
}

/// Makes a fresh harness.
typedef OutboxHarnessFactory = Future<OutboxHarness> Function();

/// Defines one test of the contract; `test` on `memory/`, `testWidgets` on
/// the Emulator.
typedef OutboxContractTest = void Function(
  String description,
  Future<void> Function() body,
);

void _defaultTest(String description, Future<void> Function() body) =>
    test(description, body);

/// The outbox contract: the rows of the I/O matrix of Story 3.3b from
/// "Ghi online" to "Bị từ chối trong phiên". Each case gets a fresh harness
/// from [create].
void outboxContract(
  OutboxHarnessFactory create, {
  OutboxContractTest define = _defaultTest,
}) {
  group('Outbox contract', () {
    define('online: kept as pending, then confirmed; the count goes 1 then '
        '0', () async {
      final h = await create();
      addTearDown(h.dispose);
      final counts = <int>[];
      final watching = h.outbox.watchCount().listen(counts.add);
      addTearDown(watching.cancel);
      await _waitForTotal(h.outbox, 0);

      final batch = await _write(h, AccountChange.create(account('A')));
      expect(await batch.confirmed, const Ok<void, Failure>(null));
      await _waitForTotal(h.outbox, 0);
      await _eventually(
        () async =>
            _entry(h.outbox, batch.writeId)?.status == OutboxStatus.confirmed,
      );

      expect(counts, [0, 1, 0]);
      final entry = _entry(h.outbox, batch.writeId)!;
      expect(entry.householdId, h.householdId);
      expect(entry.receipts.single.editedAt, batch.editedAt);
      expect(entry.receipts.single.serverUpdatedAt, isNotNull);
      expect(entry.confirmedAt, isNotNull);
      // Kept on the device as a receipt.
      final stored = await h.storage.readAll();
      expect(
        stored.singleWhere((e) => e.writeId == batch.writeId).status,
        OutboxStatus.confirmed,
      );
    });

    define('offline: two batches wait, kept by household with their '
        'write_id, and outlive a new outbox on the same storage', () async {
      final h = await create();
      addTearDown(h.dispose);
      await h.goOffline();
      final start = DateTime.now().toUtc();
      h.setClock(start);
      final accountBatch = await _write(h, AccountChange.create(account('A')));
      h.setClock(start.add(const Duration(seconds: 2)));
      final incomeId = newId();
      final incomeBatch = await _write(
        h,
        TransactionChange.create(
          income(incomeId, amount: vnd(250000), createdBy: h.uid),
        ),
      );

      final changes = await _waitForTotal(h.outbox, 2);
      expect(changes.of(h.householdId), 2);
      expect(changes.oldestPendingAt, accountBatch.editedAt);

      final stored = await h.storage.readAll();
      expect(stored.map((e) => e.writeId).toSet(), {
        accountBatch.writeId,
        incomeBatch.writeId,
      });
      for (final entry in stored) {
        expect(entry.status, OutboxStatus.pending);
        expect(entry.householdId, h.householdId);
        for (final write in entry.writes) {
          expect(write.data[LedgerFields.writeId], entry.writeId);
        }
      }

      await h.reopen();
      final again = await _waitForTotal(h.outbox, 2);
      expect(again.oldestPendingAt, accountBatch.editedAt);
      // Offline, settling changes nothing.
      await h.outbox.settle();
      expect(h.outbox.current.total, 2);
      await h.goOnline();
    });

    define('closed midway and opened again with the cache: the SDK sends, '
        'settling confirms; one document per ID, no extra history entry, '
        'nothing refused', () async {
      final h = await create();
      addTearDown(h.dispose);
      await _addSynced(h, AccountChange.create(account('A')));
      final expenseId = newId();
      final created = await _addSynced(
        h,
        TransactionChange.create(
          expense(expenseId, amount: vnd(50000), createdBy: h.uid),
        ),
      );
      final stored = (created.changes.single as TransactionChange).after;

      await h.goOffline();
      h.setClock(DateTime.now().toUtc().add(const Duration(seconds: 1)));
      final update = await _write(
        h,
        TransactionChange.update(
          before: stored,
          after: stored.copyWith(note: 'edited offline'),
        ),
      );
      final incomeId = newId();
      final create2 = await _write(
        h,
        TransactionChange.create(
          income(incomeId, amount: vnd(10000), createdBy: h.uid),
        ),
      );
      await _waitForTotal(h.outbox, 2);

      await h.reopen();
      await _waitForTotal(h.outbox, 2);
      await h.outbox.settle();
      expect(h.outbox.current.total, 2, reason: 'offline: still waiting');

      await h.goOnline();
      await h.outbox.settle();
      final after = await _waitForTotal(h.outbox, 0);
      expect(after.total, 0);
      for (final writeId in [update.writeId, create2.writeId]) {
        expect(_entry(h.outbox, writeId)?.status, OutboxStatus.confirmed);
      }
      expect(
        h.outbox.entries.where((e) => e.status == OutboxStatus.rejected),
        isEmpty,
      );
      expect(
        (await h.serverIds('transactions'))..sort(),
        [expenseId, incomeId]..sort(),
      );
      expect(await h.serverIds('history'), [
        companionId(expenseId, 'history:${update.writeId}'),
      ]);
      expect(
        (await h.serverDoc('transactions/$expenseId'))?['write_id'],
        update.writeId,
      );
      expect(
        (await h.serverDoc('transactions/$incomeId'))?['write_id'],
        create2.writeId,
      );
    });

    define('a delete of an earlier session: its deleted_at on the server '
        'confirms it', () async {
      final h = await create();
      addTearDown(h.dispose);
      await _addSynced(h, AccountChange.create(account('A')));
      final id = newId();
      final created = await _addSynced(
        h,
        TransactionChange.create(
          expense(id, amount: vnd(50000), createdBy: h.uid),
        ),
      );
      final stored = (created.changes.single as TransactionChange).after;

      await h.goOffline();
      h.setClock(DateTime.now().toUtc().add(const Duration(seconds: 1)));
      final deleted = await _write(h, TransactionChange.delete(stored));
      await _waitForTotal(h.outbox, 1);

      await h.reopen();
      await h.goOnline();
      await h.outbox.settle();
      await _waitForTotal(h.outbox, 0);

      expect(_entry(h.outbox, deleted.writeId)?.status, OutboxStatus.confirmed);
      final server = await h.serverDoc('transactions/$id');
      expect(server?['deleted_at'], isNotNull);
      expect(server?['write_id'], deleted.writeId);
      expect(await h.serverIds('history'), [
        companionId(id, 'history:${deleted.writeId}'),
      ]);
    });

    define('an update of an earlier session the server took, then edited '
        'by another device: its history entry confirms it', () async {
      final h = await create();
      addTearDown(h.dispose);
      final start = DateTime.now().toUtc();
      h.setClock(start);
      await _addSynced(h, AccountChange.create(account('A')));
      final id = newId();
      final created = await _addSynced(
        h,
        TransactionChange.create(
          expense(id, amount: vnd(50000), createdBy: h.uid),
        ),
      );
      final stored = (created.changes.single as TransactionChange).after;

      await h.goOffline();
      h.setClock(start.add(const Duration(seconds: 1)));
      final update = await _write(
        h,
        TransactionChange.update(
          before: stored,
          after: stored.copyWith(note: 'mine'),
        ),
      );
      await _waitForTotal(h.outbox, 1);

      await h.reopen();
      await h.goOnline();
      // The SDK sends the update, then another device edits it again.
      await _eventually(
        () async =>
            (await h.serverDoc('transactions/$id'))?['write_id'] ==
            update.writeId,
      );
      await h.serverWrite('transactions/$id', _laterEdit(start));
      await h.outbox.settle();
      await _waitForTotal(h.outbox, 0);

      expect(_entry(h.outbox, update.writeId)?.status, OutboxStatus.confirmed);
      expect((await h.serverDoc('transactions/$id'))?['note'], 'server');
      expect(await h.serverIds('history'), [
        companionId(id, 'history:${update.writeId}'),
      ]);
    });

    define('the cache lost: settling sends the batch again as it was, then '
        'confirms it', () async {
      final h = await create();
      addTearDown(h.dispose);
      await _addSynced(h, AccountChange.create(account('A')));
      await h.goOffline();
      final incomeId = newId();
      final batch = await _write(
        h,
        TransactionChange.create(
          income(incomeId, amount: vnd(10000), createdBy: h.uid),
        ),
      );
      await _waitForTotal(h.outbox, 1);

      await h.loseCache();
      await h.reopen();
      await h.goOnline();
      await h.outbox.settle();
      await _waitForTotal(h.outbox, 0);

      expect(_entry(h.outbox, batch.writeId)?.status, OutboxStatus.confirmed);
      final stored = await h.serverDoc('transactions/$incomeId');
      expect(stored?['id'], incomeId);
      expect(stored?['write_id'], batch.writeId);
      expect(stored?['edited_at'], batch.editedAt);
      expect(await h.serverIds('transactions'), [incomeId]);
    });

    define('the cache lost and the batch refused when sent again: '
        'rejected', () async {
      final h = await create();
      addTearDown(h.dispose);
      final start = DateTime.now().toUtc();
      h.setClock(start);
      await _addSynced(h, AccountChange.create(account('A')));
      final id = newId();
      final created = await _addSynced(
        h,
        TransactionChange.create(
          expense(id, amount: vnd(50000), createdBy: h.uid),
        ),
      );
      final stored = (created.changes.single as TransactionChange).after;

      await h.goOffline();
      h.setClock(start.add(const Duration(seconds: 5)));
      final update = await _write(
        h,
        TransactionChange.update(
          before: stored,
          after: stored.copyWith(note: 'mine'),
        ),
      );
      await h.loseCache();
      // Meanwhile another device saved a later edit.
      await h.serverWrite('transactions/$id', _laterEdit(start));

      await h.reopen();
      await h.goOnline();
      await h.outbox.settle();
      await _waitForTotal(h.outbox, 0);

      expect(_entry(h.outbox, update.writeId)?.status, OutboxStatus.rejected);
      expect((await h.serverDoc('transactions/$id'))?['note'], 'server');
    });

    define('refused after opening again (same cache): no trace on the '
        'server, so rejected, never sent again', () async {
      final h = await create();
      addTearDown(h.dispose);
      final start = DateTime.now().toUtc();
      h.setClock(start);
      await _addSynced(h, AccountChange.create(account('A')));
      final id = newId();
      final created = await _addSynced(
        h,
        TransactionChange.create(
          expense(id, amount: vnd(50000), createdBy: h.uid),
        ),
      );
      final stored = (created.changes.single as TransactionChange).after;
      await h.serverWrite('transactions/$id', _laterEdit(start));

      await h.goOffline();
      h.setClock(start.add(const Duration(seconds: 5)));
      final update = await _write(
        h,
        TransactionChange.update(
          before: stored,
          after: stored.copyWith(note: 'mine'),
        ),
      );
      await _waitForTotal(h.outbox, 1);

      await h.reopen();
      await h.goOnline();
      await h.outbox.settle();
      await _waitForTotal(h.outbox, 0);
      expect(_entry(h.outbox, update.writeId)?.status, OutboxStatus.rejected);

      // A later round sends nothing: the server keeps the other edit.
      await h.outbox.settle();
      expect(_entry(h.outbox, update.writeId)?.status, OutboxStatus.rejected);
      final server = await h.serverDoc('transactions/$id');
      expect(server?['note'], 'server');
      expect(server?['write_id'], isNot(update.writeId));
      expect(await h.serverIds('history'), isEmpty);
    });

    define('refused in the session: rejected at once', () async {
      final h = await create();
      addTearDown(h.dispose);
      final start = DateTime.now().toUtc();
      h.setClock(start);
      await _addSynced(h, AccountChange.create(account('A')));
      final id = newId();
      final created = await _addSynced(
        h,
        TransactionChange.create(
          expense(id, amount: vnd(50000), createdBy: h.uid),
        ),
      );
      final stored = (created.changes.single as TransactionChange).after;
      await h.serverWrite('transactions/$id', _laterEdit(start));

      h.setClock(start.add(const Duration(seconds: 5)));
      final refused = await _write(
        h,
        TransactionChange.update(
          before: stored,
          after: stored.copyWith(note: 'mine'),
        ),
      );
      expect(
        await refused.confirmed,
        const Err<void, Failure>(SyncRejectedFailure()),
      );
      await _eventually(
        () async =>
            _entry(h.outbox, refused.writeId)?.status == OutboxStatus.rejected,
      );
      expect(h.outbox.current.total, 0);
      expect(_entry(h.outbox, refused.writeId)?.rejectedAt, isNotNull);
    });
  });
}

/// The fields of an edit another device saved 10 seconds after [start].
Map<String, Object?> _laterEdit(DateTime start) => {
  'note': 'server',
  LedgerFields.editedAt: start.add(const Duration(seconds: 10)),
  LedgerFields.writeId: newId(),
  LedgerFields.writeOp: WriteOp.update.wireName,
  LedgerFields.updatedBy: 'other-device',
};

OutboxEntry? _entry(LedgerOutbox outbox, String writeId) {
  for (final entry in outbox.entries) {
    if (entry.writeId == writeId) return entry;
  }
  return null;
}

/// Writes [change] through the harness's writer; the single batch.
Future<LedgerBatch> _write(OutboxHarness h, LedgerChange change) async =>
    switch (await h.writer.write([LedgerOperation(change)])) {
      Ok(:final value) => value.single,
      Err(:final error) => fail('expected the write to be planned: $error'),
    };

/// Writes [change] and waits until the server took it and the outbox
/// confirmed it.
Future<LedgerBatch> _addSynced(OutboxHarness h, LedgerChange change) async {
  final batch = await _write(h, change);
  expect(await batch.confirmed, const Ok<void, Failure>(null));
  await _eventually(
    () async =>
        _entry(h.outbox, batch.writeId)?.status == OutboxStatus.confirmed,
  );
  return batch;
}

/// The first changes of [outbox] that count [total], waiting at most 10
/// seconds.
Future<PendingChanges> _waitForTotal(LedgerOutbox outbox, int total) => outbox
    .watch()
    .firstWhere((changes) => changes.total == total)
    .timeout(const Duration(seconds: 10));

/// Polls [check] every 50 ms until it is true, for at most 10 seconds.
Future<void> _eventually(Future<bool> Function() check) async {
  final end = DateTime.now().add(const Duration(seconds: 10));
  while (!await check()) {
    if (DateTime.now().isAfter(end)) fail('timed out');
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}
