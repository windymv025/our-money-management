import 'dart:async';

import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/history_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/data/firestore/ledger_writer/transaction_dto.dart';
import 'package:our_money/data/firestore/outbox/cache_epoch.dart';
import 'package:our_money/data/firestore/outbox/outbox_entry.dart';
import 'package:our_money/data/firestore/outbox/outbox_storage.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/sync/background_tasks.dart';
import 'package:our_money/domain/sync/pending_changes_repository.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/services/error_reporter.dart';

/// The device lock name of [LedgerOutbox.settle].
const String outboxSettleLock = 'ourmoney.outbox.settle';

/// What became of one commit of a batch.
enum CommitOutcome {
  /// The server took the batch (a create-only batch whose documents were
  /// all there already counts too, AD-12).
  taken,

  /// The rules refused the batch (`permission-denied`).
  refused,

  /// It failed some other way (`unavailable`, the instance terminated…):
  /// whether the server has it is not known.
  failed,
}

/// What the server shows of one batch ([OutboxServer]).
@immutable
sealed class OutboxCheck {
  const new();
}

/// The server has every mark of the batch, or took it when sent again.
final class OutboxFound extends OutboxCheck {
  /// Creates the result with the [receipts] of the batch.
  const new(this.receipts);

  /// One receipt per mark.
  final List<OutboxReceipt> receipts;
}

/// The server lacks a mark of the batch: it refused it.
final class OutboxMissing extends OutboxCheck {
  /// Creates the result.
  const new();
}

/// The server refused to read a mark, or refused the batch sent again
/// (`permission-denied`).
final class OutboxDenied extends OutboxCheck {
  /// Creates the result.
  const new();
}

/// The server could not be reached, or failed another way: nothing is
/// known.
final class OutboxUnreachable extends OutboxCheck {
  /// Creates the result.
  const new();
}

/// The server side of [LedgerOutbox.settle] (AD-20). No method throws.
///
/// Story 3.12 adds what tells why a batch was refused
/// ([readRejectionFacts], [serverNow]) and the write of a losing version to
/// the edit history ([writeRejectedVersion]).
abstract interface class OutboxServer {
  /// Waits until the SDK has no pending write left; `false` when that took
  /// longer than [timeout] or failed.
  Future<bool> waitForPendingWrites(Duration timeout);

  /// Reads the marks of [entry] from the server (never the cache): a
  /// create's document exists, a delete's document has `deleted_at`, any
  /// other operation has its edit history entry or its document carries
  /// the batch's `write_id`.
  Future<OutboxCheck> readMarks(OutboxEntry entry);

  /// Sends the writes of [entry] again, as they are (same IDs, `write_id`,
  /// `edited_at`, a new server time), and waits for the server:
  /// [OutboxFound] when it took them, [OutboxDenied] when it refused them,
  /// [OutboxUnreachable] for any other failure.
  Future<OutboxCheck> resend(OutboxEntry entry);

  /// The receipts of [entry] once its commit worked, from what is cheap to
  /// read (the Firestore cache); `server_updated_at` is `null` when not
  /// known.
  Future<List<OutboxReceipt>> committedReceipts(OutboxEntry entry);

  /// Reads from the server (never the cache) what tells why it refused
  /// [entry] ([classifyRejection]): the writer's member document
  /// (`households/{hid}/members/{uid}`: `status == active`, role owner or
  /// editor, writes not locked; refused to read → cannot write),
  /// `config/app.min_write_schema` (1 when not set), the document of each
  /// mark, and the server time ([serverNow]). `null` when the server could
  /// not be reached.
  Future<RejectionFacts?> readRejectionFacts(OutboxEntry entry);

  /// The server time now, as the server stamps it for user [uid]; `null`
  /// when it could not be measured.
  Future<DateTime?> serverNow(String uid);

  /// Creates [writes] (the losing versions of [entry],
  /// [OutboxEntry.rejectedVersionWrites]) as one batch; `true` once the
  /// server has them (taken now, or already there), `false` otherwise.
  Future<bool> writeRejectedVersion(
    OutboxEntry entry,
    List<PlannedWrite> writes,
  );
}

/// Whether the member document [data] lets its member write the ledger:
/// `status == active`, role `owner` or `editor`, writes not locked (the
/// rules' `canRecord`).
bool memberCanWrite(Map<String, Object?>? data) =>
    data != null &&
    data['status'] == 'active' &&
    (data['role'] == 'owner' || data['role'] == 'editor') &&
    data['write_locked'] != true;

/// The path of the `move_out` tombstone [entry] writes for the transaction
/// a move mark names ([documentId], AD-22, Story 6.5): the document the
/// transaction moves out of, or `null` when the batch moves no
/// transaction of that ID.
String? movedOutPathOf(OutboxEntry entry, String documentId) {
  for (final write in entry.writes) {
    final segments = write.path.split('/');
    if (segments.length >= 2 &&
        segments[segments.length - 2] == transactionsCollection &&
        segments.last == documentId &&
        write.data[LedgerFields.writeOp] == WriteOp.moveOut.wireName) {
      return write.path;
    }
  }
  return null;
}

/// The documents [rejectionFactsOf] reads for refused [entry]: the
/// document of each mark and, for a move (Story 6.5), the transaction where
/// it was, which the batch would have turned into a tombstone.
List<String> rejectionTargetPaths(OutboxEntry entry) => [
  for (final mark in entry.marks) ...[
    mark.path,
    if (mark.op == WriteOp.moveIn) ?movedOutPathOf(entry, mark.documentId),
  ],
];

/// The facts of refused [entry] from what the server shows: whether the
/// writer [canWrite], [minWriteSchema], the [targets] (the document of
/// each path of [rejectionTargetPaths], `null` when there is none; moments
/// as `DateTime`s) and [serverNow].
///
/// - `batchSchema`: the `schema_version` of the batch's writes;
/// - `targetDeleted`: a document an `update` or `delete` mark changes has
///   `deleted_at`;
/// - `isUpdate`: the batch has an `update` mark with an edit history entry
///   (a transaction): an edit of an account, account group or category
///   has no history to keep a losing version in;
/// - `serverEditedAt`: the latest `edited_at` of the documents of those
///   marks (`null` when none has one).
///
/// A move of a transaction (`move_in` mark, Story 6.5) counts as an edit
/// of it: it is read from the document it moves out of, never from the
/// tombstone or the document the batch writes in the other zone.
RejectionFacts rejectionFactsOf(
  OutboxEntry entry, {
  required bool canWrite,
  required int minWriteSchema,
  required Map<String, Map<String, Object?>?> targets,
  required DateTime serverNow,
}) {
  var batchSchema = ledgerSchemaVersion;
  for (final write in entry.writes) {
    final schema = write.data[LedgerFields.schemaVersion];
    if (schema is int) {
      batchSchema = schema;
      break;
    }
  }
  var deleted = false;
  var isUpdate = false;
  DateTime? serverEditedAt;
  for (final mark in entry.marks) {
    final moves = mark.op == WriteOp.moveIn;
    final changes =
        mark.op == WriteOp.update || mark.op == WriteOp.delete || moves;
    final path = moves ? movedOutPathOf(entry, mark.documentId) : mark.path;
    final data = path == null ? null : targets[path];
    if (changes && data?[LedgerFields.deletedAt] != null) deleted = true;
    if (!(mark.op == WriteOp.update || moves) || mark.historyPath == null) {
      continue;
    }
    isUpdate = true;
    final editedAt = data?[LedgerFields.editedAt];
    if (editedAt is DateTime &&
        (serverEditedAt == null || editedAt.isAfter(serverEditedAt))) {
      serverEditedAt = editedAt.toUtc();
    }
  }
  return RejectionFacts(
    canWrite: canWrite,
    minWriteSchema: minWriteSchema,
    batchSchema: batchSchema,
    targetDeleted: deleted,
    batchEditedAt: entry.editedAt,
    serverNow: serverNow.toUtc(),
    serverEditedAt: serverEditedAt,
    isUpdate: isUpdate,
  );
}

/// The outbox on the device (AD-20): keeps every batch of `LedgerWriter`,
/// by household, outside the Firestore cache, from before its commit until
/// the server took or refused it, and counts what waits
/// ([PendingChangesRepository]). It also keeps the refused batches and the
/// receipts for the user to review ([SyncIssuesRepository], Story 3.12).
///
/// - The writer calls [record] (awaited) before each commit, then
///   [committed] with the outcome: [CommitOutcome.taken] confirms the
///   batch, [CommitOutcome.refused] marks it refused, and
///   [CommitOutcome.failed] leaves it pending for [settle].
/// - [settle] checks the pending batches whose commit is not running in
///   this process: the batches of an earlier session.
/// - A confirmed batch is kept as a receipt for [receiptLife], then
///   dropped when the outbox loads or settles.
/// - Once the pending batches are settled, [settle] works on the refused
///   ones (Story 3.12): it tells why the server refused each one
///   ([classifyRejection]); writes the version of an older edit to the edit
///   history (`rejected_version`, under the ID
///   `companionId(transactionId, 'rejected:{writeId}')`), and drops that
///   batch once the user saw it; and sends again, stamped with the real
///   time of the edit ([OutboxEntry.restamped]), a batch refused for a fast
///   clock once the clock is right (at most [clockSettledLimit] ahead).
///
/// No method throws.
final class LedgerOutbox
    implements PendingChangesRepository, SyncIssuesRepository {
  /// Creates the outbox. [lock] defaults to an [InProcessDeviceLock],
  /// `clock` to the device clock, `isOnline` to always online, `newWriteId`
  /// to a new UUID v7.
  new({
    required this._storage,
    required this._epoch,
    required this._server,
    DeviceLock? lock,
    this._reporter,
    DateTime Function()? clock,
    Future<bool> Function()? isOnline,
    String Function()? newWriteId,
    this.pendingWritesTimeout = const Duration(seconds: 30),
    this.receiptLife = const Duration(days: 30),
  }) : _lock = lock ?? InProcessDeviceLock(),
       _clock = clock ?? DateTime.now,
       _isOnline = isOnline ?? _alwaysOnline,
       _newWriteId = newWriteId ?? newId;

  final OutboxStorage _storage;
  final CacheEpoch _epoch;
  final OutboxServer _server;
  final DeviceLock _lock;
  final ErrorReporter? _reporter;
  final DateTime Function() _clock;
  final Future<bool> Function() _isOnline;
  final String Function() _newWriteId;

  /// How long [settle] waits for the SDK to send its pending writes.
  final Duration pendingWritesTimeout;

  /// How long a confirmed batch is kept as a receipt.
  final Duration receiptLife;

  final Map<String, OutboxEntry> _entries = {};
  final Set<String> _live = {};
  final StreamController<PendingChanges> _changes =
      StreamController<PendingChanges>.broadcast();
  final StreamController<SyncIssues> _issueChanges =
      StreamController<SyncIssues>.broadcast();
  Future<void>? _loading;
  bool _loaded = false;
  bool _closed = false;
  bool _reportedWrite = false;
  PendingChanges _published = PendingChanges.none;
  SyncIssues _publishedIssues = SyncIssues.none;

  static Future<bool> _alwaysOnline() async => true;

  /// Every batch kept now, for tests.
  @visibleForTesting
  List<OutboxEntry> get entries => _entries.values.toList();

  /// The batches whose commit runs in this process now, for tests.
  @visibleForTesting
  Set<String> get liveWriteIds => Set.unmodifiable(_live);

  /// Where the batches are kept, for tests.
  @visibleForTesting
  OutboxStorage get storage => _storage;

  /// The lock a settle round runs under, for tests.
  @visibleForTesting
  DeviceLock get lock => _lock;

  /// Whether the device is online, as a settle round asks it, for tests.
  @visibleForTesting
  Future<bool> Function() get isOnline => _isOnline;

  /// What waits now.
  PendingChanges get current => _pendingNow();

  /// The refused batches and the receipts now.
  SyncIssues get currentIssues => _issuesNow();

  // ---------------------------------------------------------------------
  // The writer's side.

  /// Keeps [batch] of [uid] in household [householdId] as pending, with
  /// the current cache epoch, before its commit. When it cannot be kept on
  /// the device it is reported (without content) and still counted.
  Future<void> record(
    String householdId,
    String uid,
    PlannedBatch batch,
  ) async {
    if (_closed) return;
    await _load();
    if (_closed) return;
    final entry = OutboxEntry.fromPlanned(
      batch,
      householdId: householdId,
      uid: uid,
      cacheEpoch: await _readEpoch(),
    );
    _entries[entry.writeId] = entry;
    _live.add(entry.writeId);
    _publish();
    await _keep(entry);
  }

  /// The commit of batch [writeId] ended with [outcome].
  Future<void> committed(String writeId, CommitOutcome outcome) =>
      switch (outcome) {
        CommitOutcome.taken => confirmed(writeId),
        CommitOutcome.refused => rejected(writeId),
        CommitOutcome.failed => released(writeId),
      };

  /// The server took batch [writeId]: it becomes a receipt.
  Future<void> confirmed(String writeId) async {
    if (_closed) return;
    _live.remove(writeId);
    final entry = _entries[writeId];
    if (entry == null || entry.status != OutboxStatus.pending) return;
    final receipts = await _receipts(entry);
    await _settleEntry(entry, entry.confirm(_clock(), receipts));
  }

  /// The server refused batch [writeId]: it is never sent again. A settle
  /// round starts (not awaited) to tell why.
  Future<void> rejected(String writeId) async {
    if (_closed) return;
    _live.remove(writeId);
    final entry = _entries[writeId];
    if (entry == null || entry.status != OutboxStatus.pending) return;
    await _settleEntry(entry, entry.reject(_clock()));
    unawaited(settle());
  }

  /// The commit of batch [writeId] failed another way: it stays pending
  /// for [settle].
  Future<void> released(String writeId) async {
    if (_closed) return;
    _live.remove(writeId);
  }

  /// Stops the outbox: every later call does nothing, and answers to
  /// commits still running are ignored.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _changes.close();
    await _issueChanges.close();
  }

  // ---------------------------------------------------------------------
  // PendingChangesRepository.

  @override
  Stream<PendingChanges> watch() {
    StreamSubscription<PendingChanges>? changes;
    late final StreamController<PendingChanges> controller;
    controller = StreamController<PendingChanges>(
      onListen: () {
        if (_closed) {
          controller.add(_pendingNow());
          unawaited(controller.close());
          return;
        }
        changes = _changes.stream.listen(
          controller.add,
          onDone: controller.close,
        );
        if (_loaded) {
          controller.add(_pendingNow());
        } else {
          unawaited(
            _load().then((_) {
              if (!controller.isClosed) controller.add(_pendingNow());
            }),
          );
        }
      },
      onCancel: () => changes?.cancel(),
    );
    // The first load may tell a listener twice; once is enough.
    return controller.stream.distinct();
  }

  @override
  Stream<int> watchCount() =>
      watch().map((changes) => changes.total).distinct();

  @override
  Future<void> discard(String householdId) async {
    if (_closed) return;
    await _load();
    final dropped = _entries.values
        .where(
          (entry) =>
              entry.householdId == householdId &&
              entry.status != OutboxStatus.confirmed,
        )
        .toList();
    for (final entry in dropped) {
      _entries.remove(entry.writeId);
      _live.remove(entry.writeId);
    }
    _publish();
    for (final entry in dropped) {
      await _storage.remove(entry.householdId, entry.writeId);
    }
  }

  @override
  Future<List<Transaction>> unsyncedTransactionsOf(String householdId) async {
    try {
      if (!_closed) await _load();
      final entries =
          _entries.values
              .where(
                (entry) =>
                    entry.householdId == householdId &&
                    entry.status != OutboxStatus.confirmed,
              )
              .toList()
            ..sort((a, b) {
              final byTime = a.editedAt.compareTo(b.editedAt);
              return byTime != 0 ? byTime : a.writeId.compareTo(b.writeId);
            });
      return [for (final entry in entries) ...transactionsOf(entry)];
    } on Object {
      return const [];
    }
  }

  @override
  Future<void> clear() async {
    if (_closed) return;
    await _load();
    _entries.clear();
    _live.clear();
    _publish();
    await _storage.removeAll();
  }

  @override
  Future<void> settle() async {
    if (_closed) return;
    try {
      await _lock.tryRun(outboxSettleLock, _settleRound);
    } on Object {
      // Never throws by contract; the next round tries again.
    }
  }

  Future<void> _settleRound() async {
    await _load();
    await _dropOldReceipts();
    if (_closed) return;
    final waiting = _waiting().isNotEmpty;
    if (!waiting && !_refusedToWorkOn().any(_needsWork)) return;
    if (!await _online()) return;
    if (waiting) {
      if (!await _server.waitForPendingWrites(pendingWritesTimeout)) return;
      if (!await _settlePending()) return;
    }
    await _settleRefused();
  }

  /// Settles the pending batches of an earlier session; `false` when the
  /// server could not be reached (the round ends).
  Future<bool> _settlePending() async {
    final epoch = await _readEpoch();
    // Oldest first; a batch committed meanwhile in this process is left to
    // its commit.
    for (final waiting in _waiting()) {
      if (_closed) return false;
      final entry = _entries[waiting.writeId];
      if (entry == null ||
          entry.status != OutboxStatus.pending ||
          _live.contains(entry.writeId)) {
        continue;
      }
      final OutboxCheck check;
      if (entry.cacheEpoch != epoch) {
        // The SDK lost it with its cache: send it again, now in this
        // cache's queue, and treat the answer as a commit of this session.
        final again = entry.inEpoch(epoch);
        _entries[again.writeId] = again;
        _live.add(again.writeId);
        await _keep(again);
        check = await _server.resend(again);
        _live.remove(again.writeId);
      } else {
        check = await _server.readMarks(entry);
      }
      if (_closed) return false;
      final now = _entries[entry.writeId];
      if (now == null || now.status != OutboxStatus.pending) continue;
      switch (check) {
        case OutboxFound(:final receipts):
          await _settleEntry(now, now.confirm(_clock(), receipts));
        case OutboxMissing() || OutboxDenied():
          await _settleEntry(now, now.reject(_clock()));
        case OutboxUnreachable():
          return false;
      }
    }
    return true;
  }

  /// The refused batches, oldest first.
  List<OutboxEntry> _refusedToWorkOn() => [
    for (final entry in _entries.values)
      if (entry.status == OutboxStatus.rejected) entry,
  ]..sort((a, b) => a.editedAt.compareTo(b.editedAt));

  /// Whether a settle round has something to do for refused [entry].
  static bool _needsWork(OutboxEntry entry) => switch (entry.reason) {
    null || RejectReason.clockSkew => true,
    RejectReason.olderEdit =>
      !entry.rejectedVersionWritten && entry.historyKeepsEveryTransaction,
    _ => false,
  };

  /// Works on the refused batches (Story 3.12): tells why, writes the
  /// version of an older edit to the history, sends again a batch refused
  /// for a fast clock once the clock is right.
  Future<void> _settleRefused() async {
    for (final refused in _refusedToWorkOn()) {
      if (_closed) return;
      final writeId = refused.writeId;
      if (!_needsWork(refused)) continue;
      if (refused.reason == null && !await _classify(refused)) return;
      final entry = _entries[writeId];
      if (entry == null || entry.status != OutboxStatus.rejected) continue;
      switch (entry.reason) {
        // A batch the history cannot keep whole (a transaction it writes
        // has no entry) stays for the user to look at: its versions would
        // otherwise be lost when it is dropped (epic 3 retro, B1).
        case RejectReason.olderEdit
            when !entry.rejectedVersionWritten &&
                entry.historyKeepsEveryTransaction:
          await _writeRejectedVersion(entry);
        case RejectReason.clockSkew:
          await _sendAgainOnceClockIsRight(entry);
        case _:
          break;
      }
    }
  }

  /// Reads why the server refused [entry] and keeps it; `false` when the
  /// server could not be reached.
  Future<bool> _classify(OutboxEntry entry) async {
    final read = await _server.readRejectionFacts(entry);
    if (_closed || read == null) return false;
    // The server time when the batch was refused, not now: told why long
    // after (offline right after, or the app closed first), a batch ahead
    // of the server then is still a fast clock.
    final deviceNow = _clock().toUtc();
    final sinceRefused = deviceNow.difference(entry.rejectedAt ?? deviceNow);
    final serverAtRefusal = read.serverNow.subtract(
      sinceRefused.isNegative ? Duration.zero : sinceRefused,
    );
    final facts = RejectionFacts(
      canWrite: read.canWrite,
      minWriteSchema: read.minWriteSchema,
      batchSchema: read.batchSchema,
      targetDeleted: read.targetDeleted,
      batchEditedAt: read.batchEditedAt,
      serverNow: serverAtRefusal,
      serverEditedAt: read.serverEditedAt,
      isUpdate: read.isUpdate,
    );
    final reason = classifyRejection(facts);
    final now = _entries[entry.writeId];
    if (now == null || now.status != OutboxStatus.rejected) return true;
    // The device clock's lead on the server. A clock set right since the
    // edit still lets the batch go out with a time the rules take: the
    // lead is at least how far the batch was ahead of the server.
    var lead = deviceNow.difference(read.serverNow);
    final ahead = entry.editedAt.difference(serverAtRefusal);
    if (reason == RejectReason.clockSkew && ahead > lead) lead = ahead;
    await _settleEntry(now, now.classified(reason, clockOffset: lead));
    return true;
  }

  /// Writes the version of the older edit [entry] to the edit history;
  /// drops [entry] when the user saw it already. Tried again next round on
  /// any failure.
  Future<void> _writeRejectedVersion(OutboxEntry entry) async {
    final writes = entry.rejectedVersionWrites(
      writeId: _newWriteId(),
      now: _clock(),
    );
    final written =
        writes.isEmpty || await _server.writeRejectedVersion(entry, writes);
    if (_closed || !written) return;
    final now = _entries[entry.writeId];
    if (now == null || now.status != OutboxStatus.rejected) return;
    if (now.seenAt != null) {
      await _drop(now);
    } else {
      await _settleEntry(now, now.withRejectedVersion());
    }
  }

  /// Sends [entry], refused for a fast clock, again once the device clock
  /// is at most [clockSettledLimit] ahead of the server: as a new batch
  /// stamped with the real time of the edit (its `edited_at` less the lead
  /// measured when it was refused). Refused again, it is told why again.
  Future<void> _sendAgainOnceClockIsRight(OutboxEntry entry) async {
    final serverNow = await _server.serverNow(entry.uid);
    if (_closed || serverNow == null) return;
    if (_clock().toUtc().difference(serverNow) > clockSettledLimit) return;
    final now = _entries[entry.writeId];
    if (now == null || now.status != OutboxStatus.rejected) return;
    final lead = now.clockOffset ?? Duration.zero;
    final again = now
        .restamped(
          writeId: _newWriteId(),
          editedAt: now.editedAt.subtract(lead),
        )
        .inEpoch(await _readEpoch());
    if (_closed || !identical(_entries[now.writeId], now)) return;
    // One batch replaces the other: never both on the device.
    _entries
      ..remove(now.writeId)
      ..[again.writeId] = again;
    _live.add(again.writeId);
    _publish();
    await _keep(again);
    await _forget(now);
    final check = await _server.resend(again);
    _live.remove(again.writeId);
    if (_closed) return;
    final sent = _entries[again.writeId];
    if (sent == null || sent.status != OutboxStatus.pending) return;
    switch (check) {
      case OutboxFound(:final receipts):
        await _settleEntry(sent, sent.confirm(_clock(), receipts));
      case OutboxMissing() || OutboxDenied():
        final refused = sent.reject(_clock());
        await _settleEntry(sent, refused);
        await _classify(refused);
      case OutboxUnreachable():
        // Still in the SDK's queue: the next round reads its marks.
        break;
    }
  }

  /// The pending batches whose commit does not run in this process, oldest
  /// first.
  List<OutboxEntry> _waiting() {
    return [
      for (final entry in _entries.values)
        if (entry.status == OutboxStatus.pending &&
            !_live.contains(entry.writeId))
          entry,
    ]..sort((a, b) {
      final byTime = a.editedAt.compareTo(b.editedAt);
      return byTime != 0 ? byTime : a.writeId.compareTo(b.writeId);
    });
  }

  // ---------------------------------------------------------------------
  // SyncIssuesRepository.

  @override
  Stream<SyncIssues> watchIssues() {
    StreamSubscription<SyncIssues>? changes;
    late final StreamController<SyncIssues> controller;
    controller = StreamController<SyncIssues>(
      onListen: () {
        if (_closed) {
          controller.add(_issuesNow());
          unawaited(controller.close());
          return;
        }
        changes = _issueChanges.stream.listen(
          controller.add,
          onDone: controller.close,
        );
        if (_loaded) {
          controller.add(_issuesNow());
        } else {
          unawaited(
            _load().then((_) {
              if (!controller.isClosed) controller.add(_issuesNow());
            }),
          );
        }
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream.distinct();
  }

  @override
  Future<void> markSeen(String householdId, String transactionId) async {
    if (_closed) return;
    await _load();
    final at = _clock();
    for (final entry in _entries.values.toList()) {
      if (_closed) return;
      if (entry.householdId != householdId) continue;
      switch (entry.status) {
        case OutboxStatus.rejected:
          if (entry.seenAt != null ||
              !entry.marks.any((m) => _idOf(m.path) == transactionId)) {
            continue;
          }
          final seen = entry.seen(at);
          // Its version is safe on the server already: nothing to keep.
          if (seen.reason == RejectReason.olderEdit &&
              seen.rejectedVersionWritten) {
            await _drop(entry);
          } else {
            await _settleEntry(entry, seen);
          }
        case OutboxStatus.confirmed:
          if (!entry.receipts.any(
            (r) => r.documentId == transactionId && r.seenAt == null,
          )) {
            continue;
          }
          await _settleEntry(
            entry,
            entry.withReceipts([
              for (final receipt in entry.receipts)
                _seenIf(
                  receipt,
                  at,
                  receipt.documentId == transactionId && receipt.seenAt == null,
                ),
            ]),
          );
        case OutboxStatus.pending:
          continue;
      }
    }
  }

  @override
  Future<void> markAnnounced(String householdId, Set<String> keys) async {
    if (_closed || keys.isEmpty) return;
    await _load();
    final at = _clock();
    for (final entry in _entries.values.toList()) {
      if (_closed) return;
      if (entry.householdId != householdId) continue;
      switch (entry.status) {
        case OutboxStatus.rejected:
          if (entry.announcedAt != null || !keys.contains(entry.writeId)) {
            continue;
          }
          await _settleEntry(entry, entry.announced(at));
        case OutboxStatus.confirmed:
          if (!entry.receipts.any(
            (r) => keys.contains(r.documentId) && r.announcedAt == null,
          )) {
            continue;
          }
          await _settleEntry(
            entry,
            entry.withReceipts([
              for (final receipt in entry.receipts)
                _announcedIf(
                  receipt,
                  at,
                  keys.contains(receipt.documentId) &&
                      receipt.announcedAt == null,
                ),
            ]),
          );
        case OutboxStatus.pending:
          continue;
      }
    }
  }

  @override
  Future<void> drop(String householdId, String writeId) async {
    if (_closed) return;
    await _load();
    final entry = _entries[writeId];
    if (entry == null ||
        entry.householdId != householdId ||
        entry.status != OutboxStatus.rejected) {
      return;
    }
    await _drop(entry);
  }

  // ---------------------------------------------------------------------
  // Helpers.

  static OutboxReceipt _seenIf(OutboxReceipt receipt, DateTime at, bool yes) =>
      yes ? receipt.seen(at) : receipt;

  static OutboxReceipt _announcedIf(
    OutboxReceipt receipt,
    DateTime at,
    bool yes,
  ) => yes ? receipt.announced(at) : receipt;

  static String _idOf(String path) => path.substring(path.lastIndexOf('/') + 1);

  /// Removes [entry] from the outbox and the device.
  Future<void> _drop(OutboxEntry entry) async {
    if (_closed || !identical(_entries[entry.writeId], entry)) return;
    _entries.remove(entry.writeId);
    _live.remove(entry.writeId);
    _publish();
    await _forget(entry);
  }

  /// Removes [entry] from the device only.
  Future<void> _forget(OutboxEntry entry) async {
    try {
      await _storage.remove(entry.householdId, entry.writeId);
    } on Object {
      // Never throws by contract.
    }
  }

  Future<void> _load() => _loading ??= () async {
    List<OutboxEntry> stored;
    try {
      stored = await _storage.readAll();
    } on Object {
      stored = const [];
    }
    for (final entry in stored) {
      // A batch recorded while loading is newer than the stored one.
      _entries.putIfAbsent(entry.writeId, () => entry);
    }
    _loaded = true;
    await _dropOldReceipts();
    _publish();
  }();

  Future<void> _dropOldReceipts() async {
    final limit = _clock().toUtc().subtract(receiptLife);
    final old = [
      for (final entry in _entries.values)
        if (entry.status == OutboxStatus.confirmed &&
            (entry.confirmedAt?.isBefore(limit) ?? true))
          entry,
    ];
    for (final entry in old) {
      _entries.remove(entry.writeId);
      await _storage.remove(entry.householdId, entry.writeId);
    }
  }

  Future<void> _settleEntry(OutboxEntry was, OutboxEntry next) async {
    if (_closed || !identical(_entries[was.writeId], was)) return;
    _entries[next.writeId] = next;
    _publish();
    await _keep(next);
  }

  Future<List<OutboxReceipt>> _receipts(OutboxEntry entry) async {
    try {
      return await _server.committedReceipts(entry);
    } on Object {
      return [
        for (final mark in entry.marks)
          OutboxReceipt(path: mark.path, editedAt: entry.editedAt),
      ];
    }
  }

  Future<int> _readEpoch() async {
    try {
      return await _epoch.read();
    } on Object {
      return 0;
    }
  }

  Future<bool> _online() async {
    try {
      return await _isOnline();
    } on Object {
      return true;
    }
  }

  /// Keeps [entry] on the device; reports a failure once, without content.
  Future<void> _keep(OutboxEntry entry) async {
    bool kept;
    try {
      kept = await _storage.write(entry);
    } on Object {
      kept = false;
    }
    if (kept || _reportedWrite) return;
    _reportedWrite = true;
    final sink = _reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(
              const OutboxStorageError('write'),
              StackTrace.current,
              reason: outboxStorageErrorReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break a write.
    }
  }

  PendingChanges _pendingNow() {
    final counts = <String, int>{};
    final ids = <String, Set<String>>{};
    DateTime? oldest;
    for (final entry in _entries.values) {
      if (entry.status != OutboxStatus.pending) continue;
      counts[entry.householdId] =
          (counts[entry.householdId] ?? 0) + entry.changeCount;
      if (oldest == null || entry.editedAt.isBefore(oldest)) {
        oldest = entry.editedAt;
      }
      final household = ids.putIfAbsent(entry.householdId, () => {});
      for (final mark in entry.marks) {
        // The document ID is the last segment of its path.
        household.add(mark.path.substring(mark.path.lastIndexOf('/') + 1));
      }
    }
    return PendingChanges(
      byHousehold: counts,
      oldestPendingAt: oldest,
      pendingIdsByHousehold: ids,
    );
  }

  SyncIssues _issuesNow() {
    final rejected = <RejectedChange>[];
    final receipts = <EditReceipt>[];
    for (final entry in _entries.values) {
      switch (entry.status) {
        case OutboxStatus.rejected:
          rejected.add(rejectedChangeOf(entry));
        case OutboxStatus.confirmed:
          for (final receipt in entry.receipts) {
            receipts.add(
              EditReceipt(
                householdId: entry.householdId,
                documentId: receipt.documentId,
                editedAt: receipt.editedAt,
                serverUpdatedAt: receipt.serverUpdatedAt,
                seen: receipt.seenAt != null,
                announced: receipt.announcedAt != null,
              ),
            );
          }
        case OutboxStatus.pending:
          break;
      }
    }
    return SyncIssues(rejected: rejected, receipts: receipts);
  }

  void _publish() {
    if (_closed || !_loaded) return;
    final now = _pendingNow();
    if (now != _published) {
      _published = now;
      _changes.add(now);
    }
    final issues = _issuesNow();
    if (issues != _publishedIssues) {
      _publishedIssues = issues;
      _issueChanges.add(issues);
    }
  }
}

/// The refused batch [entry] as the user reviews it (Story 3.12): its
/// transactions as this device wrote them ([transactionsOf]), and the IDs
/// of the documents it writes.
RejectedChange rejectedChangeOf(OutboxEntry entry) => RejectedChange(
  writeId: entry.writeId,
  householdId: entry.householdId,
  reason: entry.reason,
  editedAt: entry.editedAt,
  rejectedAt: entry.rejectedAt ?? entry.editedAt,
  changeCount: entry.changeCount,
  documentIds: [for (final mark in entry.marks) mark.documentId],
  transactions: transactionsOf(entry),
  seen: entry.seenAt != null,
  announced: entry.announcedAt != null,
  rejectedVersionWritten: entry.rejectedVersionWritten,
);

/// The transactions of batch [entry] as this device wrote them, in the
/// batch's order, read from its writes: a create's document, the `after`
/// of the edit history entry of any other operation; a `pf:{m}` side reads
/// as `PrivateFundOf(m)`. A write that cannot be read is left out.
List<Transaction> transactionsOf(OutboxEntry entry) {
  final byPath = {for (final write in entry.writes) write.path: write};
  AccountRef resolve(String stored) => stored.startsWith(privateFundPrefix)
      ? AccountRef.privateFundOf(stored.substring(privateFundPrefix.length))
      : AccountRef.owned(stored);
  final transactions = <Transaction>[];
  for (final mark in entry.marks) {
    final segments = mark.path.split('/');
    if (segments.length < 2 ||
        segments[segments.length - 2] != transactionsCollection) {
      continue;
    }
    Result<Transaction, Failure>? read;
    if (mark.op == WriteOp.create) {
      final write = byPath[mark.path];
      if (write != null) {
        read = switch (TransactionDto.fromMap(write.data)) {
          Ok(:final value) => value.toTransaction(resolve),
          Err(:final error) => Err(error),
        };
      }
    } else {
      final historyPath = mark.historyPath;
      final write = historyPath == null ? null : byPath[historyPath];
      final history = write == null ? null : HistoryDto.fromMap(write.data);
      if (history case Ok(value: final dto)) {
        read = contentTransaction(
          dto.after,
          WriteStamp(
            writeOp: mark.op,
            writeId: entry.writeId,
            editedAt: entry.editedAt,
            updatedBy: entry.uid,
          ),
          resolve,
        );
      }
    }
    if (read case Ok(:final value)) transactions.add(value);
  }
  return transactions;
}
