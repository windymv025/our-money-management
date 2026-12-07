import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';

/// What the book carries into the period that starts on [periodStart]
/// ("Chuyển từ Kỳ trước", FR-54): the remaining (income minus expense,
/// [incomeExpenseShare]) of every transaction of [snapshot] before that day,
/// in minor units of [mainCurrency]. It is the remaining of each earlier
/// period added up, so it already holds what earlier periods carried.
///
/// The chain starts at the first period that has a transaction in the
/// household (the earliest day of a transaction that shows), even when
/// carry-over was turned on later; `null` when no transaction that shows
/// lies before [periodStart], so the first period has no row. Only what the
/// viewer may see is counted ([ledgerVisibility]); transfers follow the rule
/// of the totals (FR-25, FR-50).
///
/// Computed every time, never stored (AD-11).
int? carryOverInto(
  LedgerSnapshot snapshot, {
  required CalendarDay periodStart,
  required String mainCurrency,
}) {
  var started = false;
  var remaining = 0;
  for (final transaction in snapshot.transactions) {
    if (transaction.occurredOn.compareTo(periodStart) >= 0) continue;
    if (!ledgerVisibility(transaction, snapshot).isShown) continue;
    started = true;
    final share = incomeExpenseShare(transaction, snapshot, mainCurrency);
    if (share != null) remaining += share.income - share.expense;
  }
  return started ? remaining : null;
}
