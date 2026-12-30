import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';

/// Turns shared money accounts into private funds (FR-7, FR-13): the
/// `moveAccountToPrivate` Command.
///
/// The fund belongs to the owner who asks. Its incomes and expenses, past
/// ones too, are then theirs alone; the other members keep only its
/// transfers with shared accounts, labelled "Quỹ riêng".
abstract interface class AccountPrivatizer {
  /// Moves [account]. `NetworkRequiredFailure` offline.
  Future<Result<void, Failure>> moveToPrivate(Account account);
}

/// Whether [account] can become a private fund: a live shared account that
/// can become a fund ([typesAfterEdit]), with no credit card paid from it,
/// since a shared card cannot be paid from a private fund.
bool canMoveToPrivate(LedgerSnapshot snapshot, Account account) =>
    account.deletedAt == null &&
    account.visibility is! PrivateVisibility &&
    typesAfterEdit(snapshot, account).contains(AccountType.fund) &&
    !snapshot.accounts.any(
      (other) => other.purgedAt == null && other.payingAccountId == account.id,
    );
