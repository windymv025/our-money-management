import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/transactions/account_ref.dart';

/// The balance of every account in [snapshot], by account ID (FR-7).
///
/// A balance is the initial balance plus every [balanceContribution] to the
/// account in the account's currency; a contribution in another currency is
/// left out (multi-currency accounts come in Epic 7). Balances are always
/// computed, never stored (AD-11).
Map<String, Money> accountBalances(LedgerSnapshot snapshot) {
  final totals = <String, int>{
    for (final account in snapshot.accounts)
      account.id: account.initialBalance.minor,
  };
  for (final transaction in snapshot.transactions) {
    final contribution = balanceContribution(transaction, snapshot);
    for (final MapEntry(:key, :value) in contribution.entries) {
      if (key case Owned(:final accountId)) {
        final account = snapshot.account(accountId);
        if (account != null && account.currency == value.currency) {
          totals[accountId] = totals[accountId]! + value.minor;
        }
      }
    }
  }
  return {
    for (final account in snapshot.accounts)
      account.id: Money(totals[account.id]!, account.currency),
  };
}

/// The balance of [account]: its initial balance plus every
/// [balanceContribution] to it in [snapshot], in its currency.
Money accountBalance(Account account, LedgerSnapshot snapshot) {
  final key = AccountRef.owned(account.id);
  var total = account.initialBalance.minor;
  for (final transaction in snapshot.transactions) {
    final money = balanceContribution(transaction, snapshot)[key];
    if (money != null && money.currency == account.currency) {
      total += money.minor;
    }
  }
  return Money(total, account.currency);
}
