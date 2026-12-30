import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// The accounts deleting account [accountId] deletes (Story 3.16): the
/// account itself, then, for a bank account, the live debit cards linked to
/// it, in display order. A card has no balance of its own: its expenses
/// count on its bank, so it goes with it. Empty when [snapshot] does not
/// have the account.
List<Account> deletionGroupOf(LedgerSnapshot snapshot, String accountId) {
  final account = snapshot.account(accountId);
  if (account == null) return const [];
  return List.unmodifiable([
    account,
    if (account.type == AccountType.bank)
      for (final other in liveAccountsInOrder(snapshot))
        if (other.type == AccountType.debitCard &&
            other.linkedAccountId == accountId &&
            other.id != accountId)
          other,
  ]);
}

/// What deleting an account changes, for its confirm dialog (S25,
/// Story 3.16).
@immutable
final class AccountDeletionImpact {
  /// Creates an impact.
  new({
    required this.transactionCount,
    required List<AccountRef> transferSides,
    required List<Account> linkedCards,
  }) : transferSides = List.unmodifiable(transferSides),
       linkedCards = List.unmodifiable(linkedCards);

  /// The shown transactions with a side in the deleted accounts: incomes,
  /// expenses (fees included) and transfers.
  final int transactionCount;

  /// The other sides, each once, of the shown transfers with exactly one
  /// side in the deleted accounts: those transfers keep showing and
  /// counting there. Live accounts in display order, then the private
  /// funds of other members.
  final List<AccountRef> transferSides;

  /// The debit cards deleted with the account.
  final List<Account> linkedCards;

  @override
  bool operator ==(Object other) =>
      other is AccountDeletionImpact &&
      other.transactionCount == transactionCount &&
      _sameList(other.transferSides, transferSides) &&
      _sameList(other.linkedCards, linkedCards);

  @override
  int get hashCode => Object.hash(
    transactionCount,
    Object.hashAll(transferSides),
    Object.hashAll(linkedCards),
  );

  // No names, no amounts: it may end up in a log.
  @override
  String toString() =>
      'AccountDeletionImpact($transactionCount transactions, '
      '${transferSides.length} transfer sides, '
      '${linkedCards.length} linked cards)';
}

bool _sameList<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// What deleting account [accountId] of [snapshot] changes: see
/// [AccountDeletionImpact]. Only shown transactions ([ledgerVisibility])
/// count.
AccountDeletionImpact accountDeletionImpact(
  LedgerSnapshot snapshot,
  String accountId,
) {
  final group = deletionGroupOf(snapshot, accountId);
  final ids = {for (final account in group) account.id};
  bool inGroup(AccountRef side) =>
      side is Owned && ids.contains(side.accountId);

  var count = 0;
  final ownedSides = <String>{};
  final fundSides = <String>{};
  for (final transaction in snapshot.transactions) {
    if (!ledgerVisibility(transaction, snapshot).isShown) continue;
    switch (transaction) {
      case Income(:final account) || Expense(:final account):
        if (inGroup(account)) count++;
      case Transfer(:final from, :final to):
        final fromIn = inGroup(from);
        final toIn = inGroup(to);
        if (!fromIn && !toIn) continue;
        count++;
        if (fromIn == toIn) continue;
        switch (fromIn ? to : from) {
          case Owned(:final accountId):
            ownedSides.add(accountId);
          case PrivateFundOf(:final membershipId):
            fundSides.add(membershipId);
        }
    }
  }
  return AccountDeletionImpact(
    transactionCount: count,
    transferSides: [
      for (final account in liveAccountsInOrder(snapshot))
        if (ownedSides.contains(account.id)) AccountRef.owned(account.id),
      for (final membershipId in fundSides.toList()..sort())
        AccountRef.privateFundOf(membershipId),
    ],
    linkedCards: group.skip(1).toList(),
  );
}

/// The deleted accounts of [snapshot], as the deleted accounts screen (S28)
/// lists them: shared accounts and the signed-in member's own private funds
/// (Story 6.1; the snapshot never has anyone else's), the latest deleted
/// first, then by (`sortOrder`, name, id). An account deleted for good is
/// not listed.
List<Account> deletedAccounts(LedgerSnapshot snapshot) =>
    snapshot.accounts
        .where(
          (account) => account.deletedAt != null && account.purgedAt == null,
        )
        .toList()
      ..sort((a, b) {
        final byDeletion = b.deletedAt!.compareTo(a.deletedAt!);
        return byDeletion != 0 ? byDeletion : compareAccounts(a, b);
      });

/// What deleting the deleted account [account] for good erases: its own
/// incomes and expenses and those of the deleted debit cards linked to it.
/// Transfers stay, so they do not count.
int purgedTransactionCount(LedgerSnapshot snapshot, Account account) {
  final ids = {
    account.id,
    for (final other in snapshot.accounts)
      if (other.linkedAccountId == account.id && other.deletedAt != null)
        other.id,
  };
  var count = 0;
  for (final transaction in snapshot.transactions) {
    if (transaction.deletedAt != null) continue;
    switch (transaction) {
      case Income(account: Owned(:final accountId)) ||
          Expense(account: Owned(:final accountId)):
        if (ids.contains(accountId)) count++;
      case Income() || Expense() || Transfer():
    }
  }
  return count;
}

/// The deleted bank account that debit card [account] is linked to, which
/// must be restored first; `null` when there is none (the card is not a
/// debit card, its bank is live, or [snapshot] does not have it).
Account? restoreBlockerOf(LedgerSnapshot snapshot, Account account) {
  if (account.type != AccountType.debitCard) return null;
  final linkedId = account.linkedAccountId;
  if (linkedId == null) return null;
  final bank = snapshot.account(linkedId);
  return bank != null && bank.deletedAt != null ? bank : null;
}
