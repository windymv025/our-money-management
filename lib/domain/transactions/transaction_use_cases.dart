// Recording, editing, deleting and restoring income and expenses (Stories
// 3.8 and 3.11, FR-14): the use cases behind S11, S12 and the trash (S33),
// and the pure functions the form reads its defaults from. Transfers and
// their fee are in `transfer_use_cases.dart` (Story 3.9).

import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/accounts/credit_card.dart';
import 'package:our_money/domain/attachments/attachment_edit.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/categories/category_resolution.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/balance_adjustment.dart';
import 'package:our_money/domain/transactions/private_transfer_pins.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_zone.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';
import 'package:our_money/domain/transactions/trash.dart';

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
    this.installmentCount,
    this.mainCurrency,
    this.rates = const {},
    this.fxToMain,
    this.origin = TransactionOrigin.normal,
    this.proposalId,
    this.attachments = AttachmentEdit.none,
    this.eventId,
  });

  /// The Đám tiệc this income or expense belongs to (Story 15.3), or `null`.
  /// An edit takes it as given, so `null` takes the link off.
  final String? eventId;

  /// The AI proposal this transaction is made from (Story 14.4); set exactly
  /// with `origin` [TransactionOrigin.ai].
  final String? proposalId;

  /// The receipt photos this save attaches and removes (Story 11.4).
  final AttachmentEdit attachments;

  /// Where the transaction comes from: `normal`, or `copy` for a copy of
  /// another one (Story 11.1).
  final TransactionOrigin origin;

  /// The household's main currency (Story 7.9); `null` leaves rates out: no
  /// rate is stored.
  final String? mainCurrency;

  /// The household's current rates by currency code, used when [fxToMain]
  /// is not set.
  final Map<String, String> rates;

  /// The rate typed for this transaction, for an account in a currency other
  /// than [mainCurrency]; `null` takes the current rate of the currency.
  final String? fxToMain;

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

  /// The number of installments (Trả góp, Story 7.3), 2 to 60, of an
  /// expense on a credit card; `null` for none.
  final int? installmentCount;
}

/// The rate an income or expense on [account] stores for [draft]: `null`
/// for an account in the main currency (or a draft without
/// [TransactionDraft.mainCurrency]), otherwise the rate typed, then [keep] (the
/// rate a stored transaction has), then the current one; [InvalidDataFailure]
/// when that is not a valid rate.
Result<String?, Failure> entryRateOf(
  Account account,
  TransactionDraft draft, {
  String? keep,
}) {
  final main = draft.mainCurrency;
  if (main == null || account.currency == main) return const Ok(null);
  final rate = normalizeRateInput(
    draft.fxToMain ?? keep ?? draft.rates[account.currency] ?? '',
  );
  return rate == null ? const Err(InvalidDataFailure()) : Ok(rate);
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

/// Whether the category picker of the record form offers category [id] for
/// a transaction of [kind] ([pickableCategories]): a shown category of the
/// matching kind, not under a hidden parent, and not a subcategory when
/// [subcategoriesEnabled] is false. Never for a transfer.
bool offersCategory(
  LedgerSnapshot snapshot,
  String id,
  TransactionKind kind, {
  required bool subcategoriesEnabled,
}) {
  final categoryKind = categoryKindOf(kind);
  if (categoryKind == null) return false;
  return offersCategoryOf(
    snapshot,
    id,
    categoryKind,
    subcategoriesEnabled: subcategoriesEnabled,
  );
}

/// Whether the category picker offers category [id] for [categoryKind]
/// ([pickableCategories]).
bool offersCategoryOf(
  LedgerSnapshot snapshot,
  String id,
  CategoryKind categoryKind, {
  required bool subcategoriesEnabled,
}) =>
    pickableCategories(
      snapshot,
      categoryKind,
      subcategoriesEnabled: subcategoriesEnabled,
    ).any(
      (entry) =>
          entry.parent.id == id ||
          entry.children.any((child) => child.id == id),
    );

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
/// - the amount is zero, or in another currency than the account;
/// - an installment count is set (Story 7.3) but it is not 2 to 60, the
///   transaction is not an expense above 0, the account is not a shared
///   credit card with a statement day, or a plan could not be made.
///
/// The note is trimmed, the tags trimmed without blanks and repeats. The
/// writer stamps the creator, the times of the write and the zone. With an
/// installment count, the expense for the full amount and its
/// [InstallmentPlan] are written in the same batch, and no transaction is
/// made per part.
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
    final rate = entryRateOf(account, draft);
    if (rate is Err<String?, Failure>) return Err(rate.error);
    final fxToMain = (rate as Ok<String?, Failure>).value;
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
        fxToMain: fxToMain,
        origin: draft.origin,
        proposalId: draft.proposalId,
        eventId: draft.eventId,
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
        fxToMain: fxToMain,
        origin: draft.origin,
        proposalId: draft.proposalId,
        eventId: draft.eventId,
      ),
    };
    if (validateTransaction(transaction).isErr) {
      return const Err(InvalidDataFailure());
    }
    final plan = _planOf(draft, account, id);
    if (draft.installmentCount != null && plan == null) {
      return const Err(InvalidDataFailure());
    }
    final result = await _writer.write([
      LedgerOperation(
        TransactionChange.create(transaction),
        companions: [
          if (plan != null) InstallmentPlanChange.create(plan),
          ...attachmentChangesOf(snapshot, id, draft.attachments),
        ],
      ),
    ]);
    return switch (result) {
      Err(:final error) => Err(error),
      Ok(:final value) => Ok(_written(value, id) ?? transaction),
    };
  }

  /// The plan of the expense [transactionId] for [draft], or `null` when the
  /// draft has no installment count or the plan cannot be made.
  InstallmentPlan? _planOf(
    TransactionDraft draft,
    Account account,
    String transactionId,
  ) {
    final count = draft.installmentCount;
    final statementDay = account.statementDay;
    if (count == null ||
        draft.kind != TransactionKind.expense ||
        draft.amount.minor <= 0 ||
        account.type != AccountType.creditCard ||
        account.visibility is! SharedVisibility ||
        !isValidInstallmentCount(count) ||
        !isValidCreditCardDay(statementDay)) {
      return null;
    }
    final plan = InstallmentPlan(
      id: (_newId ?? newId)(),
      transactionId: transactionId,
      cardAccountId: account.id,
      n: count,
      startCycle: installmentStartCycle(draft.occurredOn, statementDay!),
      partAmount: installmentPartAmount(draft.amount, count),
    );
    return validateInstallmentPlan(plan).isOk ? plan : null;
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

/// Edits the stored income or expense `before` into a draft (the owner and
/// editors; the screen and the rules check the role).
///
/// [InvalidDataFailure], with nothing written, when:
///
/// - `before` is a transfer ([UpdateTransfer] edits those) or is deleted;
/// - the draft is of another kind: the kind never changes (AD-12);
/// - the amount is zero, or in another currency than the account;
/// - the account cannot take new transactions ([pickableAccount]), unless
///   it is the account the transaction is on now and is not deleted;
/// - the category cannot take a new transaction of the kind
///   ([isPickableCategory]), unless it is the category the transaction has
///   now;
/// - the edit would change its zone in a way [zoneEditOf] refuses for the
///   signed-in user (for example a transaction someone else created).
///
/// An edit that moves it between the shared book and the user's private
/// zone ([ZoneEdit.move], Story 6.5) is written as a move
/// ([TransactionChange.move]): over the tombstone of an earlier move when
/// the snapshot names its ID in `movedTransactionIds`.
///
/// The ID, origin, `feeOf`, creator and creation time stay; the rate stays
/// only while the currency does. The note is trimmed, the tags trimmed
/// without blanks and repeats. The writer stamps who edited it and when,
/// and adds the history entry.
final class UpdateTransaction {
  /// Creates the use case writing through [_writer] for the signed-in user
  /// [_uid] (when known; without it, no edit moves a transaction).
  const new(this._writer, {this._uid});

  final LedgerWriter _writer;
  final String? _uid;

  /// Edits [before] into [draft] and returns the transaction as written.
  Future<Result<Transaction, Failure>> call({
    required LedgerSnapshot snapshot,
    required Transaction before,
    required TransactionDraft draft,
    String? via,
  }) async {
    final (AccountRef? keptAccount, String? keptCategory) = switch (before) {
      Income(:final account, :final categoryId) ||
      Expense(:final account, :final categoryId) => (account, categoryId),
      Transfer() => (null, null),
    };
    if (keptAccount == null ||
        before.deletedAt != null ||
        draft.kind != before.kind) {
      return const Err(InvalidDataFailure());
    }
    final zoneEdit = zoneEditOf(
      snapshot,
      before,
      uid: _uid,
      accountId: draft.accountId,
    );
    if (zoneEdit == ZoneEdit.refused) return const Err(InvalidDataFailure());
    final account = _entryAccount(snapshot, draft.accountId, keptAccount);
    if (account == null ||
        (!isKeptCategory(snapshot, draft.categoryId, keptCategory) &&
            !isPickableCategory(snapshot, draft.categoryId, draft.kind)) ||
        draft.amount.currency != account.currency ||
        draft.amount.minor == 0) {
      return const Err(InvalidDataFailure());
    }
    // A running installment plan holds the card, the purchase cycle and the
    // part amount; an edit that moves any of them would leave it stale.
    final plan = snapshot.planOfTransaction(before.id);
    if (plan != null &&
        (account.id != plan.cardAccountId ||
            draft.amount.minor != before.amount.minor ||
            draft.amount.currency != before.amount.currency ||
            draft.occurredOn != before.occurredOn)) {
      return const Err(InvalidDataFailure());
    }
    final accountRef = switch (keptAccount) {
      Owned(:final accountId) when accountId == account.id => keptAccount,
      _ => AccountRef.owned(account.id),
    };
    // With a main currency (Story 7.9) the rate is the one typed; without
    // it, a rate stays only for an amount still in the currency it was for.
    final String? fxToMain;
    if (draft.mainCurrency != null) {
      final rate = entryRateOf(
        account,
        draft,
        keep: draft.amount.currency == before.amount.currency
            ? before.fxToMain
            : null,
      );
      if (rate is Err<String?, Failure>) return Err(rate.error);
      fxToMain = (rate as Ok<String?, Failure>).value;
    } else {
      fxToMain = draft.amount.currency == before.amount.currency
          ? before.fxToMain
          : null;
    }
    final occurredAt = draft.occurredAt.toUtc();
    final note = draft.note.trim();
    final tags = normalizeTags(draft.tags);
    final after = switch (before) {
      Income() => before.copyWith(
        amount: draft.amount,
        fxToMain: fxToMain,
        occurredOn: draft.occurredOn,
        occurredAt: occurredAt,
        account: accountRef,
        categoryId: draft.categoryId,
        note: note,
        tags: tags,
        eventId: draft.eventId,
      ),
      Expense() => before.copyWith(
        amount: draft.amount,
        fxToMain: fxToMain,
        occurredOn: draft.occurredOn,
        occurredAt: occurredAt,
        account: accountRef,
        categoryId: draft.categoryId,
        note: note,
        tags: tags,
        eventId: draft.eventId,
      ),
      Transfer() => before,
    };
    if (validateTransaction(after).isErr) {
      return const Err(InvalidDataFailure());
    }
    final change = zoneEdit == ZoneEdit.move
        ? TransactionChange.move(
            before: before,
            after: after,
            overTombstone: snapshot.movedTransactionIds.contains(after.id),
          )
        : TransactionChange.update(before: before, after: after, via: via);
    final result = await _writer.write([
      LedgerOperation(
        change,
        companions: attachmentChangesOf(
          snapshot,
          after.id,
          draft.attachments,
          moves: zoneEdit == ZoneEdit.move,
        ),
      ),
    ]);
    return switch (result) {
      Err(:final error) => Err(error),
      Ok(:final value) => Ok(
        RecordTransaction._written(value, after.id) ?? after,
      ),
    };
  }

  /// The account [id] when an income or expense may use it: a pickable
  /// account ([pickableAccount]), or the account the transaction is on now
  /// ([kept]) as long as it is not deleted.
  static Account? _entryAccount(
    LedgerSnapshot snapshot,
    String id,
    AccountRef kept,
  ) {
    final pickable = pickableAccount(snapshot, id);
    if (pickable != null) return pickable;
    if (kept case Owned(:final accountId) when accountId == id) {
      final account = snapshot.account(id);
      if (account != null && account.deletedAt == null) return account;
    }
    return null;
  }
}

/// Soft-deletes a stored income or expense; it goes to the trash, where
/// [RestoreTransaction] brings it back within [restoreWindow].
///
/// [InvalidDataFailure], with nothing written, when it is a transfer
/// ([DeleteTransfer] deletes those, with their fee) or already deleted.
final class DeleteTransaction {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Deletes [transaction] (as stored).
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required Transaction transaction,
    String? via,
  }) async {
    if (transaction is Transfer || transaction.deletedAt != null) {
      return const Err(InvalidDataFailure());
    }
    final result = await _writer.write([
      LedgerOperation(TransactionChange.delete(transaction, via: via)),
    ]);
    return switch (result) {
      Err(:final error) => Err(error),
      Ok() => const Ok(null),
    };
  }
}

/// Restores a deleted income or expense from the trash.
///
/// [InvalidDataFailure], with nothing written, when it is a transfer
/// ([RestoreTransfer] restores those, with their fee), is not deleted, or
/// its restore window is over at `now` ([canRestore]).
final class RestoreTransaction {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Restores [transaction] (as stored).
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required Transaction transaction,
    required DateTime now,
  }) async {
    if (transaction is Transfer || !canRestore(transaction, now)) {
      return const Err(InvalidDataFailure());
    }
    final result = await _writer.write([
      LedgerOperation(TransactionChange.restore(transaction)),
    ]);
    return switch (result) {
      Err(:final error) => Err(error),
      Ok() => const Ok(null),
    };
  }
}

/// Whether user [uid] may edit, delete or restore [tx]: not when one of its
/// sides is a private fund alias (`PrivateFundOf`) and someone else created
/// it (the rules' `creatorOrFundHolder`). The fund's owner sees their own
/// pinned side as the fund itself, so they may (Story 6.3); a side still
/// waiting for its pin is blocked until it is pinned. The role is checked
/// apart.
bool canChangeTransaction(Transaction tx, String uid) {
  final sides = switch (tx) {
    Income(:final account) || Expense(:final account) => [account],
    Transfer(:final from, :final to) => [from, to],
  };
  return !sides.any((side) => side is PrivateFundOf) || tx.createdBy == uid;
}

/// Every transaction use case (Stories 3.8, 3.9, 3.11, 3.13, 6.3 and 6.5),
/// on one writer.
final class TransactionUseCases {
  /// Creates the use cases writing through [writer] for the signed-in user
  /// [uid] holding membership [membershipId] (when known); [newId] makes the
  /// IDs of new transactions (UUID v7 by default).
  new(
    LedgerWriter writer, {
    String Function()? newId,
    String? membershipId,
    String? uid,
  }) : record = RecordTransaction(writer, newId: newId),
       update = UpdateTransaction(writer, uid: uid),
       delete = DeleteTransaction(writer),
       restore = RestoreTransaction(writer),
       recordTransfer = RecordTransfer(
         writer,
         newId: newId,
         membershipId: membershipId,
       ),
       updateTransfer = UpdateTransfer(
         writer,
         membershipId: membershipId,
         uid: uid,
       ),
       deleteTransfer = DeleteTransfer(writer),
       restoreTransfer = RestoreTransfer(writer),
       repinTransfer = RepinTransfer(writer),
       adjustBalance = AdjustBalance(writer, newId: newId);

  /// See [RecordTransaction].
  final RecordTransaction record;

  /// See [UpdateTransaction].
  final UpdateTransaction update;

  /// See [DeleteTransaction].
  final DeleteTransaction delete;

  /// See [RestoreTransaction].
  final RestoreTransaction restore;

  /// See [RecordTransfer].
  final RecordTransfer recordTransfer;

  /// See [UpdateTransfer].
  final UpdateTransfer updateTransfer;

  /// See [DeleteTransfer].
  final DeleteTransfer deleteTransfer;

  /// See [RestoreTransfer].
  final RestoreTransfer restoreTransfer;

  /// See [RepinTransfer].
  final RepinTransfer repinTransfer;

  /// See [AdjustBalance].
  final AdjustBalance adjustBalance;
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
