import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/event_scope.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// The income and the expense of [snapshot] from [from] to [to] (both
/// days included, by `occurredOn` only, AD-9), in minor units of
/// [mainCurrency] (Story 3.9, FR-24): the sum of [incomeExpenseShare] of
/// every transaction in that range. With [excludeAdjustments] (the reports'
/// "Loại Giao dịch điều chỉnh khỏi Thu/Chi", Story 4.7), balance
/// adjustments are left out.
///
/// Computed every time, never stored (AD-11).
({int income, int expense}) incomeExpenseTotals(
  LedgerSnapshot snapshot, {
  required CalendarDay from,
  required CalendarDay to,
  required String mainCurrency,
  bool excludeAdjustments = false,
  EventScope eventScope = EventScope.all,
}) {
  var income = 0;
  var expense = 0;
  for (final transaction in snapshot.transactions) {
    final day = transaction.occurredOn;
    if (day.compareTo(from) < 0 || day.compareTo(to) > 0) continue;
    final share = incomeExpenseShare(
      transaction,
      snapshot,
      mainCurrency,
      excludeAdjustments: excludeAdjustments,
      eventScope: eventScope,
    );
    if (share == null) continue;
    income += share.income;
    expense += share.expense;
  }
  return (income: income, expense: expense);
}

/// What [transaction] adds to the income and the expense totals, in minor
/// units of [mainCurrency], or `null` when it adds nothing. The one rule of
/// the totals of a period ([incomeExpenseTotals]) and of a day of the book
/// (`bookDays`):
///
/// - only a transaction that shows counts ([ledgerVisibility]): not
///   deleted, not on a deleted account, not the fee of a deleted transfer;
/// - a transfer counts only as an expense, in full, when its destination
///   counts it so ([transferCountsAsExpense], FR-50); otherwise it never
///   counts;
/// - an income adds to `income`, an expense (a transfer fee too) to
///   `expense`; a negative amount (a refund) takes off as it is;
/// - an amount in another currency is converted at its `fxToMain`
///   ([convertMoney]); without a valid rate it is left out;
/// - with [excludeAdjustments] (only the reports pass it, Story 4.7), a
///   balance adjustment ([TransactionOrigin.adjustment]) adds nothing;
/// - with an [eventScope] (only the reports pass it, Story 15.3), a
///   transaction the scope does not keep adds nothing.
({int income, int expense})? incomeExpenseShare(
  Transaction transaction,
  LedgerSnapshot snapshot,
  String mainCurrency, {
  bool excludeAdjustments = false,
  EventScope eventScope = EventScope.all,
}) {
  if (excludeAdjustments &&
      transaction.origin == TransactionOrigin.adjustment) {
    return null;
  }
  if (!eventScope.keeps(transaction)) return null;
  if (!ledgerVisibility(transaction, snapshot).isShown) return null;
  if (transaction is Transfer &&
      !transferCountsAsExpense(transaction, snapshot)) {
    return null;
  }
  final minor = _inMain(transaction, mainCurrency);
  if (minor == null) return null;
  return switch (transaction) {
    Income() => (income: minor, expense: 0),
    Expense() || Transfer() => (income: 0, expense: minor),
  };
}

/// Whether [transfer] counts as an expense (Story 7.7, FR-50): its
/// destination is a live account of the snapshot with "Chuyển khoản tính
/// như Chi" on. A transfer out of such an account never counts, and nothing
/// is ever counted as income.
bool transferCountsAsExpense(Transfer transfer, LedgerSnapshot snapshot) {
  final to = transfer.to;
  if (to is! Owned) return false;
  final account = snapshot.account(to.accountId);
  return account != null &&
      account.deletedAt == null &&
      account.transferAsExpense;
}

/// The amount of [transaction] in minor units of [mainCurrency], or `null`
/// when it is in another currency without a valid rate.
int? _inMain(Transaction transaction, String mainCurrency) {
  final amount = transaction.amount;
  if (amount.currency == mainCurrency) return amount.minor;
  final rate = transaction.fxToMain;
  if (rate == null) return null;
  return switch (convertMoney(amount, rate: rate, toCurrency: mainCurrency)) {
    Ok(:final Money value) => value.minor,
    Err() => null,
  };
}
