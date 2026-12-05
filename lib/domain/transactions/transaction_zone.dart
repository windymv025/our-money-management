// The rule "an edit keeps the zone" (Story 6.2, AD-3, AD-4): the one place
// the domain decides whether editing a transaction onto some accounts keeps
// where it is stored. It matches `_Placement.keepsZoneOf` of the writer's
// planner (`ledger_write_plan.dart`), so the record form (S11) offers only
// edits the writer takes, and the update use cases refuse the others before
// writing. Moving a transaction between the shared book and a private zone
// (`move_out` / `move_in`) comes with Story 6.5, changing the fund behind a
// `pf:` side (`repin`) with Story 6.3.

import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// Whether account [id] of [snapshot] is a private fund of the signed-in
/// member: an account with [PrivateVisibility]. The snapshot holds the
/// private funds of the signed-in member only, so any such account is
/// their own. `false` for an account the snapshot does not have.
bool isOwnPrivate(LedgerSnapshot snapshot, String id) =>
    snapshot.account(id)?.visibility is PrivateVisibility;

/// Whether editing [before] onto [accountId] (the account of an income or
/// expense, the source of a transfer) and [toAccountId] (the destination of
/// a transfer) keeps where it is stored:
///
/// - income and expense: the account is a private fund of the signed-in
///   member ([isOwnPrivate]) after the edit exactly when it was before;
/// - a transfer between two of the member's own private funds: both sides
///   stay own private funds;
/// - a transfer with no own private fund: no side becomes one;
/// - a transfer with exactly one own private fund: that side keeps the
///   same fund (the same ID), and the other side does not become one;
/// - a `PrivateFundOf` side of [before] (the fund of another member, or an
///   own fund not yet resolved) stays as it is: the form leaves it empty,
///   so only a `null` side keeps it (Story 6.3 changes it).
///
/// A `null` side is one the form leaves empty: it constrains nothing (the
/// update use cases always pass both sides of a transfer).
bool keepsZone(
  LedgerSnapshot snapshot,
  Transaction before, {
  required String? accountId,
  String? toAccountId,
}) {
  bool mineNow(String? id) => id != null && isOwnPrivate(snapshot, id);
  bool mineBefore(AccountRef side) => switch (side) {
    Owned(:final accountId) => isOwnPrivate(snapshot, accountId),
    PrivateFundOf() => false,
  };
  switch (before) {
    case Income(:final account) || Expense(:final account):
      if (accountId == null) return true;
      if (account is PrivateFundOf) return false;
      return mineBefore(account) == mineNow(accountId);
    case Transfer(:final from, :final to):
      // A side another member's fund (or an own fund not resolved yet)
      // stays empty in the form.
      if (from is PrivateFundOf && accountId != null) return false;
      if (to is PrivateFundOf && toAccountId != null) return false;
      final fromMine = mineBefore(from);
      final toMine = mineBefore(to);
      bool keeps(AccountRef was, String? now) =>
          now == null || (was is Owned && was.accountId == now);
      bool notMine(String? now) => now == null || !mineNow(now);
      bool mineOrEmpty(String? now) => now == null || mineNow(now);
      if (fromMine && toMine) {
        return mineOrEmpty(accountId) && mineOrEmpty(toAccountId);
      }
      if (fromMine) return keeps(from, accountId) && notMine(toAccountId);
      if (toMine) return keeps(to, toAccountId) && notMine(accountId);
      return notMine(accountId) && notMine(toAccountId);
  }
}
