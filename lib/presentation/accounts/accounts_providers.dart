import 'package:flutter/foundation.dart' show listEquals, mapEquals, setEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_deletion.dart';
import 'package:our_money/domain/accounts/account_layout.dart' as layout;
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/reports/account_detail.dart' as detail;
import 'package:our_money/domain/reports/balances.dart' as balances;
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/reports/net_worth.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'accounts_providers.g.dart';

/// Whether S24 shows its "Sắp xếp" mode (drag handles and Lên / Xuống
/// buttons). The menu on the top bar turns it on, "Xong" turns it off; it
/// resets when S24 closes.
@riverpod
class MoneyAccountsReordering extends _$MoneyAccountsReordering {
  @override
  bool build() => false;

  /// Turns the mode on.
  void enter() => state = true;

  /// Turns the mode off.
  void leave() => state = false;
}

/// Whether the `net-worth-chart` of S24 is open, kept for the session
/// (Story 4.18, UX-DR440): collapsed to its summary row until opened.
@Riverpod(keepAlive: true)
class NetWorthChartOpen extends _$NetWorthChartOpen {
  @override
  bool build() => false;

  /// Opens or collapses the chart.
  void toggle() => state = !state;
}

/// The balance of every account of the open household, by account ID
/// ([balances.accountBalances]): `==` by value, so an edit that moves no
/// balance (a note, a category) notifies nobody.
@immutable
final class AccountBalanceTable {
  /// Creates the table of [byAccountId].
  new(Map<String, Money> byAccountId)
    : byAccountId = Map.unmodifiable(byAccountId);

  /// The balance of each account, in its currency.
  final Map<String, Money> byAccountId;

  @override
  bool operator ==(Object other) =>
      other is AccountBalanceTable && mapEquals(other.byAccountId, byAccountId);

  @override
  int get hashCode => Object.hashAllUnordered(byAccountId.keys);
}

/// The balances of the accounts of the open household.
@riverpod
AccountBalanceTable accountBalances(Ref ref) => AccountBalanceTable(
  balances.accountBalances(ref.watch(bookSnapshotProvider)),
);

/// The money accounts of the open household as S24, Home and the Account
/// pickers show them ([layout.accountLayout], in the main currency, gold at
/// the price of today); `null` while there is no household or ledger state.
@riverpod
layout.AccountLayout? accountLayout(Ref ref) =>
    _scopedLayout(ref, layout.AccountScope.all);

layout.AccountLayout? _scopedLayout(Ref ref, layout.AccountScope scope) {
  final currency = ref.watch(
    currentHouseholdProvider.select(
      (state) => shownHouseholdOf(state)?.mainCurrency,
    ),
  );
  final ledger = ref.watch(ledgerStateProvider).value;
  if (currency == null || ledger == null) return null;
  return layout.accountLayout(
    ledger.snapshot,
    currency,
    goldTypes: ref.watch(goldTypesByCodeProvider),
    scope: scope,
  );
}

/// The accounts every member sees ("Tài khoản chung", S24), like
/// [accountLayout].
@riverpod
layout.AccountLayout? sharedAccountLayout(Ref ref) =>
    _scopedLayout(ref, layout.AccountScope.shared);

/// The user's own private accounts ("Tài khoản riêng", S29), like
/// [accountLayout].
@riverpod
layout.AccountLayout? privateAccountLayout(Ref ref) =>
    _scopedLayout(ref, layout.AccountScope.private);

/// The income and expense of the current period of Home's Period card, in
/// minor units of the main currency, without transfers
/// ([incomeExpenseTotals]); 0 and 0 until the ledger has loaded.
@riverpod
({int income, int expense}) homePeriodTotals(Ref ref) {
  final household = ref.watch(
    currentHouseholdProvider.select((state) {
      final current = shownHouseholdOf(state);
      return current == null
          ? null
          : (startDay: current.periodStartDay, currency: current.mainCurrency);
    }),
  );
  final ledger = ref.watch(ledgerStateProvider).value;
  if (household == null || ledger == null || !ledger.loaded) {
    return (income: 0, expense: 0);
  }
  // Worked out again right after midnight, when the period may change.
  ref.watch(appTodayProvider);
  final period = currentPeriod(
    startDay: household.startDay,
    today: ref.watch(appClockProvider)(),
  );
  return incomeExpenseTotals(
    ledger.snapshot,
    from: CalendarDay(period.start.year, period.start.month, period.start.day),
    to: CalendarDay(period.end.year, period.end.month, period.end.day),
    mainCurrency: household.currency,
  );
}

/// The points of the net worth chart of S24, oldest first ([netWorthTrend]).
@immutable
final class NetWorthSeries {
  /// Creates the series of [points].
  new(List<NetWorthPoint> points) : points = List.unmodifiable(points);

  /// The points, oldest first.
  final List<NetWorthPoint> points;

  @override
  bool operator ==(Object other) =>
      other is NetWorthSeries && listEquals(other.points, points);

  @override
  int get hashCode => Object.hashAll(points);
}

/// The net worth trend of the open household; `null` while there is no
/// household or ledger state.
@riverpod
NetWorthSeries? netWorthSeries(Ref ref) {
  final household = ref.watch(
    currentHouseholdProvider.select((state) {
      final current = shownHouseholdOf(state);
      return current == null
          ? null
          : (startDay: current.periodStartDay, currency: current.mainCurrency);
    }),
  );
  final ledger = ref.watch(ledgerStateProvider).value;
  if (household == null || ledger == null) return null;
  return NetWorthSeries(
    netWorthTrend(
      ledger.snapshot,
      household.currency,
      startDay: household.startDay,
      today: ref.watch(appTodayProvider),
      goldTypes: ref.watch(goldTypesByCodeProvider),
    ),
  );
}

/// A set of account group IDs, `==` by value.
@immutable
final class GroupIds {
  /// Creates the set of [ids].
  new(Set<String> ids) : ids = Set.unmodifiable(ids);

  /// The group IDs.
  final Set<String> ids;

  @override
  bool operator ==(Object other) =>
      other is GroupIds && setEquals(other.ids, ids);

  @override
  int get hashCode => Object.hashAllUnordered(ids);
}

/// The IDs of the account groups that still hold a live shared account,
/// hidden ones too: S24 does not let the owner delete such a group.
@riverpod
GroupIds accountGroupsInUse(Ref ref) => GroupIds({
  for (final account in ref.watch(bookSnapshotProvider).accounts)
    if (account.deletedAt == null && account.visibility is SharedVisibility)
      ?account.groupId,
});

/// How many accounts are deleted ("Tài khoản tiền đã xoá (N)" on S24).
@riverpod
int deletedAccountCount(Ref ref) =>
    deletedAccounts(ref.watch(bookSnapshotProvider)).length;

/// The days of account [accountId] over [range] (S26, "Ngày"); `null` when
/// the account is gone.
@riverpod
detail.AccountDaysView? accountDaysView(
  Ref ref,
  String accountId,
  DayRange range,
) {
  final snapshot = ref.watch(bookSnapshotProvider);
  final account = snapshot.account(accountId);
  if (account == null || account.deletedAt != null) return null;
  return detail.accountDays(snapshot, account, range: range);
}

/// The periods of [year] of account [accountId] (S26, "Tháng"); `null` when
/// the account is gone.
@riverpod
detail.AccountRangesView? accountMonthsView(
  Ref ref,
  String accountId,
  int year,
  int startDay,
  CalendarDay today,
) {
  final snapshot = ref.watch(bookSnapshotProvider);
  final account = snapshot.account(accountId);
  if (account == null || account.deletedAt != null) return null;
  return detail.accountMonths(
    snapshot,
    account,
    year: year,
    startDay: startDay,
    today: today,
  );
}

/// The years of account [accountId] (S26, "Năm"); `null` when the account
/// is gone.
@riverpod
detail.AccountRangesView? accountYearsView(
  Ref ref,
  String accountId,
  int startDay,
  CalendarDay today,
) {
  final snapshot = ref.watch(bookSnapshotProvider);
  final account = snapshot.account(accountId);
  if (account == null || account.deletedAt != null) return null;
  return detail.accountYears(
    snapshot,
    account,
    startDay: startDay,
    today: today,
  );
}
