// The trash (Thùng rác, S33, Story 3.11): deleted transactions stay
// restorable for 30 days. Worked out from the ledger, never stored.

import 'package:meta/meta.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transfer_fee.dart';

/// How long a deleted transaction stays restorable (AD-12).
///
/// The device counts from `deletedAt` (the clock of the deleting device at
/// the delete, the `edited_at` of that write); the rules count from
/// `server_updated_at`. When the deleting device's clock was ahead (the
/// rules take up to 5 minutes), the device window runs up to that skew
/// longer than the server's: a restore in that gap is refused by the rules
/// and the outbox reports it.
const Duration restoreWindow = Duration(days: 30);

/// Whether [tx] is deleted and may still be restored at [now].
bool canRestore(Transaction tx, DateTime now) {
  final deletedAt = tx.deletedAt;
  return deletedAt != null && now.isBefore(deletedAt.add(restoreWindow));
}

/// Whether [event] is deleted and may still be restored at [now]: within
/// [restoreWindow] of `deletedAt` (Story 15.2).
bool canRestoreEvent(Event event, DateTime now) {
  final deletedAt = event.deletedAt;
  return deletedAt != null && now.isBefore(deletedAt.add(restoreWindow));
}

/// The days left to restore [event] at [now], rounded up as
/// [restoreDaysLeft]: 30 right after the delete, 0 once the window is over
/// (or when [event] is not deleted).
int eventRestoreDaysLeft(Event event, DateTime now) {
  final deletedAt = event.deletedAt;
  if (deletedAt == null) return 0;
  final left = deletedAt.add(restoreWindow).difference(now);
  if (left <= Duration.zero) return 0;
  final days =
      (left.inMicroseconds + Duration.microsecondsPerDay - 1) ~/
      Duration.microsecondsPerDay;
  return days > restoreWindow.inDays ? restoreWindow.inDays : days;
}

/// The days left to restore [tx] at [now], rounded up: 30 right after the
/// delete, 1 with an hour left, 0 once the window is over (or when [tx] is
/// not deleted). Never more than 30, even when the deleting device's clock
/// was ahead of this one.
int restoreDaysLeft(Transaction tx, DateTime now) {
  final deletedAt = tx.deletedAt;
  if (deletedAt == null) return 0;
  final left = deletedAt.add(restoreWindow).difference(now);
  if (left <= Duration.zero) return 0;
  final days =
      (left.inMicroseconds + Duration.microsecondsPerDay - 1) ~/
      Duration.microsecondsPerDay;
  return days > restoreWindow.inDays ? restoreWindow.inDays : days;
}

/// One row of the trash: a deleted [transaction], with the [fee] of a
/// transfer that was deleted together with it, and the [daysLeft] to
/// restore it.
@immutable
final class TrashEntry {
  /// Creates a row of [transaction].
  const new(this.transaction, {required this.daysLeft, this.fee});

  /// The deleted transaction.
  final Transaction transaction;

  /// The fee of a transfer deleted in the same write; `null` otherwise.
  final Expense? fee;

  /// The days left to restore it ([restoreDaysLeft]), at least 1.
  final int daysLeft;

  @override
  bool operator ==(Object other) =>
      other is TrashEntry &&
      other.transaction == transaction &&
      other.fee == fee &&
      other.daysLeft == daysLeft;

  @override
  int get hashCode => Object.hash(transaction, fee, daysLeft);

  // A transaction holds amounts and notes: kept out of logs.
  @override
  String toString() => 'TrashEntry(${transaction.id}, $daysLeft)';
}

/// The rows of the trash at [now]: every deleted transaction that may still
/// be restored ([canRestore]), latest delete first, then by ID (last
/// first).
///
/// The fee of a transfer the snapshot has is never a row of its own: it
/// goes with the transfer when both were deleted in one write (the same
/// `deletedAt`), and is left out when an earlier edit dropped it. A fee
/// whose transfer the snapshot does not have is a row like any expense.
List<TrashEntry> trashEntries(
  LedgerSnapshot snapshot, {
  required DateTime now,
}) {
  final fees = _deletedFees(snapshot);
  final entries = <TrashEntry>[];
  for (final transaction in snapshot.transactions) {
    if (!canRestore(transaction, now)) continue;
    if (transaction case Expense(:final feeOf?)
        when snapshot.transaction(feeOf) is Transfer) {
      continue;
    }
    entries.add(
      TrashEntry(
        transaction,
        fee: transaction is Transfer ? fees[transaction.id] : null,
        daysLeft: restoreDaysLeft(transaction, now),
      ),
    );
  }
  entries.sort((a, b) {
    final byDeleted = b.transaction.deletedAt!.compareTo(
      a.transaction.deletedAt!,
    );
    return byDeleted != 0
        ? byDeleted
        : b.transaction.id.compareTo(a.transaction.id);
  });
  return entries;
}

/// The fee deleted in the same write as its transfer, by transfer ID
/// ([transferFees]).
Map<String, Expense> _deletedFees(LedgerSnapshot snapshot) => transferFees(
  snapshot.transactions,
  where: (fee) {
    final deletedAt = fee.deletedAt;
    final transfer = snapshot.transaction(fee.feeOf!);
    return deletedAt != null &&
        transfer is Transfer &&
        transfer.deletedAt == deletedAt;
  },
);
