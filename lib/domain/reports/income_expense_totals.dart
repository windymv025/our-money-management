import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// The income and the expense of [snapshot] from [from] to [to] (both
/// days included, by `occurredOn` only, AD-9), in minor units of
/// [mainCurrency] (Story 3.9, FR-24).
///
/// - Only transactions that show count ([ledgerVisibility]): not deleted,
///   not on a deleted account, not the fee of a deleted transfer.
/// - Transfers never count (a transfer "counted as an expense", FR-50,
///   comes in Epic 7).
/// - An income adds to `income`, an expense (a transfer fee too) to
///   `expense`; a negative amount (a refund) takes off as it is, so
///   `expense` may be negative.
/// - An amount in another currency is converted at its `fxToMain`
///   ([convertMoney]); without a valid rate it is left out.
///
/// Computed every time, never stored (AD-11).
({int income, int expense}) incomeExpenseTotals(
  LedgerSnapshot snapshot, {
  required CalendarDay from,
  required CalendarDay to,
  required String mainCurrency,
}) {
  var income = 0;
  var expense = 0;
  for (final transaction in snapshot.transactions) {
    if (transaction is Transfer) continue;
    final day = transaction.occurredOn;
    if (day.compareTo(from) < 0 || day.compareTo(to) > 0) continue;
    if (!ledgerVisibility(transaction, snapshot).isShown) continue;
    final minor = _inMain(transaction, mainCurrency);
    if (minor == null) continue;
    switch (transaction) {
      case Income():
        income += minor;
      case Expense():
        expense += minor;
      case Transfer():
        break;
    }
  }
  return (income: income, expense: expense);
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
