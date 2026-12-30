import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/categories/category_resolution.dart'
    show liveChildrenOf;
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/import_runner.dart';
import 'package:our_money/domain/import_export/import_undo.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'import_undo_controller.g.dart';

/// Where undoing an import (Story 9.4, S35) stands.
enum ImportUndoPhase {
  /// Nothing is being undone.
  idle,

  /// The rows are being deleted ([ImportUndoState.done] of
  /// [ImportUndoState.total]).
  running,

  /// The network was lost; "Thử lại" continues.
  offline,

  /// A chunk was refused; "Thử lại" continues.
  failed,

  /// Every row is deleted; the accounts and categories left with no
  /// transaction are proposed ([ImportUndoState.leftovers]).
  proposing,
}

/// The state of an undo.
@immutable
final class ImportUndoState {
  /// Creates a state.
  const new({
    this.phase = ImportUndoPhase.idle,
    this.batchId,
    this.done = 0,
    this.total = 0,
    this.leftovers = const ImportLeftovers(),
    this.deleteFailed = false,
  });

  /// Where it stands.
  final ImportUndoPhase phase;

  /// The import being undone.
  final String? batchId;

  /// Rows deleted and confirmed.
  final int done;

  /// Rows the undo deletes.
  final int total;

  /// What to propose for deletion, in [ImportUndoPhase.proposing].
  final ImportLeftovers leftovers;

  /// Whether deleting the proposed ones failed last.
  final bool deleteFailed;

  /// A copy with the given fields replaced.
  ImportUndoState copyWith({
    ImportUndoPhase? phase,
    int? done,
    ImportLeftovers? leftovers,
    bool? deleteFailed,
  }) => ImportUndoState(
    phase: phase ?? this.phase,
    batchId: batchId,
    done: done ?? this.done,
    total: total,
    leftovers: leftovers ?? this.leftovers,
    deleteFailed: deleteFailed ?? this.deleteFailed,
  );
}

/// Undoes one import (Story 9.4): soft-deletes every transaction of its batch
/// through the [ledgerWriterProvider] with [ImportRunner], then lets the
/// owner delete the accounts and categories it left empty. Needs the
/// network; a stop leaves the rest to "Thử lại", which plans the undo again
/// from the ledger.
@riverpod
class ImportUndoController extends _$ImportUndoController {
  @override
  ImportUndoState build() => const ImportUndoState();

  /// Deletes every live transaction of import [batchId], or continues an
  /// undo that stopped.
  Future<void> undo(String batchId) async {
    final writer = ref.read(ledgerWriterProvider);
    if (writer == null || state.phase == ImportUndoPhase.running) return;
    final plan = undoImportPlan(ref.read(bookSnapshotProvider), batchId);
    final fresh = state.batchId != batchId;
    // After a stop the rows deleted before it are gone from the plan, so the
    // first total stays.
    final total = fresh ? plan.rowCount : state.total;
    final base = total - plan.rowCount;
    state = ImportUndoState(
      phase: ImportUndoPhase.running,
      batchId: batchId,
      done: base,
      total: total,
    );
    final runner = ImportRunner(
      writer,
      isOnline: () =>
          !ref.mounted || (ref.read(isOnlineProvider).value ?? true),
      hold: ref.read(ledgerStoreProvider)?.holdSource,
    );
    // Closing the screen mid-run must not drop the state of a running undo.
    final keepAlive = ref.keepAlive();
    final ImportRunResult result;
    try {
      result = await runner.run(
        plan,
        onProgress: (written, _) {
          if (ref.mounted) state = state.copyWith(done: base + written);
        },
      );
    } finally {
      keepAlive.close();
    }
    if (!ref.mounted) return;
    switch (result.status) {
      case ImportRunStatus.completed:
        state = state.copyWith(
          phase: ImportUndoPhase.proposing,
          done: total,
          leftovers: importLeftoversOf(ref.read(bookSnapshotProvider), batchId),
        );
      case ImportRunStatus.offline:
        state = state.copyWith(
          phase: ImportUndoPhase.offline,
          done: base + result.written,
        );
      case ImportRunStatus.failed:
        state = state.copyWith(
          phase: ImportUndoPhase.failed,
          done: base + result.written,
        );
    }
  }

  /// Deletes the accounts [accountIds] and categories [categoryIds] the
  /// owner chose among [ImportUndoState.leftovers], subcategories first.
  Future<void> deleteLeftovers({
    required Set<String> accountIds,
    required Set<String> categoryIds,
  }) async {
    final accounts = ref.read(accountUseCasesProvider);
    final writer = ref.read(ledgerWriterProvider);
    if (accounts == null || writer == null) return;
    var failed = false;
    final ordered =
        [
          for (final category in state.leftovers.categories)
            if (categoryIds.contains(category.id)) category,
        ]..sort(
          (a, b) => (a.parentId == null ? 1 : 0) - (b.parentId == null ? 1 : 0),
        );
    for (final category in ordered) {
      final snapshot = ref.read(bookSnapshotProvider);
      // A parent deleted first takes its subcategories with it.
      if (snapshot.category(category.id)?.deletedAt != null) continue;
      // Keep the parent while a subcategory the owner kept still hangs on it.
      final children = liveChildrenOf(snapshot, category.id);
      if (children.any((child) => !categoryIds.contains(child.id))) {
        continue;
      }
      // Not `DeleteCategory`: it wants a replacement while deleted
      // transactions (the undone rows) are still filed under the category.
      final result = await writer.write([
        LedgerOperation(
          CategoryChange.delete(category),
          companions: [
            for (final child in liveChildrenOf(snapshot, category.id))
              CategoryChange.delete(child),
          ],
        ),
      ]);
      if (result is Err) failed = true;
    }
    for (final account in state.leftovers.accounts) {
      if (!accountIds.contains(account.id)) continue;
      final snapshot = ref.read(bookSnapshotProvider);
      if (snapshot.account(account.id)?.deletedAt != null) continue;
      final result = await accounts.deleteAccount(snapshot, account.id);
      if (result is Err) failed = true;
    }
    if (!ref.mounted) return;
    state = failed
        ? state.copyWith(deleteFailed: true)
        : const ImportUndoState();
  }

  /// Closes the proposal, or gives up a stopped undo.
  void dismiss() => state = const ImportUndoState();
}
