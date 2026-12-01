// Recording income and expenses (Story 3.8, FR-14): the use case behind
// S11, and the pure functions the form reads its defaults from. Transfers
// and their fee are in `transfer_use_cases.dart` (Story 3.9).

import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';

/// What the record form sends to record an income or an expense.
@immutable
final class TransactionDraft {
  /// Creates a draft.
  const new({
    required this.kind,
    required this.amount,
    required this.categoryId,
    required this.accountId,
    required this.occurredOn,
    required this.occurredAt,
    this.note = '',
    this.tags = const [],
  });

  /// Income or expense; a transfer is not recorded here.
  final TransactionKind kind;

  /// The amount, in the currency of the account; may be negative (a
  /// refund), never zero.
  final Money amount;

  /// The category, of the same kind as [kind].
  final String categoryId;

  /// The account the money comes into or goes out of.
  final String accountId;

  /// The calendar day the user picked.
  final CalendarDay occurredOn;

  /// The moment the user picked, for sorting only (stored in UTC).
  final DateTime occurredAt;

  /// The note as typed; trimmed when recorded.
  final String note;

  /// The tags as typed; trimmed, blanks and repeats dropped when recorded.
  final List<String> tags;
}

/// The category kind that goes with a transaction of [kind], or `null` for
/// a transfer, which has no category.
CategoryKind? categoryKindOf(TransactionKind kind) => switch (kind) {
  TransactionKind.income => CategoryKind.income,
  TransactionKind.expense => CategoryKind.expense,
  TransactionKind.transfer => null,
};

/// [tags] trimmed, without blanks and repeats, in the order first typed.
List<String> normalizeTags(Iterable<String> tags) {
  final seen = <String>{};
  return [
    for (final tag in tags)
      if (tag.trim() case final trimmed when trimmed.isNotEmpty)
        if (seen.add(trimmed)) trimmed,
  ];
}

/// Whether category [id] of [snapshot] may take a new transaction of
/// [kind]: it exists, is not deleted or hidden, its parent (when it is a
/// subcategory) is not hidden, and its kind matches.
bool isPickableCategory(
  LedgerSnapshot snapshot,
  String id,
  TransactionKind kind,
) {
  final category = snapshot.category(id);
  if (category == null ||
      category.deletedAt != null ||
      category.hidden ||
      category.kind != categoryKindOf(kind)) {
    return false;
  }
  final parent = parentOf(snapshot, category);
  return parent == null || !parent.hidden;
}

/// The account [id] when a new transaction may use it ([pickableAccounts]),
/// otherwise `null`.
Account? pickableAccount(LedgerSnapshot snapshot, String id) {
  for (final account in pickableAccounts(snapshot)) {
    if (account.id == id) return account;
  }
  return null;
}

/// Records an income or an expense (the owner and editors; the screen and
/// the rules check the role).
///
/// [InvalidDataFailure], with nothing written, when:
///
/// - the kind is a transfer;
/// - the account cannot take new transactions ([pickableAccounts]);
/// - the category is missing, deleted, hidden (or under a hidden parent),
///   or of the other kind;
/// - the amount is zero, or in another currency than the account.
///
/// The note is trimmed, the tags trimmed without blanks and repeats. The
/// writer stamps the creator, the times of the write and the zone.
final class RecordTransaction {
  /// Creates the use case writing through [_writer]; [newId] makes the IDs
  /// of new transactions (UUID v7 by default).
  const new(this._writer, {this._newId});

  final LedgerWriter _writer;
  final String Function()? _newId;

  /// Records [draft] and returns the transaction as written.
  Future<Result<Transaction, Failure>> call({
    required LedgerSnapshot snapshot,
    required TransactionDraft draft,
  }) async {
    if (draft.kind == TransactionKind.transfer) {
      return const Err(InvalidDataFailure());
    }
    final account = pickableAccount(snapshot, draft.accountId);
    if (account == null ||
        !isPickableCategory(snapshot, draft.categoryId, draft.kind) ||
        draft.amount.currency != account.currency ||
        draft.amount.minor == 0) {
      return const Err(InvalidDataFailure());
    }
    final id = (_newId ?? newId)();
    final occurredAt = draft.occurredAt.toUtc();
    final note = draft.note.trim();
    final tags = normalizeTags(draft.tags);
    // The writer stamps who and when; these only fill the fields.
    final transaction = switch (draft.kind) {
      TransactionKind.income => Transaction.income(
        id: id,
        amount: draft.amount,
        occurredOn: draft.occurredOn,
        occurredAt: occurredAt,
        account: AccountRef.owned(account.id),
        categoryId: draft.categoryId,
        createdBy: '',
        createdAt: occurredAt,
        updatedBy: '',
        editedAt: occurredAt,
        note: note,
        tags: tags,
      ),
      _ => Transaction.expense(
        id: id,
        amount: draft.amount,
        occurredOn: draft.occurredOn,
        occurredAt: occurredAt,
        account: AccountRef.owned(account.id),
        categoryId: draft.categoryId,
        createdBy: '',
        createdAt: occurredAt,
        updatedBy: '',
        editedAt: occurredAt,
        note: note,
        tags: tags,
      ),
    };
    if (validateTransaction(transaction).isErr) {
      return const Err(InvalidDataFailure());
    }
    final result = await _writer.write([
      LedgerOperation(TransactionChange.create(transaction)),
    ]);
    return switch (result) {
      Err(:final error) => Err(error),
      Ok(:final value) => Ok(_written(value, id) ?? transaction),
    };
  }

  /// The transaction [id] as the writer stamped it in [batches].
  static Transaction? _written(List<LedgerBatch> batches, String id) {
    for (final batch in batches) {
      for (final change in batch.changes) {
        if (change is TransactionChange && change.id == id) return change.after;
      }
    }
    return null;
  }
}

/// Every transaction use case (Stories 3.8 and 3.9), on one writer.
final class TransactionUseCases {
  /// Creates the use cases writing through [writer]; [newId] makes the IDs
  /// of new transactions (UUID v7 by default).
  new(LedgerWriter writer, {String Function()? newId})
    : record = RecordTransaction(writer, newId: newId),
      recordTransfer = RecordTransfer(writer, newId: newId),
      updateTransfer = UpdateTransfer(writer),
      deleteTransfer = DeleteTransfer(writer),
      restoreTransfer = RestoreTransfer(writer);

  /// See [RecordTransaction].
  final RecordTransaction record;

  /// See [RecordTransfer].
  final RecordTransfer recordTransfer;

  /// See [UpdateTransfer].
  final UpdateTransfer updateTransfer;

  /// See [DeleteTransfer].
  final DeleteTransfer deleteTransfer;

  /// See [RestoreTransfer].
  final RestoreTransfer restoreTransfer;
}

/// The account the record form starts with for user [uid]: the account of
/// their latest live transaction (by `createdAt`, then `occurredAt`; the
/// source of a transfer) that a new transaction may still use, going back
/// as far as needed; `null` when there is none, so the user picks one.
///
/// Worked out from the ledger, never stored.
String? lastUsedAccountId(LedgerSnapshot snapshot, String uid) {
  final pickable = {
    for (final account in pickableAccounts(snapshot)) account.id,
  };
  if (pickable.isEmpty) return null;
  final mine =
      snapshot.transactions
          .where((tx) => tx.deletedAt == null && tx.createdBy == uid)
          .toList()
        ..sort((a, b) {
          final byCreated = b.createdAt.compareTo(a.createdAt);
          if (byCreated != 0) return byCreated;
          return b.occurredAt.compareTo(a.occurredAt);
        });
  for (final transaction in mine) {
    final side = switch (transaction) {
      Income(:final account) || Expense(:final account) => account,
      Transfer(:final from) => from,
    };
    if (side case Owned(:final accountId) when pickable.contains(accountId)) {
      return accountId;
    }
  }
  return null;
}

/// The tags of the live transactions of [snapshot], each once, sorted
/// without regard to case: the suggestions of the tag sheet.
List<String> knownTags(LedgerSnapshot snapshot) {
  final tags = <String>{
    for (final transaction in snapshot.transactions)
      if (transaction.deletedAt == null) ...transaction.tags,
  };
  return tags.toList()..sort((a, b) {
    final byLower = a.toLowerCase().compareTo(b.toLowerCase());
    return byLower != 0 ? byLower : a.compareTo(b);
  });
}
