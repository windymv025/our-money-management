// The details of one money account (S26, Story 3.13, FR-7): what came in,
// what went out and the balance at the end of each day, period and year.
// Computed from the ledger every time, never stored (AD-11).

import 'dart:math' as math;

import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

export 'package:our_money/domain/period/day_range.dart';

/// What one transaction does to an account, in minor units of the
/// account's currency: what it adds to `inflow` ("Tiền vào"), to `outflow`
/// ("Tiền ra"), and to the balance (`change`).
///
/// A negative amount keeps its sign: a refund (a negative expense) takes
/// off `outflow`, a reversal (a negative income) takes off `inflow`.
typedef AccountFlow = ({int inflow, int outflow, int change});

/// What [transaction] does to [account] (see [AccountFlow]), or `null`
/// when it does not touch the account.
///
/// - A debit card counts its own side only, as long as the transaction
///   shows ([ledgerVisibility]): income `+amount`, expense `−amount`, the
///   source of a transfer `−amount`, its destination `+toAmount` (or
///   `+amount`). A card has no balance (`balanceContribution` counts it on
///   the linked account), so its `change` is 0.
/// - Any other account counts [balanceContribution] on it, in its currency:
///   so it includes the expenses of a debit card linked to it.
///
/// Income goes to `inflow`, expense (a fee too) to `outflow`; a transfer
/// goes to `inflow` when it adds, otherwise to `outflow`.
AccountFlow? accountFlowOf(
  Transaction transaction,
  Account account,
  LedgerSnapshot snapshot,
) {
  final isCard = account.type == AccountType.debitCard;
  final change = isCard
      ? _cardSide(transaction, account, snapshot)
      : _contribution(transaction, account, snapshot);
  if (change == null) return null;
  final flow = switch (transaction) {
    Income() => (inflow: change, outflow: 0),
    Expense() => (inflow: 0, outflow: -change),
    Transfer() =>
      change > 0 ? (inflow: change, outflow: 0) : (inflow: 0, outflow: -change),
  };
  return (
    inflow: flow.inflow,
    outflow: flow.outflow,
    change: isCard ? 0 : change,
  );
}

int? _contribution(
  Transaction transaction,
  Account account,
  LedgerSnapshot snapshot,
) {
  final money = balanceContribution(
    transaction,
    snapshot,
  )[AccountRef.owned(account.id)];
  if (money == null || money.currency != account.currency) return null;
  return money.minor;
}

int? _cardSide(Transaction transaction, Account card, LedgerSnapshot snapshot) {
  if (!ledgerVisibility(transaction, snapshot).isShown) return null;
  bool isCard(AccountRef side) => side == AccountRef.owned(card.id);
  final money = switch (transaction) {
    Income(:final account, :final amount) when isCard(account) => amount,
    Expense(:final account, :final amount) when isCard(account) =>
      amount.negated,
    Transfer(:final from, :final to) when isCard(from) && isCard(to) => null,
    Transfer(:final from, :final amount) when isCard(from) => amount.negated,
    Transfer(:final to, :final amount, :final toAmount) when isCard(to) =>
      toAmount ?? amount,
    _ => null,
  };
  if (money == null || money.currency != card.currency) return null;
  return money.minor;
}

extension on Money {
  Money get negated => Money(-minor, currency);
}

/// What came into and went out of an account over a range of days, and its
/// balance at the end of the range.
@immutable
final class AccountTotals {
  /// Creates the totals.
  const new({
    required this.inflow,
    required this.outflow,
    required this.closingBalance,
  });

  /// "Tiền vào", in minor units of the account's currency.
  final int inflow;

  /// "Tiền ra", in minor units of the account's currency.
  final int outflow;

  /// The balance at the end of the last day of the range; `null` for a
  /// debit card, which has no balance of its own.
  final int? closingBalance;

  @override
  bool operator ==(Object other) =>
      other is AccountTotals &&
      other.inflow == inflow &&
      other.outflow == outflow &&
      other.closingBalance == closingBalance;

  @override
  int get hashCode => Object.hash(inflow, outflow, closingBalance);

  // Amounts stay out of logs.
  @override
  String toString() => 'AccountTotals()';
}

/// One day of the account details ("Ngày"): its totals and its rows.
@immutable
final class AccountDay {
  /// Creates the day [day].
  new({
    required this.day,
    required this.totals,
    required List<BookEntry> entries,
  }) : entries = List.unmodifiable(entries);

  /// The calendar day (`occurredOn`).
  final CalendarDay day;

  /// What came in and went out that day, and the balance at its end.
  final AccountTotals totals;

  /// The rows of the day, newest first ([compareRowsNewestFirst]).
  final List<BookEntry> entries;

  @override
  bool operator ==(Object other) =>
      other is AccountDay &&
      other.day == day &&
      other.totals == totals &&
      _sameList(other.entries, entries);

  @override
  int get hashCode => Object.hash(day, totals, Object.hashAll(entries));

  @override
  String toString() => 'AccountDay($day, ${entries.length})';
}

/// One period or one year of the account details ("Tháng", "Năm").
@immutable
final class AccountRangeRow {
  /// Creates the row of [range].
  const new({required this.range, required this.totals});

  /// The days of the period or the year.
  final DayRange range;

  /// What came in and went out, and the balance at the end.
  final AccountTotals totals;

  @override
  bool operator ==(Object other) =>
      other is AccountRangeRow &&
      other.range == range &&
      other.totals == totals;

  @override
  int get hashCode => Object.hash(range, totals);

  @override
  String toString() => 'AccountRangeRow(${range.first})';
}

/// The account details by day over one period ("Ngày").
@immutable
final class AccountDaysView {
  /// Creates the view of [range].
  new({
    required this.range,
    required this.totals,
    required List<AccountDay> days,
  }) : days = List.unmodifiable(days);

  /// The period shown.
  final DayRange range;

  /// The totals of the period.
  final AccountTotals totals;

  /// The days that have a transaction touching the account, newest first.
  final List<AccountDay> days;

  @override
  bool operator ==(Object other) =>
      other is AccountDaysView &&
      other.range == range &&
      other.totals == totals &&
      _sameList(other.days, days);

  @override
  int get hashCode => Object.hash(range, totals, Object.hashAll(days));

  @override
  String toString() => 'AccountDaysView(${range.first}, ${days.length})';
}

/// The account details by period over one year ("Tháng"), or by year over
/// every year ("Năm").
@immutable
final class AccountRangesView {
  /// Creates the view of [range].
  new({
    required this.range,
    required this.totals,
    required List<AccountRangeRow> rows,
  }) : rows = List.unmodifiable(rows);

  /// The days of the whole view.
  final DayRange range;

  /// The totals of the whole view.
  final AccountTotals totals;

  /// The periods or the years, newest first.
  final List<AccountRangeRow> rows;

  @override
  bool operator ==(Object other) =>
      other is AccountRangesView &&
      other.range == range &&
      other.totals == totals &&
      _sameList(other.rows, rows);

  @override
  int get hashCode => Object.hash(range, totals, Object.hashAll(rows));

  @override
  String toString() => 'AccountRangesView(${range.first}, ${rows.length})';
}

bool _sameList<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// A transaction touching the account, with what it does to it.
typedef _Touch = ({Transaction transaction, AccountFlow flow});

/// The flows of one account, worked out once for a view.
final class _AccountFlows {
  new(this.account, LedgerSnapshot snapshot)
    : touches = [
        for (final transaction in snapshot.transactions)
          if (accountFlowOf(transaction, account, snapshot) case final flow?)
            (transaction: transaction, flow: flow),
      ];

  final Account account;
  final List<_Touch> touches;

  bool get isCard => account.type == AccountType.debitCard;

  /// The totals over [range].
  AccountTotals totalsOf(DayRange range) {
    var inflow = 0;
    var outflow = 0;
    for (final (:transaction, :flow) in touches) {
      if (!range.contains(transaction.occurredOn)) continue;
      inflow += flow.inflow;
      outflow += flow.outflow;
    }
    return AccountTotals(
      inflow: inflow,
      outflow: outflow,
      closingBalance: balanceAt(range.last),
    );
  }

  /// The balance at the end of [day]; `null` for a debit card.
  int? balanceAt(CalendarDay day) {
    if (isCard) return null;
    var balance = account.initialBalance.minor;
    for (final (:transaction, :flow) in touches) {
      if (transaction.occurredOn.compareTo(day) <= 0) balance += flow.change;
    }
    return balance;
  }

  /// The earliest and the latest day with a transaction, or `null`.
  (CalendarDay, CalendarDay)? get span {
    if (touches.isEmpty) return null;
    var first = touches.first.transaction.occurredOn;
    var last = first;
    for (final (:transaction, flow: _) in touches) {
      final day = transaction.occurredOn;
      if (day.isBefore(first)) first = day;
      if (day.isAfter(last)) last = day;
    }
    return (first, last);
  }
}

/// The balance of [account] at the end of [day]: its initial balance plus
/// what every transaction up to [day] (by `occurredOn`, AD-9) did to it;
/// `null` for a debit card.
int? accountBalanceAt(
  LedgerSnapshot snapshot,
  Account account, {
  required CalendarDay day,
}) => _AccountFlows(account, snapshot).balanceAt(day);

/// The account details by day over [range], a period ("Ngày", S26).
///
/// Each day that has a transaction touching [account] ([accountFlowOf]),
/// newest first, with its totals, its balance at the end and its rows,
/// ordered as the book orders them. The fee of a transfer goes on the
/// transfer's row only when the fee touches the account too; a fee whose
/// transfer does not touch the account is a row of its own; a fee that
/// does not touch it is no row.
AccountDaysView accountDays(
  LedgerSnapshot snapshot,
  Account account, {
  required DayRange range,
}) {
  final flows = _AccountFlows(account, snapshot);
  final touching = {
    for (final (:transaction, flow: _) in flows.touches) transaction.id,
  };
  final fees = shownFeesOf(snapshot);
  final byDay = <CalendarDay, List<BookEntry>>{};
  for (final (:transaction, flow: _) in flows.touches) {
    final day = transaction.occurredOn;
    if (!range.contains(day)) continue;
    if (transaction case Expense(:final feeOf?)
        when touching.contains(feeOf) &&
            snapshot.transaction(feeOf) is Transfer) {
      continue; // On its transfer's row.
    }
    final rows = byDay.putIfAbsent(day, () => []);
    final fee = transaction is Transfer ? fees[transaction.id] : null;
    rows.add(
      BookEntry(
        transaction,
        fee: fee != null && touching.contains(fee.id) ? fee : null,
      ),
    );
  }
  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return AccountDaysView(
    range: range,
    totals: flows.totalsOf(range),
    days: [
      for (final day in days)
        AccountDay(
          day: day,
          totals: flows.totalsOf(DayRange(day, day)),
          entries: byDay[day]!..sort(compareRowsNewestFirst),
        ),
    ],
  );
}

/// The days of [view] of [account] that keep a row [where] accepts, each with
/// only those rows and what they add to its "Tiền vào" and "Tiền ra", for a
/// search or a filter; only the days inside [range] when there is one. The
/// balance at the end of a day stays that of the whole day.
List<AccountDay> matchingAccountDays(
  AccountDaysView view,
  Account account,
  LedgerSnapshot snapshot, {
  required bool Function(Transaction transaction) where,
  DayRange? range,
}) {
  AccountDay? matching(AccountDay day) {
    final entries = [
      for (final entry in day.entries)
        if (where(entry.transaction)) entry,
    ];
    if (entries.isEmpty) return null;
    var inflow = 0;
    var outflow = 0;
    for (final entry in entries) {
      for (final transaction in [entry.transaction, ?entry.fee]) {
        final flow = accountFlowOf(transaction, account, snapshot);
        inflow += flow?.inflow ?? 0;
        outflow += flow?.outflow ?? 0;
      }
    }
    return AccountDay(
      day: day.day,
      totals: AccountTotals(
        inflow: inflow,
        outflow: outflow,
        closingBalance: day.totals.closingBalance,
      ),
      entries: entries,
    );
  }

  return [
    for (final day in view.days)
      if (range == null || range.contains(day.day)) ?matching(day),
  ];
}

/// The account details by period over year [year] ("Tháng", S26): the
/// periods of the year ([yearRange]) that have started by [today] or have
/// a transaction touching [account], newest first, each with its totals.
AccountRangesView accountMonths(
  LedgerSnapshot snapshot,
  Account account, {
  required int year,
  required int startDay,
  required CalendarDay today,
}) {
  final flows = _AccountFlows(account, snapshot);
  final periods = [
    for (var month = 12; month >= 1; month--)
      periodRangeOf(CalendarDay(year, month, startDay), startDay: startDay),
  ];
  final range = yearRange(year, startDay: startDay);
  return AccountRangesView(
    range: range,
    totals: flows.totalsOf(range),
    rows: [
      for (final period in periods)
        if (!period.first.isAfter(today) ||
            flows.touches.any(
              (touch) => period.contains(touch.transaction.occurredOn),
            ))
          AccountRangeRow(range: period, totals: flows.totalsOf(period)),
    ],
  );
}

/// The account details by year ("Năm", S26): from the earlier of this year
/// and the earliest year with a transaction touching [account] to the
/// later of this year and the latest year with one, newest first, each
/// with its totals ([yearRange]).
AccountRangesView accountYears(
  LedgerSnapshot snapshot,
  Account account, {
  required int startDay,
  required CalendarDay today,
}) {
  final flows = _AccountFlows(account, snapshot);
  final thisYear = yearOf(today, startDay: startDay);
  var firstYear = thisYear;
  var lastYear = thisYear;
  if (flows.span case (final first, final last)) {
    firstYear = math.min(thisYear, yearOf(first, startDay: startDay));
    final latest = yearOf(last, startDay: startDay);
    if (latest > lastYear) lastYear = latest;
  }
  final range = DayRange(
    yearRange(firstYear, startDay: startDay).first,
    yearRange(lastYear, startDay: startDay).last,
  );
  return AccountRangesView(
    range: range,
    totals: flows.totalsOf(range),
    rows: [
      for (var year = lastYear; year >= firstYear; year--)
        AccountRangeRow(
          range: yearRange(year, startDay: startDay),
          totals: flows.totalsOf(yearRange(year, startDay: startDay)),
        ),
    ],
  );
}

/// What came into and went out of one account over a range of days, by
/// kind, with its balance before and after (the account card of S14 when
/// the book is filtered on that account, Story 4.5, FR-7). Amounts are in
/// minor units of the account's currency, from [accountFlowOf], so
/// `closing == opening + income - expense + transferIn - transferOut`.
@immutable
final class AccountStatement {
  /// Creates the statement.
  const new({
    required this.opening,
    required this.income,
    required this.incomeCount,
    required this.expense,
    required this.expenseCount,
    required this.feeCount,
    required this.transferIn,
    required this.transferInCount,
    required this.transferOut,
    required this.transferOutCount,
    required this.closing,
  });

  /// "Số dư đầu": the balance at the end of the day before the range;
  /// `null` for a debit card.
  final int? opening;

  /// "Thu": the income (a negative one takes off).
  final int income;

  /// How many incomes.
  final int incomeCount;

  /// "Chi": the expense, transfer fees included (a refund takes off).
  final int expense;

  /// How many expenses that are not transfer fees.
  final int expenseCount;

  /// How many transfer fees.
  final int feeCount;

  /// "Chuyển khoản vào": what transfers brought in.
  final int transferIn;

  /// How many transfers brought money in.
  final int transferInCount;

  /// "Chuyển khoản ra": what transfers took out.
  final int transferOut;

  /// How many transfers took money out.
  final int transferOutCount;

  /// "Số dư cuối": the balance at the end of the last day of the range;
  /// `null` for a debit card.
  final int? closing;

  @override
  bool operator ==(Object other) =>
      other is AccountStatement &&
      other.opening == opening &&
      other.income == income &&
      other.incomeCount == incomeCount &&
      other.expense == expense &&
      other.expenseCount == expenseCount &&
      other.feeCount == feeCount &&
      other.transferIn == transferIn &&
      other.transferInCount == transferInCount &&
      other.transferOut == transferOut &&
      other.transferOutCount == transferOutCount &&
      other.closing == closing;

  @override
  int get hashCode => Object.hash(
    opening,
    income,
    incomeCount,
    expense,
    expenseCount,
    feeCount,
    transferIn,
    transferInCount,
    transferOut,
    transferOutCount,
    closing,
  );

  // Amounts stay out of logs: only the counts.
  @override
  String toString() =>
      'AccountStatement($incomeCount, $expenseCount + $feeCount, '
      '$transferInCount, $transferOutCount)';
}

/// The statement of [account] over [range] (see [AccountStatement]): each
/// transaction touching it ([accountFlowOf]) on a day of [range], an income
/// to "Thu", an expense (a fee too) to "Chi", a transfer to "Chuyển khoản
/// vào" when it adds and "Chuyển khoản ra" otherwise; the balances at the
/// end of the day before [range] and of its last day ([accountBalanceAt]).
AccountStatement accountStatement(
  LedgerSnapshot snapshot,
  Account account, {
  required DayRange range,
}) {
  final flows = _AccountFlows(account, snapshot);
  var income = 0;
  var incomeCount = 0;
  var expense = 0;
  var expenseCount = 0;
  var feeCount = 0;
  var transferIn = 0;
  var transferInCount = 0;
  var transferOut = 0;
  var transferOutCount = 0;
  for (final (:transaction, :flow) in flows.touches) {
    if (!range.contains(transaction.occurredOn)) continue;
    switch (transaction) {
      case Income():
        income += flow.inflow;
        incomeCount++;
      case Expense(:final feeOf):
        expense += flow.outflow;
        if (feeOf != null) {
          feeCount++;
        } else {
          expenseCount++;
        }
      case Transfer():
        if (flow.inflow != 0) {
          transferIn += flow.inflow;
          transferInCount++;
        } else {
          transferOut += flow.outflow;
          transferOutCount++;
        }
    }
  }
  return AccountStatement(
    opening: flows.balanceAt(range.first.addDays(-1)),
    income: income,
    incomeCount: incomeCount,
    expense: expense,
    expenseCount: expenseCount,
    feeCount: feeCount,
    transferIn: transferIn,
    transferInCount: transferInCount,
    transferOut: transferOut,
    transferOutCount: transferOutCount,
    closing: flows.balanceAt(range.last),
  );
}
