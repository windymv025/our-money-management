// Running and undoing a workbook import (Story 21.6, AD-25): the plan's
// changes go through `NutritionWriter` in chunks, each chunk confirmed by the
// server before the next, so progress is real and a stop leaves a clean place
// to continue from. Records have fixed IDs, so planning the same file again
// after a stop skips what was written.

import 'dart:async';

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/import_runner.dart'
    show ImportRunResult, ImportRunStatus, importChunkSize;
import 'package:our_money/domain/ledger/ledger_writer.dart' show WriteOp;
import 'package:our_money/domain/nutrition/nutrition_import.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';

/// The use cases of the workbook import. Writing needs the network, because
/// a new profile records its consent first and each chunk is confirmed.
final class NutritionImportUseCases {
  /// Creates the use cases over [backend] (consent) and [writer], for the
  /// user of [scope]. `isOnline` says whether the device has a network now;
  /// while a chunk waits for the server it is asked every `pollInterval`.
  const new({
    required this.backend,
    required this.writer,
    required this.scope,
    required this.isOnline,
    this.chunkSize = importChunkSize,
    this.pollInterval = const Duration(milliseconds: 500),
  });

  /// Where the consent is recorded.
  final NutritionBackend backend;

  /// The gate every write goes through.
  final NutritionWriter writer;

  /// Whose data is open.
  final NutritionScope scope;

  /// Whether the device has a network now.
  final bool Function() isOnline;

  /// How many changes go to the writer at once.
  final int chunkSize;

  /// How often a waiting chunk asks [isOnline].
  final Duration pollInterval;

  /// Writes the changes of [plan] in order, calling [onProgress] with the
  /// records written and the records in all after each confirmed chunk.
  ///
  /// Each new profile records its `nutrition_profile` consent first
  /// (`subject_is_self` is whether it is linked to [ownMembershipId]); the
  /// consent is the member's, given on the preview. Never throws.
  Future<ImportRunResult> run(
    NutritionImportPlan plan, {
    required String? ownMembershipId,
    required int policyVersion,
    required String locale,
    void Function(int written, int total)? onProgress,
  }) async {
    final total = plan.rowCount;
    if (!isOnline()) {
      return ImportRunResult(ImportRunStatus.offline, written: 0, total: total);
    }
    final changes = <NutritionChange>[];
    for (final change in plan.changes) {
      if (change is ProfileChange && change.op == WriteOp.create) {
        final profile = change.profile;
        final Result<String, Failure> consent;
        try {
          consent = await backend.recordConsent(
            scope,
            policyVersion: policyVersion,
            locale: locale,
            subjectProfileId: profile.id,
            subjectIsSelf:
                profile.membershipId != null &&
                profile.membershipId == ownMembershipId,
          );
        } on Object {
          return ImportRunResult(
            ImportRunStatus.failed,
            written: 0,
            total: total,
          );
        }
        switch (consent) {
          case Err(:final error):
            return ImportRunResult(
              error is NetworkRequiredFailure
                  ? ImportRunStatus.offline
                  : ImportRunStatus.failed,
              written: 0,
              total: total,
            );
          case Ok(:final value):
            changes.add(
              ProfileChange.create(profile.copyWith(consentId: value)),
            );
        }
      } else {
        changes.add(change);
      }
    }
    return await _write(changes, total: total, onProgress: onProgress);
  }

  /// Soft-deletes every live record of the imports [batchIds] found in
  /// [state]: the items, weights, foods and profiles the imports created.
  /// Foods an import only updated stay as they are.
  Future<ImportRunResult> undo(
    NutritionState state,
    Set<String> batchIds, {
    void Function(int written, int total)? onProgress,
  }) {
    final changes = nutritionImportUndoChanges(state, batchIds);
    if (!isOnline()) {
      return Future.value(
        ImportRunResult(
          ImportRunStatus.offline,
          written: 0,
          total: changes.length,
        ),
      );
    }
    return _write(changes, total: changes.length, onProgress: onProgress);
  }

  Future<ImportRunResult> _write(
    List<NutritionChange> changes, {
    required int total,
    void Function(int written, int total)? onProgress,
  }) async {
    var written = 0;
    ImportRunResult stop(ImportRunStatus status) =>
        ImportRunResult(status, written: written, total: total);
    var start = 0;
    while (start < changes.length) {
      final end = start + chunkSize > changes.length
          ? changes.length
          : start + chunkSize;
      final chunk = changes.sublist(start, end);
      start = end;
      final Result<List<NutritionBatch>, Failure> applied;
      try {
        applied = await writer.write(chunk);
      } on Object {
        return stop(ImportRunStatus.failed);
      }
      final List<NutritionBatch> batches;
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
      switch (await _confirm(batches)) {
        case _Confirmation.confirmed:
          break;
        case _Confirmation.offline:
          return stop(ImportRunStatus.offline);
        case _Confirmation.rejected:
          return stop(ImportRunStatus.failed);
      }
      written += chunk.length;
      onProgress?.call(written, total);
    }
    return stop(ImportRunStatus.completed);
  }

  static const Duration _confirmTimeout = Duration(minutes: 2);

  Future<_Confirmation> _confirm(List<NutritionBatch> batches) async {
    final done = Completer<_Confirmation>();
    final timer = Timer.periodic(pollInterval, (_) {
      if (!isOnline() && !done.isCompleted) {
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
      // like an offline one, so the member can retry.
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
