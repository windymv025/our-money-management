import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// The expense of one account over a range (the book's "Tổng kết", FR-25):
/// what its expenses add to the expense total.
@immutable
final class AccountExpense {
  /// Creates the expense of [account].
  const new(this.account, this.expense);

  /// The account the expenses were recorded on.
  final AccountRef account;

  /// The expense, in minor units of the main currency; negative when
  /// refunds outweigh it.
  final int expense;

  @override
  bool operator ==(Object other) =>
      other is AccountExpense &&
      other.account == account &&
      other.expense == expense;

  @override
  int get hashCode => Object.hash(account, expense);

  // An amount is kept out of logs.
  @override
  String toString() => 'AccountExpense($account)';
}

/// The expense of each account of [snapshot] from [from] to [to] (both days
/// included, by `occurredOn` only, AD-9), in minor units of [mainCurrency]
/// (FR-25, FR-24).
///
/// - Every expense adds exactly its [incomeExpenseShare] (so only one that
///   shows, converted at its `fxToMain`, left out without a valid rate) to
///   its own account (`Expense.account`): a transfer fee to the source of
///   the transfer, a debit card's expense to the card, not its linked
///   account. A transfer adds to no account, except one counted as an
///   expense ([transferCountsAsExpense], Story 7.7), which adds to its
///   source account. So the rows add up to the expense of
///   `incomeExpenseTotals`.
/// - An account has a row when at least one of its expenses counts, even
///   when they add up to 0 or less; a hidden account too.
/// - Rows go by group (groups in order, then no group), then by order
///   within the group, a hidden account at its place in its group
///   ([liveAccountsInOrder]); then the accounts the snapshot does not
///   have, then the private funds of other members, each by ID.
///
/// Computed every time, never stored (AD-11).
List<AccountExpense> expenseByAccount(
  LedgerSnapshot snapshot, {
  required CalendarDay from,
  required CalendarDay to,
  required String mainCurrency,
}) {
  final byAccount = <AccountRef, int>{};
  for (final transaction in snapshot.transactions) {
    final AccountRef side;
    switch (transaction) {
      case Expense(:final account):
        side = account;
      // Counted as an expense (Story 7.7): the source pays.
      case Transfer(:final from)
          when transferCountsAsExpense(transaction, snapshot):
        side = from;
      default:
        continue;
    }
    final day = transaction.occurredOn;
    if (day.compareTo(from) < 0 || day.compareTo(to) > 0) continue;
    final share = incomeExpenseShare(transaction, snapshot, mainCurrency);
    if (share == null) continue;
    byAccount.update(
      side,
      (sum) => sum + share.expense,
      ifAbsent: () => share.expense,
    );
  }
  if (byAccount.isEmpty) return const [];
  final rows = <AccountExpense>[];
  for (final account in liveAccountsInOrder(snapshot)) {
    final expense = byAccount.remove(AccountRef.owned(account.id));
    if (expense != null) {
      rows.add(AccountExpense(AccountRef.owned(account.id), expense));
    }
  }
  final missing = <String>[];
  final privateFunds = <String>[];
  for (final side in byAccount.keys) {
    switch (side) {
      case Owned(:final accountId):
        missing.add(accountId);
      case PrivateFundOf(:final membershipId):
        privateFunds.add(membershipId);
    }
  }
  missing.sort();
  privateFunds.sort();
  return [
    ...rows,
    for (final id in missing)
      AccountExpense(AccountRef.owned(id), byAccount[AccountRef.owned(id)]!),
    for (final id in privateFunds)
      AccountExpense(
        AccountRef.privateFundOf(id),
        byAccount[AccountRef.privateFundOf(id)]!,
      ),
  ];
}
