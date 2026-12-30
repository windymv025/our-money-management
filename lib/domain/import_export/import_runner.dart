// Writing a planned import (Story 9.1, AD-20, AD-25): the plan's operations
// go through `LedgerWriter` in chunks, each chunk confirmed by the server
// before the next, so progress is real and a stop leaves a clean place to
// continue from. Rows have fixed IDs, so planning the same file again after a
// stop skips what was written.

import 'dart:async';

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/template_import.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

/// How an import run ended.
enum ImportRunStatus {
  /// Every row was written and confirmed.
  completed,

  /// The device lost the network (or never had it): what was written stays,
  /// the rest waits for "Thử lại".
  offline,

  /// The writer or the server refused a chunk: what was written before it
  /// stays.
  failed,
}

/// The end of an import run.
final class ImportRunResult {
  /// Creates the result.
  const new(this.status, {required this.written, required this.total});

  /// How it ended.
  final ImportRunStatus status;

  /// How many rows are written and confirmed.
  final int written;

  /// How many rows the run had to write.
  final int total;

  @override
  String toString() => 'ImportRunResult(${status.name}, $written/$total)';
}

/// How many operations go to the writer at once.
const int importChunkSize = 100;

/// Runs import plans on a [LedgerWriter].
final class ImportRunner {
  /// Creates a runner. `isOnline` says whether the device has a network
  /// now; while a chunk waits for the server it is asked every
  /// `pollInterval`. `hold` is called when a run starts and what it returns
  /// when the run ends (`LedgerStore.holdSource`).
  const new(
    this._writer, {
    required this._isOnline,
    this._chunkSize = importChunkSize,
    this._pollInterval = const Duration(milliseconds: 500),
    this._hold,
  });

  final LedgerWriter _writer;
  final bool Function() _isOnline;
  final int _chunkSize;
  final Duration _pollInterval;
  final void Function() Function()? _hold;

  /// Writes the operations of [plan] in order, calling [onProgress] with the
  /// rows written and the rows in all after each confirmed chunk. Never
  /// throws.
  Future<ImportRunResult> run(
    ImportPlan plan, {
    void Function(int written, int total)? onProgress,
  }) async {
    final release = _hold?.call();
    try {
      return await _run(plan, onProgress);
    } finally {
      release?.call();
    }
  }

  Future<ImportRunResult> _run(
    ImportPlan plan,
    void Function(int written, int total)? onProgress,
  ) async {
    final operations = _byStage(plan.operations);
    final total = plan.rowCount;
    var written = 0;
    ImportRunResult stop(ImportRunStatus status) =>
        ImportRunResult(status, written: written, total: total);
    if (!_isOnline()) return stop(ImportRunStatus.offline);
    var start = 0;
    while (start < operations.length) {
      // A chunk holds one stage and at most `chunkSize` operations: the
      // writer finds the accounts and categories of a chunk only among
      // those already written.
      var end = start + 1;
      while (end < operations.length &&
          end - start < _chunkSize &&
          _stage(operations[end]) == _stage(operations[start])) {
        end++;
      }
      final chunk = operations.sublist(start, end);
      start = end;
      final Result<List<LedgerBatch>, Failure> applied;
      try {
        applied = await _writer.write(chunk);
      } on Object {
        return stop(ImportRunStatus.failed);
      }
      final List<LedgerBatch> batches;
      switch (applied) {
        case Ok(:final value):
          batches = value;
        case Err(:final error):
          return stop(
            error is NetworkRequiredFailure
                ? ImportRunStatus.offline
                : ImportRunStatus.failed,
          );
      }
      final confirmed = await _confirm(batches);
      switch (confirmed) {
        case _Confirmation.confirmed:
          break;
        case _Confirmation.offline:
          return stop(ImportRunStatus.offline);
        case _Confirmation.rejected:
          return stop(ImportRunStatus.failed);
      }
      written += chunk.where(_isRow).length;
      onProgress?.call(written, total);
    }
    return stop(ImportRunStatus.completed);
  }

  /// The operations with new accounts first, then new top categories, new
  /// subcategories, the transactions and the updates of restored ones, each
  /// group in its own order.
  static List<LedgerOperation> _byStage(List<LedgerOperation> operations) => [
    for (var stage = 0; stage < 5; stage++)
      for (final operation in operations)
        if (_stage(operation) == stage) operation,
  ];

  static int _stage(LedgerOperation operation) => switch (operation.primary) {
    AccountGroupChange() || AccountChange() => 0,
    CategoryChange(:final after) => after.parentId == null ? 1 : 2,
    // An undone row comes back with a restore, then its update (Story 9.4):
    // the update waits for the restore to be confirmed.
    TransactionChange(op: WriteOp.update) ||
    EventGuestChange(op: WriteOp.update) => 4,
    _ => 3,
  };

  /// Whether [operation] is one imported row (a transaction, or a guest of an
  /// event, Story 15.6), not a new account or category, nor the update that
  /// follows a restored row.
  static bool _isRow(LedgerOperation operation) =>
      (operation.primary is TransactionChange ||
          operation.primary is EventGuestChange) &&
      _stage(operation) == 3;

  static const _confirmTimeout = Duration(minutes: 2);

  Future<_Confirmation> _confirm(List<LedgerBatch> batches) async {
    final done = Completer<_Confirmation>();
    final timer = Timer.periodic(_pollInterval, (_) {
      if (!_isOnline() && !done.isCompleted) {
        done.complete(_Confirmation.offline);
      }
    });
    unawaited(
      Future.wait([for (final batch in batches) batch.confirmed])
          .then((results) {
            if (done.isCompleted) return;
            done.complete(
              results.every((result) => result is Ok)
                  ? _Confirmation.confirmed
                  : _Confirmation.rejected,
            );
          })
          .catchError((Object _) {
            if (!done.isCompleted) done.complete(_Confirmation.rejected);
          }),
    );
    try {
      // A server that never answers while the link looks fine stops the run
      // like an offline one, so the owner can retry.
      return await done.future.timeout(
        _confirmTimeout,
        onTimeout: () => _Confirmation.offline,
      );
    } finally {
      timer.cancel();
    }
  }
}

enum _Confirmation { confirmed, offline, rejected }
