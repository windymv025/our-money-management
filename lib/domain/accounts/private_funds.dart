import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';

// The rules of the default receiving fund (Quỹ nhận mặc định, Story 6.1),
// in one place: after every write of the account use cases, there is
// exactly one valid default while the member has a live private fund that
// is not archived, and an archived or deleted fund is never the default.

/// Whether [account] is a private fund (a fund with [PrivateVisibility]).
bool isPrivateFund(Account account) =>
    account.type == AccountType.fund && account.visibility is PrivateVisibility;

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
      !isPrivateFund(fund)) {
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
    if (!fund.hidden && fund.id != excludeId) fund,
];
