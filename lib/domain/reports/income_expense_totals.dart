import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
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
/// - a transfer never counts (a transfer "counted as an expense", FR-50,
///   comes in Epic 7);
/// - an income adds to `income`, an expense (a transfer fee too) to
///   `expense`; a negative amount (a refund) takes off as it is;
/// - an amount in another currency is converted at its `fxToMain`
///   ([convertMoney]); without a valid rate it is left out;
/// - with [excludeAdjustments] (only the reports pass it, Story 4.7), a
///   balance adjustment ([TransactionOrigin.adjustment]) adds nothing.
({int income, int expense})? incomeExpenseShare(
  Transaction transaction,
  LedgerSnapshot snapshot,
  String mainCurrency, {
  bool excludeAdjustments = false,
}) {
  if (transaction is Transfer) return null;
  if (excludeAdjustments &&
      transaction.origin == TransactionOrigin.adjustment) {
    return null;
  }
  if (!ledgerVisibility(transaction, snapshot).isShown) return null;
  final minor = _inMain(transaction, mainCurrency);
  if (minor == null) return null;
  return switch (transaction) {
    Income() => (income: minor, expense: 0),
    Expense() => (income: 0, expense: minor),
    Transfer() => null,
  };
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
