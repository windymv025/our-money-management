// Where an edited transaction is stored (Stories 6.2 and 6.5, AD-3, AD-4,
// AD-22): the one place the domain decides whether editing a transaction
// onto some accounts keeps where it is stored ([keepsZone]), moves it
// between the shared book and the signed-in member's private zone, or is
// refused ([zoneEditOf]). It matches the writer's planner
// (`ledger_write_plan.dart`: `_Placement.keepsZoneOf` and the checks of a
// `TransactionChange.move`), so the record form (S11) offers only edits the
// writer takes, and the update use cases refuse the others before writing.
// Changing the fund behind a `pf:` side of a transfer that stays in the
// shared book is a `repin` (Story 6.3), never an edit.

import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transfer_fee.dart';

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

/// What an edit does to where a transaction is stored ([zoneEditOf]).
enum ZoneEdit {
  /// It stays where it is: an update.
  keep,

  /// It moves between the shared book and the signed-in member's private
  /// zone (AD-22, Story 6.5): `TransactionChange.move`.
  move,

  /// The writer would not take it.
  refused,
}

/// Whether [transaction] is stored in the signed-in member's private zone
/// (AD-3): an income or expense on an own private fund ([isOwnPrivate]), a
/// transfer between two own private funds. A `PrivateFundOf` side is never
/// in it.
bool inOwnPrivateZone(LedgerSnapshot snapshot, Transaction transaction) {
  bool mine(AccountRef side) =>
      side is Owned && isOwnPrivate(snapshot, side.accountId);
  return switch (transaction) {
    Income(:final account) || Expense(:final account) => mine(account),
    Transfer(:final from, :final to) => mine(from) && mine(to),
  };
}

/// What editing [before] onto [accountId] and [toAccountId] (as for
/// [keepsZone]) does to where it is stored, for the signed-in user [uid]:
///
/// - [ZoneEdit.keep] when [keepsZone];
/// - otherwise [ZoneEdit.move] when the edit moves it between the shared
///   book and the user's private zone and the user may move it: they
///   created it ([uid] is `createdBy`), it is live, not a balance
///   adjustment or a transfer fee (a fee follows its transfer), and no side
///   is `PrivateFundOf` (another member's fund, or an own fund not pinned
///   yet). For an income or expense, its account goes from a shared
///   account to an own private fund or back. For a transfer, it goes from
///   two own private funds (the private zone) to at least one shared
///   account (the shared book, the own side as `pf:`) or back; into the
///   shared book with an own side, the stored transfer side of the
///   transfer, if any, must be of that same side (source or destination;
///   [moveSideChangeOf] writes or moves it); and when its live fee changes
///   zone with the source, the user created the fee too;
/// - [ZoneEdit.refused] otherwise, among them an edit that keeps the zone
///   but adds, drops or changes a `pf:` side of a transfer of the shared
///   book.
ZoneEdit zoneEditOf(
  LedgerSnapshot snapshot,
  Transaction before, {
  required String? uid,
  required String? accountId,
  String? toAccountId,
}) {
  if (keepsZone(
    snapshot,
    before,
    accountId: accountId,
    toAccountId: toAccountId,
  )) {
    return ZoneEdit.keep;
  }
  if (uid == null ||
      before.createdBy != uid ||
      before.deletedAt != null ||
      before.origin == TransactionOrigin.adjustment ||
      before.origin == TransactionOrigin.fee) {
    return ZoneEdit.refused;
  }
  bool mine(String id) => isOwnPrivate(snapshot, id);
  switch (before) {
    case Income(:final account) || Expense(:final account):
      // Not kept with an account: its zone changes.
      return account is Owned ? ZoneEdit.move : ZoneEdit.refused;
    case Transfer(:final from, :final to):
      if (from is! Owned || to is! Owned) return ZoneEdit.refused;
      final newFrom = accountId ?? from.accountId;
      final newTo = toAccountId ?? to.accountId;
      if (newFrom == newTo) return ZoneEdit.refused;
      final wasPrivate = inOwnPrivateZone(snapshot, before);
      final nowPrivate = mine(newFrom) && mine(newTo);
      // The same zone with another `pf:` side: not an edit (Story 6.5
      // leaves it out).
      if (wasPrivate == nowPrivate) return ZoneEdit.refused;
      if (!nowPrivate) {
        final side = mine(newFrom)
            ? FundSide.source
            : (mine(newTo) ? FundSide.dest : null);
        final pin = snapshot.transferSides[before.id];
        if (side != null && pin != null && pin.side != side) {
          return ZoneEdit.refused;
        }
      }
      final fee = storedTransferFee(snapshot, before.id);
      if (fee != null &&
          fee.deletedAt == null &&
          fee.createdBy != uid &&
          inOwnPrivateZone(snapshot, fee) != mine(newFrom)) {
        return ZoneEdit.refused;
      }
      return ZoneEdit.move;
  }
}

/// The transfer side a move of [after] into the shared book goes with
/// (Story 6.5): for a transfer with exactly one side on an own private
/// fund, a pin of that side and fund when the snapshot has none
/// ([TransferSideChange.create]), a repin of the stored pin of that side
/// to the fund when it is on another one ([TransferSideChange.repin]);
/// `null` when the stored pin is right, for a transfer with no own side or
/// two, and for anything but a transfer. A stored pin of the other side is
/// [zoneEditOf]'s to refuse; this returns `null` for it.
TransferSideChange? moveSideChangeOf(
  LedgerSnapshot snapshot,
  Transaction after,
) {
  if (after is! Transfer) return null;
  bool mine(AccountRef side) =>
      side is Owned && isOwnPrivate(snapshot, side.accountId);
  final fromMine = mine(after.from);
  final toMine = mine(after.to);
  if (fromMine == toMine) return null;
  final side = fromMine ? FundSide.source : FundSide.dest;
  final fundId = ((fromMine ? after.from : after.to) as Owned).accountId;
  final stored = snapshot.transferSides[after.id];
  if (stored == null) {
    return TransferSideChange.create(
      TransferSidePin(
        transactionId: after.id,
        side: side,
        fundId: fundId,
        createdBy: '',
        createdAt: after.createdAt,
      ),
    );
  }
  if (stored.side != side || stored.fundId == fundId) return null;
  return TransferSideChange.repin(
    before: stored,
    after: stored.repinned(fundId: fundId),
  );
}
