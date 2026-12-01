import 'dart:async';

import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/data/firestore/outbox/cache_epoch.dart';
import 'package:our_money/data/firestore/outbox/outbox_entry.dart';
import 'package:our_money/data/firestore/outbox/outbox_storage.dart';
import 'package:our_money/domain/sync/background_tasks.dart';
import 'package:our_money/domain/sync/pending_changes_repository.dart';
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
}

/// The outbox on the device (AD-20): keeps every batch of `LedgerWriter`,
/// by household, outside the Firestore cache, from before its commit until
/// the server took or refused it, and counts what waits
/// ([PendingChangesRepository]).
///
/// - The writer calls [record] (awaited) before each commit, then
///   [committed] with the outcome: [CommitOutcome.taken] confirms the
///   batch, [CommitOutcome.refused] marks it refused, and
///   [CommitOutcome.failed] leaves it pending for [settle].
/// - [settle] checks the pending batches whose commit is not running in
///   this process: the batches of an earlier session.
/// - A confirmed batch is kept as a receipt for [receiptLife], then
///   dropped when the outbox loads or settles.
///
/// No method throws.
final class LedgerOutbox implements PendingChangesRepository {
  /// Creates the outbox. [lock] defaults to an [InProcessDeviceLock],
  /// `clock` to the device clock, `isOnline` to always online.
  new({
    required this._storage,
    required this._epoch,
    required this._server,
    DeviceLock? lock,
    this._reporter,
    DateTime Function()? clock,
    Future<bool> Function()? isOnline,
    this.pendingWritesTimeout = const Duration(seconds: 30),
    this.receiptLife = const Duration(days: 30),
  }) : _lock = lock ?? InProcessDeviceLock(),
       _clock = clock ?? DateTime.now,
       _isOnline = isOnline ?? _alwaysOnline;

  final OutboxStorage _storage;
  final CacheEpoch _epoch;
  final OutboxServer _server;
  final DeviceLock _lock;
  final ErrorReporter? _reporter;
  final DateTime Function() _clock;
  final Future<bool> Function() _isOnline;

  /// How long [settle] waits for the SDK to send its pending writes.
  final Duration pendingWritesTimeout;

  /// How long a confirmed batch is kept as a receipt.
  final Duration receiptLife;

  final Map<String, OutboxEntry> _entries = {};
  final Set<String> _live = {};
  final StreamController<PendingChanges> _changes =
      StreamController<PendingChanges>.broadcast();
  Future<void>? _loading;
  bool _loaded = false;
  bool _closed = false;
  bool _reportedWrite = false;
  PendingChanges _published = PendingChanges.none;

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

  /// What waits now.
  PendingChanges get current => _pendingNow();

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

  /// The server refused batch [writeId]: it is never sent again.
  Future<void> rejected(String writeId) async {
    if (_closed) return;
    _live.remove(writeId);
    final entry = _entries[writeId];
    if (entry == null || entry.status != OutboxStatus.pending) return;
    await _settleEntry(entry, entry.reject(_clock()));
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
    if (_closed || _waiting().isEmpty) return;
    if (!await _online()) return;
    if (!await _server.waitForPendingWrites(pendingWritesTimeout)) return;
    final epoch = await _readEpoch();
    // Oldest first; a batch committed meanwhile in this process is left to
    // its commit.
    for (final waiting in _waiting()) {
      if (_closed) return;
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
      if (_closed) return;
      final now = _entries[entry.writeId];
      if (now == null || now.status != OutboxStatus.pending) continue;
      switch (check) {
        case OutboxFound(:final receipts):
          await _settleEntry(now, now.confirm(_clock(), receipts));
        case OutboxMissing() || OutboxDenied():
          await _settleEntry(now, now.reject(_clock()));
        case OutboxUnreachable():
          return;
      }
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
  // Helpers.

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

  void _publish() {
    if (_closed || !_loaded) return;
    final now = _pendingNow();
    if (now == _published) return;
    _published = now;
    _changes.add(now);
  }
}
