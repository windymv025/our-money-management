import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';

/// Deletes money accounts for good (FR-7): the `purgeAccount` Command.
///
/// The account, already deleted, leaves the deleted accounts and cannot be
/// restored; its incomes and expenses are erased. Its transfers stay, so no
/// other balance changes. A bank takes its deleted debit cards with it.
abstract interface class AccountPurger {
  /// Purges [account]. `NetworkRequiredFailure` offline.
  Future<Result<void, Failure>> purge(Account account);
}
