// Balance adjustment (Story 3.13, FR-8; Story 6.2, D-1): the owner brings
// the balance of a shared money account in line with the bank, and the
// owner of a private fund (an editor too) does the same for their own fund,
// by recording the difference as an income or an expense with
// `origin = adjustment`. An adjustment of a private fund lands in its
// owner's private zone, like any transaction on it (the writer picks the
// zone).

import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_resolution.dart';
import 'package:our_money/domain/categories/category_use_cases.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/balances.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

export 'package:our_money/domain/categories/category_resolution.dart'
    show adjustmentCategoryId;

/// What an adjustment of [account] to [actual] records: [actual] minus the
/// balance now ([accountBalance], every transaction counted); `null` when
/// [actual] is in another currency than the account.
Money? adjustmentDifference(
  LedgerSnapshot snapshot,
  Account account,
  Money actual,
) {
  if (actual.currency != account.currency) return null;
  final balance = accountBalance(account, snapshot);
  return Money(actual.minor - balance.minor, account.currency);
}

/// Records the difference between the balance of an account and the
/// `actual` balance entered (the screen checks the role: the owner for a
/// shared account, the fund's owner for their own private fund): an income
/// when the balance goes up, an expense when it goes down, of the
/// difference as an amount above zero, with `origin = adjustment`, on
/// `today` at `now`, without note or tag.
///
/// It is filed under the hidden category [adjustmentCategoryId] of its
/// kind. When `canManageCategories` is true (the owner), that category is
/// created (named `categoryName`, hidden, last at the top level) in a write
/// of its own just before the transaction when the ledger does not have it,
/// restored the same way when it is deleted, and used as it is otherwise
/// (even renamed or shown).
///
/// When `canManageCategories` is false (an editor adjusting their own
/// private fund), no category is written at all: the Rules let only the
/// owner write categories, and a refused category write would block the
/// adjustment. The transaction still carries the fixed category ID: the
/// owner's first adjustment creates the real category with that same ID,
/// and until then the book labels the row "Điều chỉnh số dư" by its
/// `adjustment` origin.
///
/// [InvalidDataFailure], with nothing written, when the account is missing,
/// deleted or a debit card, `actual` is in another currency, or the
/// difference is zero or larger than [maxMinorAmount].
final class AdjustBalance {
  /// Creates the use case writing through [_writer]; [newId] makes the IDs
  /// of new transactions (UUID v7 by default).
  const new(this._writer, {this._newId});

  final LedgerWriter _writer;
  final String Function()? _newId;

  /// Adjusts account [accountId] of household [householdId] to [actual]
  /// and returns the transaction as written. [fxToMain] is the current rate
  /// of an account that is not in the main currency, stored with the
  /// adjustment; with [mainCurrency], an account in another currency needs
  /// it ([InvalidDataFailure] otherwise).
  Future<Result<Transaction, Failure>> call({
    required LedgerSnapshot snapshot,
    required String householdId,
    required String accountId,
    required Money actual,
    required CalendarDay today,
    required DateTime now,
    required String categoryName,
    required bool canManageCategories,
    String? fxToMain,
    String? mainCurrency,
  }) async {
    final account = snapshot.account(accountId);
    if (account == null ||
        account.deletedAt != null ||
        account.type == AccountType.debitCard) {
      return const Err(InvalidDataFailure());
    }
    final difference = adjustmentDifference(snapshot, account, actual);
    if (difference == null ||
        difference.minor == 0 ||
        difference.minor > maxMinorAmount ||
        difference.minor < -maxMinorAmount) {
      return const Err(InvalidDataFailure());
    }
    final kind = difference.minor > 0
        ? CategoryKind.income
        : CategoryKind.expense;
    final categoryId = adjustmentCategoryId(householdId, kind);
    final amount = Money(difference.minor.abs(), account.currency);
    // An account in another currency or in gold keeps the price of the day
    // on the adjustment, like any entry on it.
    final rate = fxToMain == null ? null : normalizeRateInput(fxToMain);
    // Without a price an adjustment in another currency or in gold would
    // have no value: refused when the main currency is known.
    if (mainCurrency != null &&
        account.currency != mainCurrency &&
        rate == null) {
      return const Err(InvalidDataFailure());
    }
    final id = (_newId ?? newId)();
    final occurredAt = now.toUtc();
    // The writer stamps who and when; these only fill the fields.
    final transaction = kind == CategoryKind.income
        ? Transaction.income(
            id: id,
            amount: amount,
            occurredOn: today,
            occurredAt: occurredAt,
            account: AccountRef.owned(account.id),
            categoryId: categoryId,
            createdBy: '',
            createdAt: occurredAt,
            updatedBy: '',
            editedAt: occurredAt,
            fxToMain: rate,
            origin: TransactionOrigin.adjustment,
          )
        : Transaction.expense(
            id: id,
            amount: amount,
            occurredOn: today,
            occurredAt: occurredAt,
            account: AccountRef.owned(account.id),
            categoryId: categoryId,
            createdBy: '',
            createdAt: occurredAt,
            updatedBy: '',
            editedAt: occurredAt,
            fxToMain: rate,
            origin: TransactionOrigin.adjustment,
          );
    if (validateTransaction(transaction).isErr) {
      return const Err(InvalidDataFailure());
    }
    final stored = snapshot.category(categoryId);
    final LedgerChange? categoryChange = switch (stored) {
      _ when !canManageCategories => null,
      null => CategoryChange.create(
        Category(
          id: categoryId,
          name: categoryName.trim(),
          kind: kind,
          sortOrder: nextCategoryOrder(snapshot, kind, null),
          hidden: true,
        ),
      ),
      Category(deletedAt: _?) => CategoryChange.restore(stored),
      _ => null,
    };
    // The category goes in its own write: when two devices create (or
    // restore) it at once, only that batch is refused, never the
    // transaction with it.
    if (categoryChange != null) {
      final written = await _writer.write([LedgerOperation(categoryChange)]);
      if (written case Err(:final error)) return Err(error);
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
