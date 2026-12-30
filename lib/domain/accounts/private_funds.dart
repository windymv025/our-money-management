import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/currency_code.dart';

// The rules of the default receiving fund (Quỹ nhận mặc định, Story 6.1),
// in one place: after every write of the account use cases, there is
// exactly one valid default while the member has a live private fund that
// is not archived, and an archived or deleted fund is never the default.

/// Whether [account] is a private account ("Tài khoản riêng"): only its
/// holder sees it. The code keeps the name "private fund" from when it could
/// only be of type [AccountType.fund]; since 31/12/2026 it may have any type
/// of [privateAccountTypes].
bool isPrivateFund(Account account) =>
    account.visibility is PrivateVisibility;

/// The types a private account may have. Cards need a shared account next to
/// them; gold is kept in a private account of type [AccountType.fund].
const Set<AccountType> privateAccountTypes = {
  AccountType.cash,
  AccountType.bank,
  AccountType.eWallet,
  AccountType.fund,
  AccountType.loan,
  AccountType.overdraft,
  AccountType.savings,
  AccountType.investment,
  AccountType.insurance,
  AccountType.realEstate,
  AccountType.lent,
  AccountType.borrowed,
};

/// The types of private account that money of other members may go into.
const Set<AccountType> receivingAccountTypes = {
  AccountType.cash,
  AccountType.bank,
  AccountType.eWallet,
  AccountType.fund,
  AccountType.savings,
};

/// Whether [account] is a private account that can be the default receiving
/// one, archived or not: money of [receivingAccountTypes], in the main
/// currency (an account in another one keeps its rate in
/// [Account.initialFxToMain], and gold counts gold).
bool canReceivePrivateTransfers(Account account) =>
    isPrivateFund(account) &&
    receivingAccountTypes.contains(account.type) &&
    account.initialFxToMain == null &&
    !isGoldFund(account);

/// Whether [account] counts gold: a private fund in a gold code (Story
/// 16.2). It never takes transfers by default, so it is never the default
/// receiving fund.
bool isGoldFund(Account account) => isGoldCode(account.currency);

/// The live private funds of [snapshot], in display order
/// ([liveAccountsInOrder]), archived ones included. The snapshot holds the
/// funds of the signed-in member only.
List<Account> ownPrivateFunds(LedgerSnapshot snapshot) => [
  for (final account in liveAccountsInOrder(snapshot))
    if (isPrivateFund(account)) account,
];

/// The fund the zone document of [snapshot] names as the default receiving
/// fund, when it is a live private fund that is not archived; otherwise
/// `null` (no zone document, no fund named, or a fund that is no longer
/// valid).
Account? receivingFundOf(LedgerSnapshot snapshot) {
  final fundId = snapshot.privateZone?.defaultReceivingFundId;
  if (fundId == null) return null;
  final fund = snapshot.account(fundId);
  if (fund == null ||
      fund.deletedAt != null ||
      fund.hidden ||
      !canReceivePrivateTransfers(fund)) {
    return null;
  }
  return fund;
}

/// The private funds that may be the default receiving fund: live, not
/// archived, in display order, without [excludeId].
List<Account> receivingCandidates(
  LedgerSnapshot snapshot, {
  String? excludeId,
}) => [
  for (final fund in ownPrivateFunds(snapshot))
    if (!fund.hidden &&
        canReceivePrivateTransfers(fund) &&
        fund.id != excludeId)
      fund,
];
