import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/household/create_household.dart'
    show defaultPeriodStartDay;
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/report_range.dart';
import 'package:our_money/domain/reports/account_detail.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/reports/book_filter.dart';
import 'package:our_money/presentation/accounts/accounts_providers.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'account_page_providers.g.dart';

/// How S26 groups the account's transactions.
enum AccountDetailMode {
  /// One period, day by day.
  day,

  /// One year, period by period.
  month,

  /// Every year.
  year,
}

/// What the user chose to see in the details of an account: the [mode], a
/// day of the period shown on Ngày ([periodDay]) and the [year] shown on
/// Tháng; `null` for the current ones.
@immutable
final class AccountPageChoice {
  /// Creates the choice; by default the days of the current period.
  const new({this.mode = AccountDetailMode.day, this.periodDay, this.year});

  /// How the transactions are grouped.
  final AccountDetailMode mode;

  /// A day of the period of Ngày.
  final CalendarDay? periodDay;

  /// The year of Tháng.
  final int? year;

  @override
  bool operator ==(Object other) =>
      other is AccountPageChoice &&
      other.mode == mode &&
      other.periodDay == periodDay &&
      other.year == year;

  @override
  int get hashCode => Object.hash(mode, periodDay, year);
}

/// The choice of the details of account [accountId], kept while they are
/// open.
@riverpod
class AccountPageSelection extends _$AccountPageSelection {
  @override
  AccountPageChoice build(String accountId) => const AccountPageChoice();

  int get _startDay =>
      ref.read(currentHouseholdProvider).value?.periodStartDay ??
      defaultPeriodStartDay;

  /// Groups the transactions as [mode].
  void selectMode(AccountDetailMode mode) => state = AccountPageChoice(
    mode: mode,
    periodDay: state.periodDay,
    year: state.year,
  );

  /// Shows the period or the year [step] after the one shown (before it when
  /// negative); nothing on Năm, which shows every year.
  void step(int step) {
    final today = ref.read(appTodayProvider);
    final startDay = _startDay;
    switch (state.mode) {
      case AccountDetailMode.day:
        final period = periodRangeOf(
          state.periodDay ?? today,
          startDay: startDay,
        );
        openPeriod(shiftPeriod(period, step, startDay: startDay).first);
      case AccountDetailMode.month:
        openYear((state.year ?? yearOf(today, startDay: startDay)) + step);
      case AccountDetailMode.year:
        break;
    }
  }

  /// Shows the days of the period that holds [day].
  void openPeriod(CalendarDay day) =>
      state = AccountPageChoice(periodDay: day, year: state.year);

  /// Shows the periods of [year].
  void openYear(int year) => state = AccountPageChoice(
    mode: AccountDetailMode.month,
    periodDay: state.periodDay,
    year: year,
  );
}

/// The search and filters of the details of account [accountId], kept while
/// they are open; never stored.
@riverpod
class AccountFilter extends _$AccountFilter with LedgerFilterActions {
  @override
  BookFilter build(String accountId) => BookFilter();
}

/// The days of account [accountId] (S26, "Ngày") as the book shows its own:
/// the period of [accountPageSelectionProvider] with what came in as income
/// and what went out as expense, the balance of the account at the end of
/// each day, and the results of [accountFilterProvider]. `null` when the
/// account is gone or no household is shown.
@riverpod
BookView? accountBookView(Ref ref, String accountId) {
  final settings = ref.watch(
    currentHouseholdProvider.select(
      (state) => state.value == null
          ? null
          : (
              startDay: state.value!.periodStartDay,
              weekStartDay: state.value!.weekStartDay,
            ),
    ),
  );
  if (settings == null) return null;
  final today = ref.watch(appTodayProvider);
  final range = periodRangeOf(
    ref.watch(
          accountPageSelectionProvider(accountId)
              .select((choice) => choice.periodDay),
        ) ??
        today,
    startDay: settings.startDay,
  );
  final view = ref.watch(accountDaysViewProvider(accountId, range));
  final snapshot = ref.watch(bookSnapshotProvider);
  final account = snapshot.account(accountId);
  if (view == null || account == null) return null;
  final filter = ref.watch(accountFilterProvider(accountId)).within(range);
  BookDay bookDay(AccountDay day) => BookDay(
    day: day.day,
    income: day.totals.inflow,
    expense: day.totals.outflow,
    entries: day.entries,
  );
  return BookView(
    accountId: accountId,
    range: range,
    kind: ReportRangeKind.period,
    today: today,
    periodStartDay: settings.startDay,
    weekStartDay: settings.weekStartDay,
    currency: account.currency,
    loaded: true,
    closingBalances: {
      if (!filter.isActive)
        for (final day in view.days) day.day: ?day.totals.closingBalance,
    },
    closingBalance: view.totals.closingBalance,
    filter: filter,
    days: [for (final day in view.days) bookDay(day)],
    results: filter.isActive
        ? [
            for (final day in matchingAccountDays(
              view,
              account,
              snapshot,
              where: filter.matcher(snapshot),
              range: filter.effectiveRange(range),
            ))
              bookDay(day),
          ]
        : null,
  );
}
