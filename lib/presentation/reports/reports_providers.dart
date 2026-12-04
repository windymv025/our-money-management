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
import 'package:our_money/presentation/book/book_providers.dart'
    show isLedgerLoading;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'reports_providers.g.dart';

/// The breakdowns of the "Báo cáo" tab (DESIGN `segmented-tabs`), in the
/// order of the tabs. Only [category] can be chosen so far: the others come
/// in Story 4.7.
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

/// What the user chose to see in the reports during this session: the
/// [kind] of range and a day it holds ([anchor], today when `null`), or the
/// [custom] range, the breakdown [tab] and whether it shows the expense or
/// the income ([categoryKind]).
///
/// Only the kind and a day are kept, never the bounds of a week, a period
/// or a year: they follow the household's settings and today
/// ([reportsRangeOf]). Apart from the book's range. Never stored on the
/// device or the server.
@immutable
final class ReportsChoice {
  /// Creates the choice; by default the expense by category of the period
  /// of today.
  const new({
    this.kind = ReportRangeKind.period,
    this.anchor,
    this.custom,
    this.tab = ReportsTab.category,
    this.categoryKind = CategoryKind.expense,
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

  /// Whether the breakdown shows the expense or the income ("Chi · Thu").
  final CategoryKind categoryKind;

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
  );

  @override
  bool operator ==(Object other) =>
      other is ReportsChoice &&
      other.kind == kind &&
      other.anchor == anchor &&
      other.custom == custom &&
      other.tab == tab &&
      other.categoryKind == categoryKind;

  @override
  int get hashCode => Object.hash(kind, anchor, custom, tab, categoryKind);

  @override
  String toString() =>
      'ReportsChoice(${kind.name}, $anchor, $custom, ${tab.name}, '
      '${categoryKind.name})';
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
/// the expense by category of the period of today. Back to the default
/// when another household opens. Kept while the app runs (when the user
/// leaves the reports and comes back), never stored, and apart from the
/// book's range.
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
    state = ReportsChoice(
      kind: state.kind,
      anchor: state.anchor,
      custom: state.custom,
      tab: tab,
      categoryKind: state.categoryKind,
    );
  }

  /// Shows the expense or the income ("Chi · Thu").
  void selectCategoryKind(CategoryKind kind) {
    if (kind == state.categoryKind) return;
    state = ReportsChoice(
      kind: state.kind,
      anchor: state.anchor,
      custom: state.custom,
      tab: state.tab,
      categoryKind: kind,
    );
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
    final today = CalendarDay.localDateOf(ref.read(appClockProvider)());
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
/// [loaded], with the breakdown [tab] and the [categoryKind] shown, and the
/// [expense] and [income] of the range by category.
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
    CategoryBreakdown? expense,
    CategoryBreakdown? income,
  }) : expenseBreakdown =
           expense ?? CategoryBreakdown(kind: CategoryKind.expense),
       incomeBreakdown = income ?? CategoryBreakdown(kind: CategoryKind.income);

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

  /// The expense of [range] by category.
  final CategoryBreakdown expenseBreakdown;

  /// The income of [range] by category.
  final CategoryBreakdown incomeBreakdown;

  /// The income of the range: what its rows add up to.
  int get income => incomeBreakdown.total;

  /// The expense of the range: what its rows add up to.
  int get expense => expenseBreakdown.total;

  /// Whether at least one income or expense of the range counts.
  bool get hasData =>
      expenseBreakdown.rows.isNotEmpty || incomeBreakdown.rows.isNotEmpty;

  /// The breakdown of [categoryKind].
  CategoryBreakdown get shownBreakdown =>
      categoryKind == CategoryKind.income ? incomeBreakdown : expenseBreakdown;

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
      other.expenseBreakdown == expenseBreakdown &&
      other.incomeBreakdown == incomeBreakdown;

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
    expenseBreakdown,
    incomeBreakdown,
  );

  // Amounts are kept out of logs.
  @override
  String toString() =>
      'ReportsView(${kind.name}, $range, ${tab.name}, ${categoryKind.name})';
}

/// The reports of the current household (S16): the range of the session's
/// choice ([reportsSelectionProvider], by default the period of today),
/// computed from the household's period start day and first day of the
/// week and the app clock ([reportsRangeOf]), and its expense and income by
/// category ([categoryBreakdown], with subcategories as the household's
/// setting "Danh mục con" says); `null` while there is no household shown.
/// Not loaded while the ledger is on its first load ([isLedgerLoading]).
/// Read only from the household's single ledger ([ledgerStateProvider]),
/// never its own query.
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
  final today = CalendarDay.localDateOf(ref.watch(appClockProvider)());
  final range = reportsRangeOf(
    choice,
    today: today,
    startDay: household.startDay,
    weekStartDay: household.weekStartDay,
  );
  final ledgerState = ref.watch(ledgerStateProvider);
  final loaded = !isLedgerLoading(ledgerState);
  final snapshot = ledgerState.value?.snapshot ?? LedgerSnapshot();
  CategoryBreakdown? breakdown(CategoryKind kind) => loaded
      ? categoryBreakdown(
          snapshot,
          from: range.first,
          to: range.last,
          mainCurrency: household.currency,
          kind: kind,
          subcategories: household.subcategories,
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
    expense: breakdown(CategoryKind.expense),
    income: breakdown(CategoryKind.income),
  );
}
