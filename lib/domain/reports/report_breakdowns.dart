// The reports "by account", "by creator" and "by fund" (Báo cáo › Tài
// khoản tiền · Người tạo · Quỹ, Story 4.7, FR-24, FR-13, FR-6): the income
// or the expense of a range by account or by member, and what came into
// and went out of each fund. Pure functions of a ledger snapshot, computed
// every time, never stored (AD-11).

import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/reports/event_scope.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// A row of the report by account or by creator: what one account or
/// member ([id]) adds ([amount]), its whole [percent] of the rows above 0
/// and its colour ([slot]).
@immutable
final class ReportShare implements ChartShare {
  /// Creates the row of [id].
  const new({
    required this.id,
    required this.amount,
    required this.slot,
    this.percent,
  });

  /// The account ID, or the uid of the member who recorded the
  /// transactions.
  @override
  final String id;

  /// What its transactions add, in minor units of the main currency; 0 or
  /// less when refunds outweigh it.
  @override
  final int amount;

  /// Its whole share of the rows above 0 ([wholePercents]), or `null` for a
  /// row of 0 or less.
  @override
  final int? percent;

  /// Its colour in the chart and on its marker.
  @override
  final ChartSlot slot;

  @override
  bool operator ==(Object other) =>
      other is ReportShare &&
      other.id == id &&
      other.amount == amount &&
      other.percent == percent &&
      other.slot == slot;

  @override
  int get hashCode => Object.hash(id, amount, percent, slot);

  // An amount is kept out of logs; an ID is not a name.
  @override
  String toString() => 'ReportShare($id)';
}

/// The income or the expense ([kind]) of a range by account or by
/// creator: its [rows], largest first, adding up to [total].
@immutable
final class ReportBreakdown implements ChartBreakdown {
  /// Creates the breakdown of [kind].
  new({required this.kind, List<ReportShare> rows = const []})
    : rows = List.unmodifiable(rows),
      total = rows.fold(0, (sum, row) => sum + row.amount);

  /// Income or expense.
  @override
  final CategoryKind kind;

  /// The rows, largest first.
  @override
  final List<ReportShare> rows;

  /// What the rows add up to: the income or the expense of the range
  /// ([incomeExpenseTotals]).
  @override
  final int total;

  @override
  ReportShare? get largest {
    for (final row in rows) {
      if (row.amount > 0) return row;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is ReportBreakdown &&
      other.kind == kind &&
      other.total == total &&
      _sameList(other.rows, rows);

  @override
  int get hashCode => Object.hash(kind, total, Object.hashAll(rows));

  // An amount is kept out of logs.
  @override
  String toString() => 'ReportBreakdown(${kind.name}, ${rows.length} rows)';
}

/// The income ([CategoryKind.income]) or the expense of [snapshot] from
/// [from] to [to] (both days included, by `occurredOn` only, AD-9) by
/// account, in minor units of [mainCurrency] (FR-24):
///
/// - every income (expense) adds exactly its [incomeExpenseShare] (with
///   [excludeAdjustments] passed on) to its own account: a transfer fee to
///   the source of the transfer, an account left out of the totals still
///   counted. So the rows add up to the income (expense) of
///   [incomeExpenseTotals];
/// - an account has a row when at least one of its transactions counts,
///   even when they add up to 0 or less; a hidden or archived account too,
///   and an account the snapshot does not have. A deleted account has none:
///   its transactions do not show ([ledgerVisibility]);
/// - rows go by amount, largest first, then in the order of
///   [accountChartSlots];
/// - each row above 0 has its [wholePercents] share of the rows above 0,
///   and each row the colour of [accountChartSlots].
///
/// An income or an expense is always on an [Owned] account; one on the
/// private fund of another member, which no valid ledger has, is a row of
/// its own, `pf:<membershipId>`, so nothing is left out.
ReportBreakdown accountBreakdown(
  LedgerSnapshot snapshot, {
  required CalendarDay from,
  required CalendarDay to,
  required String mainCurrency,
  required CategoryKind kind,
  bool excludeAdjustments = false,
  EventScope eventScope = EventScope.all,
}) {
  final amounts = _amountsBy(
    snapshot,
    from: from,
    to: to,
    mainCurrency: mainCurrency,
    kind: kind,
    excludeAdjustments: excludeAdjustments,
    eventScope: eventScope,
    keyOf: (transaction) => switch (transaction) {
      Income(:final account) || Expense(:final account) => _accountKey(account),
      // Counted as an expense (Story 7.7): the source account pays.
      Transfer(:final from) => _accountKey(from),
    },
  );
  if (amounts.isEmpty) return ReportBreakdown(kind: kind);
  final slots = accountChartSlots(snapshot, amounts.keys);
  final places = {for (final (i, id) in slots.keys.indexed) id: i};
  return _breakdown(
    kind,
    amounts,
    slots,
    (a, b) => places[a]!.compareTo(places[b]!),
  );
}

/// The income ([CategoryKind.income]) or the expense of [snapshot] from
/// [from] to [to] by the member who recorded it (`createdBy`), in minor
/// units of [mainCurrency] (FR-24, FR-6), with the rules of
/// [accountBreakdown]: so the rows add up to the income (expense) of
/// [incomeExpenseTotals]. A row per uid, a member who left or whose account
/// is gone included; rows go by amount, largest first, then by uid; each
/// has the colour of [creatorChartSlots].
ReportBreakdown creatorBreakdown(
  LedgerSnapshot snapshot, {
  required CalendarDay from,
  required CalendarDay to,
  required String mainCurrency,
  required CategoryKind kind,
  bool excludeAdjustments = false,
  EventScope eventScope = EventScope.all,
}) {
  final amounts = _amountsBy(
    snapshot,
    from: from,
    to: to,
    mainCurrency: mainCurrency,
    kind: kind,
    excludeAdjustments: excludeAdjustments,
    eventScope: eventScope,
    keyOf: (transaction) => transaction.createdBy,
  );
  if (amounts.isEmpty) return ReportBreakdown(kind: kind);
  return _breakdown(
    kind,
    amounts,
    creatorChartSlots(snapshot, amounts.keys),
    (a, b) => a.compareTo(b),
  );
}

/// The colour of each account of [snapshot], and of each of [extraIds]
/// (UX-DR19, UX-DR20): by account, never by rank, so an account keeps its
/// colour from one range to the next. The accounts go in the order of
/// [liveAccountsInOrder] (hidden ones at their place), then the deleted
/// ones by [compareAccounts], then the IDs of [extraIds] that are none of
/// them, by ID; place `i` takes [chartSlotAt] `i` (no colour is kept for
/// "Khác"). The map keeps that order.
Map<String, ChartSlot> accountChartSlots(
  LedgerSnapshot snapshot,
  Iterable<String> extraIds,
) {
  final deleted =
      snapshot.accounts.where((account) => account.deletedAt != null).toList()
        ..sort(compareAccounts);
  return _slotsInOrder([
    for (final account in liveAccountsInOrder(snapshot)) account.id,
    for (final account in deleted) account.id,
  ], extraIds);
}

/// The colour of each member who recorded an income or an expense in
/// [snapshot] (whatever its range, deleted ones included), and of each of
/// [extraIds]: by uid, never by rank, so a member keeps their colour from
/// one range to the next. The uids go in ascending order, then the IDs of
/// [extraIds] that are none of them, by ID; place `i` takes [chartSlotAt]
/// `i`. The map keeps that order.
Map<String, ChartSlot> creatorChartSlots(
  LedgerSnapshot snapshot,
  Iterable<String> extraIds,
) {
  final uids = {
    for (final transaction in snapshot.transactions)
      if (transaction is! Transfer) transaction.createdBy,
  }.toList()..sort();
  return _slotsInOrder(uids, extraIds);
}

/// What came into and went out of one fund over a range (the report "by
/// fund", UX-DR212), in minor units of the main currency: its [income] and
/// [expense] (as in the totals), what transfers paid into it ([deposit],
/// "Nạp vào") and took out of it ([withdrawal], "Rút ra").
@immutable
final class FundFlow {
  /// Creates the flow of fund [accountId].
  const new({
    required this.accountId,
    this.income = 0,
    this.expense = 0,
    this.deposit = 0,
    this.withdrawal = 0,
  });

  /// The fund.
  final String accountId;

  /// "Thu": its incomes, as [incomeExpenseShare] adds them.
  final int income;

  /// "Chi": its expenses, as [incomeExpenseShare] adds them.
  final int expense;

  /// "Nạp vào": the transfers into it.
  final int deposit;

  /// "Rút ra": the transfers out of it.
  final int withdrawal;

  @override
  bool operator ==(Object other) =>
      other is FundFlow &&
      other.accountId == accountId &&
      other.income == income &&
      other.expense == expense &&
      other.deposit == deposit &&
      other.withdrawal == withdrawal;

  @override
  int get hashCode =>
      Object.hash(accountId, income, expense, deposit, withdrawal);

  // Amounts are kept out of logs.
  @override
  String toString() => 'FundFlow($accountId)';
}

/// What came into and went out of each fund of [snapshot] from [from] to
/// [to] (both days included, by `occurredOn` only, AD-9), in minor units of
/// [mainCurrency] (FR-24, FR-13, UX-DR212):
///
/// - a fund is a live account of type [AccountType.fund] that the snapshot
///   has: the shared funds and the reader's own private fund, archived
///   (hidden) ones included; never a deleted fund, never the private fund
///   of another member;
/// - [FundFlow.income] and [FundFlow.expense] add the [incomeExpenseShare]
///   (with [excludeAdjustments] passed on) of the incomes and expenses on
///   the fund;
/// - [FundFlow.deposit] adds every transfer that shows ([ledgerVisibility])
///   into the fund: its `toAmount ?? amount`, at `toFxToMain ?? fxToMain`;
///   [FundFlow.withdrawal] every transfer that shows out of it: its
///   `amount` at `fxToMain`. A transfer between two funds is the withdrawal
///   of its source and the deposit of its destination. An amount in another
///   currency without a valid rate is left out ([convertMoney]). Deposits
///   and withdrawals never change the income and expense totals;
/// - a fund has a row when at least one transaction of the range counts in
///   one of the four, even when they are all 0; rows keep the order of
///   [liveAccountsInOrder].
List<FundFlow> fundFlows(
  LedgerSnapshot snapshot, {
  required CalendarDay from,
  required CalendarDay to,
  required String mainCurrency,
  bool excludeAdjustments = false,
  EventScope eventScope = EventScope.all,
}) {
  final funds = [
    for (final account in liveAccountsInOrder(snapshot))
      if (account.type == AccountType.fund) account.id,
  ];
  if (funds.isEmpty) return const [];
  final ids = funds.toSet();
  final sums = <String, _FundSums>{};
  String? fundOf(AccountRef side) => switch (side) {
    Owned(:final accountId) when ids.contains(accountId) => accountId,
    _ => null,
  };
  for (final transaction in snapshot.transactions) {
    final day = transaction.occurredOn;
    if (day.compareTo(from) < 0 || day.compareTo(to) > 0) continue;
    switch (transaction) {
      case Income(:final account) || Expense(:final account):
        final fund = fundOf(account);
        if (fund == null) continue;
        final share = incomeExpenseShare(
          transaction,
          snapshot,
          mainCurrency,
          excludeAdjustments: excludeAdjustments,
          eventScope: eventScope,
        );
        if (share == null) continue;
        sums.putIfAbsent(fund, _FundSums.new)
          ..income += share.income
          ..expense += share.expense;
      case final Transfer transfer:
        final source = fundOf(transfer.from);
        final destination = fundOf(transfer.to);
        if (source == null && destination == null) continue;
        if (!ledgerVisibility(transfer, snapshot).isShown) continue;
        if (!eventScope.keeps(transfer)) continue;
        if (source != null) {
          final share = incomeExpenseShare(
            transfer,
            snapshot,
            mainCurrency,
            excludeAdjustments: excludeAdjustments,
            eventScope: eventScope,
          );
          // A transfer counted as an expense (Story 7.7) is also an
          // expense of its source fund.
          if (share != null) {
            sums.putIfAbsent(source, _FundSums.new).expense += share.expense;
          }
        }
        if (source != null) {
          final out = _inMain(transfer.amount, transfer.fxToMain, mainCurrency);
          if (out != null) {
            sums.putIfAbsent(source, _FundSums.new).withdrawal += out;
          }
        }
        if (destination != null) {
          final into = _inMain(
            transfer.toAmount ?? transfer.amount,
            transfer.toFxToMain ?? transfer.fxToMain,
            mainCurrency,
          );
          if (into != null) {
            sums.putIfAbsent(destination, _FundSums.new).deposit += into;
          }
        }
    }
  }
  return [
    for (final id in funds)
      if (sums[id] case final sum?)
        FundFlow(
          accountId: id,
          income: sum.income,
          expense: sum.expense,
          deposit: sum.deposit,
          withdrawal: sum.withdrawal,
        ),
  ];
}

/// What a fund adds while it is computed.
final class _FundSums {
  int income = 0;
  int expense = 0;
  int deposit = 0;
  int withdrawal = 0;
}

/// [amount] in minor units of [mainCurrency]: unchanged in that currency,
/// otherwise converted at [rate], or `null` without a valid one.
int? _inMain(Money amount, String? rate, String mainCurrency) {
  if (amount.currency == mainCurrency) return amount.minor;
  if (rate == null) return null;
  return switch (convertMoney(amount, rate: rate, toCurrency: mainCurrency)) {
    Ok(:final Money value) => value.minor,
    Err() => null,
  };
}

/// The key of the row of [side].
String _accountKey(AccountRef side) => switch (side) {
  Owned(:final accountId) => accountId,
  PrivateFundOf(:final membershipId) => 'pf:$membershipId',
};

/// What the incomes (expenses) of [kind] from [from] to [to] add, by the
/// key [keyOf] gives each of them.
Map<String, int> _amountsBy(
  LedgerSnapshot snapshot, {
  required CalendarDay from,
  required CalendarDay to,
  required String mainCurrency,
  required CategoryKind kind,
  required bool excludeAdjustments,
  required EventScope eventScope,
  required String? Function(Transaction transaction) keyOf,
}) {
  final amounts = <String, int>{};
  for (final transaction in snapshot.transactions) {
    final counts = switch (transaction) {
      Income() => kind == CategoryKind.income,
      Expense() => kind == CategoryKind.expense,
      Transfer() =>
        kind == CategoryKind.expense &&
            transferCountsAsExpense(transaction, snapshot),
    };
    if (!counts) continue;
    final day = transaction.occurredOn;
    if (day.compareTo(from) < 0 || day.compareTo(to) > 0) continue;
    final share = incomeExpenseShare(
      transaction,
      snapshot,
      mainCurrency,
      excludeAdjustments: excludeAdjustments,
      eventScope: eventScope,
    );
    if (share == null) continue;
    final key = keyOf(transaction);
    if (key == null) continue;
    final amount = kind == CategoryKind.income ? share.income : share.expense;
    amounts.update(key, (sum) => sum + amount, ifAbsent: () => amount);
  }
  return amounts;
}

/// The breakdown of [amounts]: rows by amount, largest first, then by
/// [tie]; their percents and their colours ([slots]).
ReportBreakdown _breakdown(
  CategoryKind kind,
  Map<String, int> amounts,
  Map<String, ChartSlot> slots,
  int Function(String a, String b) tie,
) {
  final ids = amounts.keys.toList()
    ..sort((a, b) {
      final byAmount = amounts[b]!.compareTo(amounts[a]!);
      return byAmount != 0 ? byAmount : tie(a, b);
    });
  final percents = wholePercents([for (final id in ids) amounts[id]!]);
  return ReportBreakdown(
    kind: kind,
    rows: [
      for (final (index, id) in ids.indexed)
        ReportShare(
          id: id,
          amount: amounts[id]!,
          percent: percents[index],
          slot: slots[id]!,
        ),
    ],
  );
}

/// The colours of [ordered], then of the IDs of [extraIds] that are not in
/// it, by ID: place `i` takes [chartSlotAt] `i`.
Map<String, ChartSlot> _slotsInOrder(
  List<String> ordered,
  Iterable<String> extraIds,
) {
  final known = ordered.toSet();
  final extra = {
    for (final id in extraIds)
      if (!known.contains(id)) id,
  }.toList()..sort();
  return {
    for (final (place, id) in [...ordered, ...extra].indexed)
      id: chartSlotAt(place),
  };
}

bool _sameList<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
