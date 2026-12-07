// Undoing one import (Story 9.4, AD-12, AD-25): every transaction that
// carries an `import_batch_id` is soft-deleted through `LedgerWriter`. The
// list of imports and the leftovers to propose for deletion are derived from
// the ledger; nothing about an import is stored apart from the batch ID on
// its transactions (AD-11).

import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/import_export/template_import.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart' show LedgerSnapshot;
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// One import of the household, as the list in S35 shows it.
@immutable
final class ImportBatchSummary {
  /// Creates the summary.
  const new({
    required this.batchId,
    required this.liveCount,
    required this.firstDay,
    required this.lastDay,
    required this.importedAt,
  });

  /// The `import_batch_id` of its transactions.
  final String batchId;

  /// How many of its transactions are not deleted: what undoing it deletes.
  final int liveCount;

  /// The earliest `occurred_on` among its live transactions.
  final CalendarDay firstDay;

  /// The latest `occurred_on` among its live transactions.
  final CalendarDay lastDay;

  /// When its first transaction was written (`created_at`).
  final DateTime importedAt;

  @override
  bool operator ==(Object other) =>
      other is ImportBatchSummary &&
      other.batchId == batchId &&
      other.liveCount == liveCount &&
      other.firstDay == firstDay &&
      other.lastDay == lastDay &&
      other.importedAt == importedAt;

  @override
  int get hashCode =>
      Object.hash(batchId, liveCount, firstDay, lastDay, importedAt);

  @override
  String toString() => 'ImportBatchSummary($batchId, $liveCount)';
}

/// The imports that still have live transactions, the newest first.
List<ImportBatchSummary> importBatchesOf(LedgerSnapshot snapshot) {
  final live = <String, List<Transaction>>{};
  for (final transaction in snapshot.transactions) {
    final batchId = transaction.importBatchId;
    if (batchId == null || transaction.deletedAt != null) continue;
    live.putIfAbsent(batchId, () => []).add(transaction);
  }
  final batches = [
    for (final MapEntry(:key, :value) in live.entries)
      ImportBatchSummary(
        batchId: key,
        liveCount: value.length,
        firstDay: value
            .map((transaction) => transaction.occurredOn)
            .reduce((a, b) => a.isBefore(b) ? a : b),
        lastDay: value
            .map((transaction) => transaction.occurredOn)
            .reduce((a, b) => a.isAfter(b) ? a : b),
        importedAt: value
            .map((transaction) => transaction.createdAt)
            .reduce((a, b) => a.isBefore(b) ? a : b),
      ),
  ];
  return batches..sort((a, b) => b.importedAt.compareTo(a.importedAt));
}

/// The batch IDs that have deleted transactions and no live one: the
/// imports that were undone. A row of such a batch comes back when the same
/// file is imported again.
Set<String> undoneBatchesOf(LedgerSnapshot snapshot) {
  final live = <String>{};
  final deleted = <String>{};
  for (final transaction in snapshot.transactions) {
    final batchId = transaction.importBatchId;
    if (batchId == null) continue;
    (transaction.deletedAt == null ? live : deleted).add(batchId);
  }
  return deleted.difference(live);
}

/// The operations that undo import [batchId]: one delete per live
/// transaction of it, a transfer with its fee. Empty when there is none.
List<LedgerOperation> undoImportOperations(
  LedgerSnapshot snapshot,
  String batchId,
) {
  final inBatch = [
    for (final transaction in snapshot.transactions)
      if (transaction.importBatchId == batchId && transaction.deletedAt == null)
        transaction,
  ];
  final fees = {
    for (final transaction in inBatch)
      if (transaction case Expense(:final feeOf?)) feeOf: transaction,
  };
  final taken = <String>{};
  final operations = <LedgerOperation>[];
  for (final transaction in inBatch) {
    if (transaction is Expense && transaction.feeOf != null) continue;
    final fee = transaction is Transfer ? fees[transaction.id] : null;
    if (fee != null) taken.add(fee.id);
    operations.add(
      LedgerOperation(
        TransactionChange.delete(transaction),
        companions: [if (fee != null) TransactionChange.delete(fee)],
      ),
    );
  }
  // A fee whose transfer is not in the batch (or is already deleted) goes
  // on its own.
  for (final transaction in inBatch) {
    if (transaction is Expense &&
        transaction.feeOf != null &&
        !taken.contains(transaction.id)) {
      operations.add(LedgerOperation(TransactionChange.delete(transaction)));
    }
  }
  return operations;
}

/// What an undo may leave behind that is worth deleting: accounts and
/// categories the import's transactions used that no live transaction uses
/// once it is undone.
@immutable
final class ImportLeftovers {
  /// Creates the leftovers.
  const new({this.accounts = const [], this.categories = const []});

  /// Live accounts with no live transaction.
  final List<Account> accounts;

  /// Live categories (top or sub) with no live transaction, nor any live
  /// subcategory in use.
  final List<Category> categories;

  /// Whether there is nothing to propose.
  bool get isEmpty => accounts.isEmpty && categories.isEmpty;
}

/// The accounts and categories of import [batchId] to propose for deletion
/// once it is undone. The ledger does not say which of them the import made,
/// so the proposal is every one it used that is left with no live
/// transaction; the owner picks. Hidden (system) categories are not
/// proposed. [snapshot] is the ledger before or after the undo.
ImportLeftovers importLeftoversOf(LedgerSnapshot snapshot, String batchId) {
  final usedAccounts = <String>{};
  final usedCategories = <String>{};
  final keptAccounts = <String>{};
  final keptCategories = <String>{};
  for (final transaction in snapshot.transactions) {
    final inBatch = transaction.importBatchId == batchId;
    final live = transaction.deletedAt == null && !inBatch;
    final accounts = switch (transaction) {
      Income(:final account) || Expense(:final account) => [account],
      Transfer(:final from, :final to) => [from, to],
    };
    for (final side in accounts) {
      if (side is! Owned) continue;
      if (inBatch) usedAccounts.add(side.accountId);
      if (live) keptAccounts.add(side.accountId);
    }
    final categoryId = switch (transaction) {
      Income(:final categoryId) || Expense(:final categoryId) => categoryId,
      Transfer() => null,
    };
    if (categoryId == null) continue;
    if (inBatch) usedCategories.add(categoryId);
    if (live) keptCategories.add(categoryId);
  }
  final accounts = [
    for (final id in usedAccounts)
      if (!keptAccounts.contains(id))
        if (snapshot.account(id) case final account?
            when account.deletedAt == null)
          account,
  ];
  // A category counts as used when a live transaction uses it or one of its
  // subcategories.
  bool kept(Category category) =>
      keptCategories.contains(category.id) ||
      snapshot.categories.any(
        (child) =>
            child.parentId == category.id &&
            child.deletedAt == null &&
            keptCategories.contains(child.id),
      );
  final candidates = <String>{...usedCategories};
  for (final id in usedCategories) {
    final parentId = snapshot.category(id)?.parentId;
    if (parentId != null) candidates.add(parentId);
  }
  final categories = [
    for (final id in candidates)
      if (snapshot.category(id) case final category?
          when category.deletedAt == null &&
              !category.hidden &&
              !kept(category))
        category,
  ];
  accounts.sort((a, b) => a.name.compareTo(b.name));
  categories.sort((a, b) => a.name.compareTo(b.name));
  return ImportLeftovers(accounts: accounts, categories: categories);
}

/// The plan of an undo for the runner: the delete operations as an
/// [ImportPlan] with no rows to create.
ImportPlan undoImportPlan(LedgerSnapshot snapshot, String batchId) {
  final operations = undoImportOperations(snapshot, batchId);
  return ImportPlan(
    operations: operations,
    rowCount: operations.length,
    duplicateCount: 0,
    errors: const [],
    newAccounts: const [],
    newCategories: const [],
  );
}
