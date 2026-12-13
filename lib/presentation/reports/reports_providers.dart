import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/household/create_household.dart'
    show defaultPeriodStartDay;
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/period/report_range.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/reports/event_scope.dart';
import 'package:our_money/domain/reports/report_breakdowns.dart';
import 'package:our_money/presentation/book/book_providers.dart'
    show isLedgerLoading;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'reports_providers.g.dart';

/// The breakdowns of the "Báo cáo" tab (DESIGN `segmented-tabs`), in the
/// order of the tabs.
enum ReportsTab {
  /// By category ("Danh mục").
  category,

  /// By account ("Tài khoản tiền").
  account,

  /// By fund ("Quỹ").
  fund,

  /// By creator ("Người tạo").
  creator,
}

/// The top tabs of the reports (DESIGN `primary-tabs`), in order.
enum ReportsPrimaryTab {
  /// "Báo cáo": the breakdowns.
  report,

  /// "Xu hướng": Thu, Chi and Còn lại over 6 periods (Story 10.3).
  trend,

  /// "Ngân sách" (Story 10.1).
  budget,
}

/// The top tab of the reports in this session: "Báo cáo" by default. Back to
/// it when another household opens. Kept while the app runs, never stored;
/// the story "after an import" sets it to the budget tab to open it.
@Riverpod(keepAlive: true)
class ReportsPrimary extends _$ReportsPrimary {
  @override
  ReportsPrimaryTab build() {
    ref.watch(
      currentHouseholdProvider.select((household) => household.value?.id),
    );
    return ReportsPrimaryTab.report;
  }

  /// Shows [tab].
  // ignore: use_setters_to_change_properties
  void select(ReportsPrimaryTab tab) => state = tab;
}

/// What the user chose to see in the reports during this session: the
/// [kind] of range and a day it holds ([anchor], today when `null`), or the
/// [custom] range, the breakdown [tab], whether it shows the expense or
/// the income ([categoryKind]) and whether balance adjustments are left
/// out of the income and expense ([excludeAdjustments]).
///
/// Only the kind and a day are kept, never the bounds of a week, a period
/// or a year: they follow the household's settings and today
/// ([reportsRangeOf]). Apart from the book's range. Never stored on the
/// device or the server.
@immutable
final class ReportsChoice {
  /// Creates the choice; by default the expense by category of the period
  /// of today, balance adjustments counted.
  const new({
    this.kind = ReportRangeKind.period,
    this.anchor,
    this.custom,
    this.tab = ReportsTab.category,
    this.categoryKind = CategoryKind.expense,
    this.excludeAdjustments = false,
    this.eventScope = EventScope.all,
  }) : assert(
         (kind == ReportRangeKind.custom) == (custom != null),
         'a custom range, and only it, has its days',
       );

  /// The kind of range.
  final ReportRangeKind kind;

  /// A day of the range, or `null` for today; not used by a custom range.
  final CalendarDay? anchor;

  /// The days of a [ReportRangeKind.custom] range; `null` for any other
  /// kind.
  final DayRange? custom;

  /// The breakdown shown.
  final ReportsTab tab;

  /// Whether the breakdown shows the expense or the income ("Chi · Thu"),
  /// on the tabs by category, account and creator alike.
  final CategoryKind categoryKind;

  /// Whether balance adjustments are left out of the summary card and the
  /// breakdowns ("Loại Giao dịch điều chỉnh khỏi Thu/Chi"). Never written
  /// on a transaction.
  final bool excludeAdjustments;

  /// Which transactions count by their Đám tiệc (Story 15.3): all (the
  /// default), all but those of an event, or one event's. Never written on a
  /// transaction.
  final EventScope eventScope;

  /// The same choice on another range: [kind] from [anchor], or [custom].
  ReportsChoice _onRange(
    ReportRangeKind kind, {
    CalendarDay? anchor,
    DayRange? custom,
  }) => ReportsChoice(
    kind: kind,
    anchor: anchor,
    custom: custom,
    tab: tab,
    categoryKind: categoryKind,
    excludeAdjustments: excludeAdjustments,
    eventScope: eventScope,
  );

  /// The same choice on the same range, with [tab], [categoryKind] or
  /// [excludeAdjustments] changed.
  ReportsChoice _with({
    ReportsTab? tab,
    CategoryKind? categoryKind,
    bool? excludeAdjustments,
    EventScope? eventScope,
  }) => ReportsChoice(
    kind: kind,
    anchor: anchor,
    custom: custom,
    tab: tab ?? this.tab,
    categoryKind: categoryKind ?? this.categoryKind,
    excludeAdjustments: excludeAdjustments ?? this.excludeAdjustments,
    eventScope: eventScope ?? this.eventScope,
  );

  @override
  bool operator ==(Object other) =>
      other is ReportsChoice &&
      other.kind == kind &&
      other.anchor == anchor &&
      other.custom == custom &&
      other.tab == tab &&
      other.categoryKind == categoryKind &&
      other.excludeAdjustments == excludeAdjustments &&
      other.eventScope == eventScope;

  @override
  int get hashCode => Object.hash(
    kind,
    anchor,
    custom,
    tab,
    categoryKind,
    excludeAdjustments,
    eventScope,
  );

  @override
  String toString() =>
      'ReportsChoice(${kind.name}, $anchor, $custom, ${tab.name}, '
      '${categoryKind.name}${excludeAdjustments ? ', no adjustments' : ''}'
      '${eventScope.isAll ? '' : ', $eventScope'})';
}

/// The days of the range of [choice]: its [ReportsChoice.custom] range, or
/// the range of its kind that holds its anchor (or [today]), with periods
/// from day [startDay] and weeks from [weekStartDay] ([reportRangeOf]).
DayRange reportsRangeOf(
  ReportsChoice choice, {
  required CalendarDay today,
  required int startDay,
  required int weekStartDay,
}) =>
    choice.custom ??
    reportRangeOf(
      choice.kind,
      choice.anchor ?? today,
      startDay: startDay,
      weekStartDay: weekStartDay,
    );

/// The choice of the reports in this session ([ReportsChoice]): by default
/// the expense by category of the period of today, balance adjustments
/// counted. Back to the default when another household opens. Kept while
/// the app runs (when the user leaves the reports and comes back), never
/// stored, and apart from the book's range.
@Riverpod(keepAlive: true)
class ReportsSelection extends _$ReportsSelection {
  @override
  ReportsChoice build() {
    ref.watch(
      currentHouseholdProvider.select((household) => household.value?.id),
    );
    return const ReportsChoice();
  }

  /// Shows a range of [kind] (not [ReportRangeKind.custom]): the one that
  /// holds today when the range shown does, otherwise the one that holds
  /// the first day of the range shown. The same kind again changes nothing.
  /// [shown] is the reports on screen (their range and today).
  void selectKind(ReportRangeKind kind, {ReportsView? shown}) {
    assert(kind != ReportRangeKind.custom, 'use selectCustom');
    if (kind == state.kind) return;
    final (:range, :today) = _shown(shown);
    state = state._onRange(
      kind,
      anchor: range.contains(today) ? null : range.first,
    );
  }

  /// Shows the days of [range].
  void selectCustom(DayRange range) {
    state = state._onRange(ReportRangeKind.custom, custom: range);
  }

  /// Shows the range [step] ranges after the one shown (before it when
  /// [step] is negative), of the same kind ([shiftReportRange]). [shown] is
  /// the reports on screen (their range and today).
  void step(int step, {ReportsView? shown}) {
    final settings = _settings();
    final shifted = shiftReportRange(
      _shown(shown).range,
      state.kind,
      step,
      startDay: settings.startDay,
      weekStartDay: settings.weekStartDay,
    );
    state = state.kind == ReportRangeKind.custom
        ? state._onRange(ReportRangeKind.custom, custom: shifted)
        : state._onRange(
            state.kind,
            // The middle day: still in the same year or week when the
            // household's period start day or first day of the week
            // changes.
            anchor: shifted.first.addDays(shifted.dayCount ~/ 2),
          );
  }

  /// Shows the breakdown [tab].
  void selectTab(ReportsTab tab) {
    if (tab == state.tab) return;
    state = state._with(tab: tab);
  }

  /// Shows the expense or the income ("Chi · Thu").
  void selectCategoryKind(CategoryKind kind) {
    if (kind == state.categoryKind) return;
    state = state._with(categoryKind: kind);
  }

  /// Leaves balance adjustments out of the income and expense ([exclude])
  /// or counts them again.
  void setExcludeAdjustments(bool exclude) {
    if (exclude == state.excludeAdjustments) return;
    state = state._with(excludeAdjustments: exclude);
  }

  /// Counts the transactions by their Đám tiệc as [scope] says (Story 15.3).
  void setEventScope(EventScope scope) {
    if (scope == state.eventScope) return;
    state = state._with(eventScope: scope);
  }

  ({int startDay, int weekStartDay}) _settings() {
    final household = ref.read(currentHouseholdProvider).value;
    return (
      startDay: household?.periodStartDay ?? defaultPeriodStartDay,
      weekStartDay: household?.weekStartDay ?? defaultWeekStartDay,
    );
  }

  /// The range on screen and its today, from [shown] (the [ReportsView]
  /// the screen built from [reportsViewProvider], which this notifier
  /// cannot read: it depends on it); computed afresh only without one.
  ({DayRange range, CalendarDay today}) _shown(ReportsView? shown) {
    if (shown != null) return (range: shown.range, today: shown.today);
    final settings = _settings();
    final today = ref.read(appTodayProvider);
    return (
      range: reportsRangeOf(
        state,
        today: today,
        startDay: settings.startDay,
        weekStartDay: settings.weekStartDay,
      ),
      today: today,
    );
  }
}

/// What the reports (S16) show: the [range] of days of the session's
/// choice ([kind], [ReportsSelection]) in [currency], once the ledger has
/// [loaded], with the breakdown [tab], the [categoryKind] shown and
/// whether balance adjustments are left out ([excludeAdjustments]); the
/// expense and income of the range by category, by account and by creator,
/// and the flows of each fund ([funds]).
@immutable
final class ReportsView {
  /// Creates the view.
  new({
    required this.range,
    required this.kind,
    required this.today,
    required this.periodStartDay,
    required this.currency,
    required this.loaded,
    this.tab = ReportsTab.category,
    this.categoryKind = CategoryKind.expense,
    this.excludeAdjustments = false,
    this.eventScope = EventScope.all,
    this.eventTransactionsLeftOut = 0,
    CategoryBreakdown? expense,
    CategoryBreakdown? income,
    ReportBreakdown? accountExpense,
    ReportBreakdown? accountIncome,
    ReportBreakdown? creatorExpense,
    ReportBreakdown? creatorIncome,
    List<FundFlow> funds = const [],
  }) : expenseBreakdown =
           expense ?? CategoryBreakdown(kind: CategoryKind.expense),
       incomeBreakdown = income ?? CategoryBreakdown(kind: CategoryKind.income),
       accountExpenseBreakdown =
           accountExpense ?? ReportBreakdown(kind: CategoryKind.expense),
       accountIncomeBreakdown =
           accountIncome ?? ReportBreakdown(kind: CategoryKind.income),
       creatorExpenseBreakdown =
           creatorExpense ?? ReportBreakdown(kind: CategoryKind.expense),
       creatorIncomeBreakdown =
           creatorIncome ?? ReportBreakdown(kind: CategoryKind.income),
       funds = List.unmodifiable(funds);

  /// The days shown, both ends included.
  final DayRange range;

  /// The kind of [range].
  final ReportRangeKind kind;

  /// Today, on the device's calendar.
  final CalendarDay today;

  /// The day of the month the household's periods start on (1 to 28).
  final int periodStartDay;

  /// The ISO 4217 code of the household's main currency.
  final String currency;

  /// Whether the ledger had its first load; until then the breakdowns are
  /// empty and the reports show a skeleton.
  final bool loaded;

  /// The breakdown shown.
  final ReportsTab tab;

  /// Whether the breakdown shows the expense or the income.
  final CategoryKind categoryKind;

  /// Whether balance adjustments are left out of every figure below.
  final bool excludeAdjustments;

  /// Which transactions count by their Đám tiệc (Story 15.3).
  final EventScope eventScope;

  /// How many transactions of [range] that show are left out because they
  /// belong to a Đám tiệc, when [eventScope] leaves them out; otherwise 0.
  final int eventTransactionsLeftOut;

  /// The expense of [range] by category.
  final CategoryBreakdown expenseBreakdown;

  /// The income of [range] by category.
  final CategoryBreakdown incomeBreakdown;

  /// The expense of [range] by account.
  final ReportBreakdown accountExpenseBreakdown;

  /// The income of [range] by account.
  final ReportBreakdown accountIncomeBreakdown;

  /// The expense of [range] by creator.
  final ReportBreakdown creatorExpenseBreakdown;

  /// The income of [range] by creator.
  final ReportBreakdown creatorIncomeBreakdown;

  /// What came into and went out of each fund over [range].
  final List<FundFlow> funds;

  /// The income of the range: what its rows add up to.
  int get income => incomeBreakdown.total;

  /// The expense of the range: what its rows add up to.
  int get expense => expenseBreakdown.total;

  /// Whether at least one income or expense of the range counts, or a fund
  /// has a row.
  bool get hasData =>
      expenseBreakdown.rows.isNotEmpty ||
      incomeBreakdown.rows.isNotEmpty ||
      funds.isNotEmpty;

  /// The breakdown of [tab] and [categoryKind] drawn as a chart: by
  /// category (also for [ReportsTab.fund], which has no chart), by account
  /// or by creator.
  ChartBreakdown get shownBreakdown {
    final income = categoryKind == CategoryKind.income;
    return switch (tab) {
      ReportsTab.category ||
      ReportsTab.fund => income ? incomeBreakdown : expenseBreakdown,
      ReportsTab.account =>
        income ? accountIncomeBreakdown : accountExpenseBreakdown,
      ReportsTab.creator =>
        income ? creatorIncomeBreakdown : creatorExpenseBreakdown,
    };
  }

  /// [range] as a [Period] for the Period card: which day of it today is
  /// (0 when it does not hold today) and how many days it has.
  Period get period => Period(
    start: range.first.utcMidnight,
    end: range.last.utcMidnight,
    dayNumber: range.contains(today)
        ? today.utcMidnight.difference(range.first.utcMidnight).inDays + 1
        : 0,
    dayCount: range.dayCount,
  );

  /// Whether the Period card shows "Ngày x/y": only for a period that holds
  /// today.
  bool get showsDayOfPeriod =>
      kind == ReportRangeKind.period && range.contains(today);

  @override
  bool operator ==(Object other) =>
      other is ReportsView &&
      other.range == range &&
      other.kind == kind &&
      other.today == today &&
      other.periodStartDay == periodStartDay &&
      other.currency == currency &&
      other.loaded == loaded &&
      other.tab == tab &&
      other.categoryKind == categoryKind &&
      other.excludeAdjustments == excludeAdjustments &&
      other.eventScope == eventScope &&
      other.eventTransactionsLeftOut == eventTransactionsLeftOut &&
      other.expenseBreakdown == expenseBreakdown &&
      other.incomeBreakdown == incomeBreakdown &&
      other.accountExpenseBreakdown == accountExpenseBreakdown &&
      other.accountIncomeBreakdown == accountIncomeBreakdown &&
      other.creatorExpenseBreakdown == creatorExpenseBreakdown &&
      other.creatorIncomeBreakdown == creatorIncomeBreakdown &&
      _sameFunds(other.funds, funds);

  @override
  int get hashCode => Object.hash(
    range,
    kind,
    today,
    periodStartDay,
    currency,
    loaded,
    tab,
    categoryKind,
    excludeAdjustments,
    eventScope,
    eventTransactionsLeftOut,
    expenseBreakdown,
    incomeBreakdown,
    accountExpenseBreakdown,
    accountIncomeBreakdown,
    creatorExpenseBreakdown,
    creatorIncomeBreakdown,
    Object.hashAll(funds),
  );

  // Amounts are kept out of logs.
  @override
  String toString() =>
      'ReportsView(${kind.name}, $range, ${tab.name}, ${categoryKind.name}'
      '${excludeAdjustments ? ', no adjustments' : ''})';

  static bool _sameFunds(List<FundFlow> a, List<FundFlow> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The reports of the current household (S16): the range of the session's
/// choice ([reportsSelectionProvider], by default the period of today),
/// computed from the household's period start day and first day of the
/// week and the app clock ([reportsRangeOf]); its expense and income by
/// category ([categoryBreakdown], with subcategories as the household's
/// setting "Danh mục con" says), by account ([accountBreakdown]) and by
/// creator ([creatorBreakdown]), and its [fundFlows], all with balance
/// adjustments left out when the session's choice says so; `null` while
/// there is no household shown. Not loaded while the ledger is on its first
/// load ([isLedgerLoading]). Read only from the household's single ledger
/// ([ledgerStateProvider]), never its own query.
@riverpod
ReportsView? reportsView(Ref ref) {
  final household = ref.watch(
    currentHouseholdProvider.select(
      (state) => state.isLoading || state.hasError || state.value == null
          ? null
          : (
              startDay: state.value!.periodStartDay,
              weekStartDay: state.value!.weekStartDay,
              currency: state.value!.mainCurrency,
              subcategories: state.value!.subcategoriesEnabled,
            ),
    ),
  );
  if (household == null) return null;
  final choice = ref.watch(reportsSelectionProvider);
  final today = ref.watch(appTodayProvider);
  final range = reportsRangeOf(
    choice,
    today: today,
    startDay: household.startDay,
    weekStartDay: household.weekStartDay,
  );
  final ledgerState = ref.watch(ledgerStateProvider);
  final loaded = !isLedgerLoading(ledgerState);
  final snapshot = ledgerState.value?.snapshot ?? LedgerSnapshot();
  final exclude = choice.excludeAdjustments;
  final scope = choice.eventScope;
  CategoryBreakdown? byCategory(CategoryKind kind) => loaded
      ? categoryBreakdown(
          snapshot,
          from: range.first,
          to: range.last,
          mainCurrency: household.currency,
          kind: kind,
          subcategories: household.subcategories,
          excludeAdjustments: exclude,
          eventScope: scope,
        )
      : null;
  ReportBreakdown? byAccount(CategoryKind kind) => loaded
      ? accountBreakdown(
          snapshot,
          from: range.first,
          to: range.last,
          mainCurrency: household.currency,
          kind: kind,
          excludeAdjustments: exclude,
          eventScope: scope,
        )
      : null;
  ReportBreakdown? byCreator(CategoryKind kind) => loaded
      ? creatorBreakdown(
          snapshot,
          from: range.first,
          to: range.last,
          mainCurrency: household.currency,
          kind: kind,
          excludeAdjustments: exclude,
          eventScope: scope,
        )
      : null;
  return ReportsView(
    range: range,
    kind: choice.kind,
    today: today,
    periodStartDay: household.startDay,
    currency: household.currency,
    loaded: loaded,
    tab: choice.tab,
    categoryKind: choice.categoryKind,
    excludeAdjustments: exclude,
    eventScope: scope,
    eventTransactionsLeftOut: loaded && scope.isExcluded
        ? eventTransactionCount(snapshot, from: range.first, to: range.last)
        : 0,
    expense: byCategory(CategoryKind.expense),
    income: byCategory(CategoryKind.income),
    accountExpense: byAccount(CategoryKind.expense),
    accountIncome: byAccount(CategoryKind.income),
    creatorExpense: byCreator(CategoryKind.expense),
    creatorIncome: byCreator(CategoryKind.income),
    funds: loaded
        ? fundFlows(
            snapshot,
            from: range.first,
            to: range.last,
            mainCurrency: household.currency,
            excludeAdjustments: exclude,
            eventScope: scope,
          )
        : const [],
  );
}
