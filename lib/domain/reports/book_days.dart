import 'package:meta/meta.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transfer_fee.dart';

/// One row of the book (S13, S14, Home "Giao dịch gần đây"): a
/// [transaction], with the [fee] of a transfer shown on the same row
/// (DESIGN `transaction-row`: no separate "Phí" row).
@immutable
final class BookEntry {
  /// Creates a row of [transaction], with its [fee] for a transfer.
  const new(this.transaction, {this.fee});

  /// The transaction of the row.
  final Transaction transaction;

  /// The fee of a transfer, when it has one that shows; `null` otherwise.
  final Expense? fee;

  @override
  bool operator ==(Object other) =>
      other is BookEntry &&
      other.transaction == transaction &&
      other.fee == fee;

  @override
  int get hashCode => Object.hash(transaction, fee);

  // A transaction holds amounts and notes: kept out of logs.
  @override
  String toString() => 'BookEntry(${transaction.id})';
}

/// One day of the book: its rows and its totals (FR-25).
@immutable
final class BookDay {
  /// Creates the day [day] with its totals and rows.
  new({
    required this.day,
    required this.income,
    required this.expense,
    required List<BookEntry> entries,
  }) : entries = List.unmodifiable(entries);

  /// The calendar day (`occurredOn`).
  final CalendarDay day;

  /// The income of the day, in minor units of the main currency
  /// ([incomeExpenseShare]).
  final int income;

  /// The expense of the day (transfer fees included), in minor units of
  /// the main currency; negative when refunds outweigh it.
  final int expense;

  /// The rows of the day, newest first.
  final List<BookEntry> entries;

  @override
  bool operator ==(Object other) =>
      other is BookDay &&
      other.day == day &&
      other.income == income &&
      other.expense == expense &&
      _sameEntries(other.entries, entries);

  @override
  int get hashCode =>
      Object.hash(day, income, expense, Object.hashAll(entries));

  @override
  String toString() => 'BookDay($day, ${entries.length})';
}

bool _sameEntries(List<BookEntry> a, List<BookEntry> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// The days of the book from [from] to [to] (both included, by `occurredOn`
/// only, AD-9), newest first (FR-25, S13).
///
/// - Only transactions that show ([ledgerVisibility]) are in it.
/// - An expense whose `feeOf` names a transfer the snapshot has is not a
///   row of its own: it is the [BookEntry.fee] of that transfer's row (when
///   the transfer shows). The fee of a transfer the snapshot does not have
///   is a plain expense row.
/// - The totals of a day count every transaction of the day that shows, by
///   [incomeExpenseShare] (the same rule as `incomeExpenseTotals`, so the
///   days of a period add up to its totals): transfers do not count, a fee
///   counts on its own day, a negative amount takes off as it is.
/// - Within a day, rows go by `occurredAt` (newest first), then
///   `createdAt` (newest first), then `id` (last first).
///
/// With [where] (the search and filters of the book, Story 4.5), only the
/// transactions that show and pass it are in it, and the totals are theirs
/// alone. The fee of a transfer goes on the transfer's row when both pass;
/// a fee that passes when its transfer does not is a plain expense row; a
/// transfer that passes without its fee has no fee on its row. Without
/// [where], every transaction that shows is in it.
///
/// Amounts are in minor units of [mainCurrency]. Computed every time,
/// never stored (AD-11).
List<BookDay> bookDays(
  LedgerSnapshot snapshot, {
  required CalendarDay from,
  required CalendarDay to,
  required String mainCurrency,
  bool Function(Transaction transaction)? where,
}) {
  final fees = shownFeesOf(snapshot);
  final byDay = <CalendarDay, _DayBuilder>{};
  for (final transaction in snapshot.transactions) {
    final day = transaction.occurredOn;
    if (day.compareTo(from) < 0 || day.compareTo(to) > 0) continue;
    if (!ledgerVisibility(transaction, snapshot).isShown) continue;
    if (where != null && !where(transaction)) continue;
    final builder = byDay.putIfAbsent(day, _DayBuilder.new);
    final share = incomeExpenseShare(transaction, snapshot, mainCurrency);
    if (share != null) {
      builder
        ..income += share.income
        ..expense += share.expense;
    }
    final entry = _entryOf(transaction, snapshot, fees, where: where);
    if (entry != null) builder.entries.add(entry);
  }
  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final day in days)
      BookDay(
        day: day,
        income: byDay[day]!.income,
        expense: byDay[day]!.expense,
        entries: byDay[day]!.entries..sort(compareRowsNewestFirst),
      ),
  ];
}

/// The [count] newest rows of the book, whatever their day (Home "Giao
/// dịch gần đây", UX-DR124): the same rows as [bookDays], ordered by
/// `occurredOn` (newest first), then as within a day.
List<BookEntry> recentEntries(LedgerSnapshot snapshot, {int count = 5}) {
  final fees = shownFeesOf(snapshot);
  final entries = <BookEntry>[];
  for (final transaction in snapshot.transactions) {
    if (!ledgerVisibility(transaction, snapshot).isShown) continue;
    final entry = _entryOf(transaction, snapshot, fees);
    if (entry != null) entries.add(entry);
  }
  entries.sort((a, b) {
    final byDay = b.transaction.occurredOn.compareTo(a.transaction.occurredOn);
    return byDay != 0 ? byDay : compareRowsNewestFirst(a, b);
  });
  return entries.length <= count ? entries : entries.sublist(0, count);
}

/// The row of transaction [id] as the details (S12) show it: the
/// transaction with the fee of a transfer, as in [bookDays]; `null` when
/// the snapshot does not have it or it does not show ([ledgerVisibility]).
BookEntry? bookEntryOf(LedgerSnapshot snapshot, String id) {
  final transaction = snapshot.transaction(id);
  if (transaction == null) return null;
  if (!ledgerVisibility(transaction, snapshot).isShown) return null;
  if (transaction is! Transfer) return BookEntry(transaction);
  return BookEntry(transaction, fee: shownFeesOf(snapshot)[id]);
}

/// The row of [transaction], which shows, or `null` when it is the fee of
/// a transfer the snapshot has (that transfer's row carries it). With
/// [where], a fee is on its transfer's row only when both pass it, so a fee
/// whose transfer does not pass is a row of its own.
BookEntry? _entryOf(
  Transaction transaction,
  LedgerSnapshot snapshot,
  Map<String, Expense> fees, {
  bool Function(Transaction transaction)? where,
}) {
  if (transaction case Expense(:final feeOf?)) {
    final transfer = snapshot.transaction(feeOf);
    if (transfer is Transfer && (where == null || where(transfer))) {
      return null;
    }
  }
  final fee = transaction is Transfer ? fees[transaction.id] : null;
  return BookEntry(
    transaction,
    fee: fee != null && (where == null || where(fee)) ? fee : null,
  );
}

/// The fee that shows of each transfer of [snapshot], by transfer ID
/// ([transferFees]).
Map<String, Expense> shownFeesOf(LedgerSnapshot snapshot) {
  return transferFees(
    snapshot.transactions,
    where: (fee) => ledgerVisibility(fee, snapshot).isShown,
  );
}

/// Orders two rows of one day as [bookDays] does: `occurredAt`, then
/// `createdAt`, then `id`, all newest (or last) first.
int compareRowsNewestFirst(BookEntry a, BookEntry b) {
  final x = a.transaction;
  final y = b.transaction;
  final byMoment = y.occurredAt.compareTo(x.occurredAt);
  if (byMoment != 0) return byMoment;
  final byCreated = y.createdAt.compareTo(x.createdAt);
  if (byCreated != 0) return byCreated;
  return y.id.compareTo(x.id);
}

class _DayBuilder {
  int income = 0;
  int expense = 0;
  final List<BookEntry> entries = [];
}
