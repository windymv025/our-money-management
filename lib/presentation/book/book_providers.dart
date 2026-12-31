import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/day_notes/day_note_use_cases.dart';
import 'package:our_money/domain/household/create_household.dart'
    show defaultPeriodStartDay;
import 'package:our_money/domain/household/private_fund_targets.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/period/report_range.dart';
import 'package:our_money/domain/reports/account_detail.dart';
import 'package:our_money/domain/reports/account_expenses.dart';
import 'package:our_money/domain/reports/book_days.dart' hide recentEntries;
import 'package:our_money/domain/reports/book_days.dart'
    as book_days
    show recentEntries;
import 'package:our_money/domain/reports/book_filter.dart';
import 'package:our_money/domain/reports/carry_over.dart';
import 'package:our_money/domain/reports/net_worth.dart';
import 'package:our_money/domain/settings/user_settings.dart'
    show BookOpeningView;
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/presentation/book/book_labels.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'book_providers.g.dart';

/// How many rows Home's "Giao dịch gần đây" shows (UX-DR124).
const int homeRecentCount = 5;

/// The ways the book shows its range (DESIGN `view-switcher`, UX-DR187),
/// in the order of the switcher.
enum BookViewMode {
  /// The transactions day by day (S13 "Sổ › Ngày").
  day,

  /// The range as a calendar, a row per week.
  calendar,

  /// The totals of each week (Story 4.3).
  week,

  /// The totals of each period of the year (Story 4.3).
  month,

  /// The summary of the range (Story 4.4).
  summary,

  /// Every day note of the household, newest first (Story 11.3); not
  /// limited to the range.
  notes,
}

/// What the user chose to see in the book during this session: the [mode],
/// the [kind] of range and a day it holds ([anchor], today when `null`),
/// or the [custom] range, the day the day list opens at ([focusDay]), and
/// the year the "Tháng" view shows after ‹ or › ([year]).
///
/// Only the kind and a day are kept, never the bounds of a week, a period
/// or a year: they follow the household's settings and today
/// ([bookRangeOf]). Never stored on the device or the server.
@immutable
final class BookChoice {
  /// Creates the choice; by default the day list of the period of today.
  const new({
    this.mode = BookViewMode.day,
    this.kind = ReportRangeKind.period,
    this.anchor,
    this.custom,
    this.focusDay,
    this.year,
  }) : assert(
         (kind == ReportRangeKind.custom) == (custom != null),
         'a custom range, and only it, has its days',
       );

  /// How the book shows the range.
  final BookViewMode mode;

  /// The kind of range.
  final ReportRangeKind kind;

  /// A day of the range, or `null` for today; not used by a custom range.
  final CalendarDay? anchor;

  /// The days of a [ReportRangeKind.custom] range; `null` for any other
  /// kind.
  final DayRange? custom;

  /// The day whose group the day list starts at (a day tapped in the
  /// calendar), or `null` for the top of the list.
  final CalendarDay? focusDay;

  /// The year of the reports ([yearRange]) the "Tháng" view shows, once ‹
  /// or › chose it there; `null` for the year of the range of [kind] (the
  /// year of today when that range holds today). Only for
  /// [BookViewMode.month]: every other change of the choice drops it.
  final int? year;

  @override
  bool operator ==(Object other) =>
      other is BookChoice &&
      other.mode == mode &&
      other.kind == kind &&
      other.anchor == anchor &&
      other.custom == custom &&
      other.focusDay == focusDay &&
      other.year == year;

  @override
  int get hashCode => Object.hash(mode, kind, anchor, custom, focusDay, year);

  @override
  String toString() =>
      'BookChoice(${mode.name}, ${kind.name}, $anchor, $custom, $focusDay, '
      '$year)';
}

/// The days of the range of [choice]: its [BookChoice.custom] range, or the
/// range of its kind that holds its anchor (or [today]), with periods from
/// day [startDay] and weeks from [weekStartDay] ([reportRangeOf]).
///
/// The "Tháng" view always shows a year of 12 periods ([yearRange]): its
/// [BookChoice.year], or else the year of today when that range holds
/// today, otherwise the year of its first day.
DayRange bookRangeOf(
  BookChoice choice, {
  required CalendarDay today,
  required int startDay,
  required int weekStartDay,
}) {
  final base = _baseRangeOf(
    choice,
    today: today,
    startDay: startDay,
    weekStartDay: weekStartDay,
  );
  if (choice.mode != BookViewMode.month) return base;
  final year =
      choice.year ??
      yearOf(base.contains(today) ? today : base.first, startDay: startDay);
  return yearRange(year, startDay: startDay);
}

/// The kind of the range the book shows for [choice]: a year in the
/// "Tháng" view ([bookRangeOf]), otherwise the kind chosen.
ReportRangeKind bookShownKindOf(BookChoice choice) =>
    choice.mode == BookViewMode.month ? ReportRangeKind.year : choice.kind;

/// The range of [choice]'s kind that holds its anchor (or [today]), or its
/// custom range, whatever its view.
DayRange _baseRangeOf(
  BookChoice choice, {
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

/// [day] [years] years later (earlier when negative), on the same day of
/// the same month, or on the last day of that month when it has no such
/// day (29 February).
CalendarDay _addYears(CalendarDay day, int years) {
  final lastDay = CalendarDay(day.year + years, day.month + 1, 1).addDays(-1);
  return CalendarDay(
    day.year + years,
    day.month,
    day.day > lastDay.day ? lastDay.day : day.day,
  );
}

/// The choice of the book in this session ([BookChoice]): by default the
/// day list of the period of today. Back to the default when another
/// household opens. Kept while the app runs, never stored.
@Riverpod(keepAlive: true)
class BookSelection extends _$BookSelection {
  bool _openingViewApplied = false;

  @override
  BookChoice build() {
    ref.watch(
      currentHouseholdProvider.select((household) => household.value?.id),
    );
    _openingViewApplied = false;
    return const BookChoice();
  }

  /// Whether the opening view of this session (and household) was applied.
  bool get openingViewApplied => _openingViewApplied;

  /// Starts the book on [view] (Story 13.2), once per session and household:
  /// only while the choice is still the untouched default, so a switch the
  /// user made is never overridden.
  void applyOpeningView(BookOpeningView view) {
    if (_openingViewApplied) return;
    _openingViewApplied = true;
    if (state != const BookChoice()) return;
    if (view == BookOpeningView.calendar) selectMode(BookViewMode.calendar);
  }

  /// Shows the range as [mode]; the day list starts at its top.
  void selectMode(BookViewMode mode) {
    if (mode == state.mode && state.focusDay == null) return;
    state = BookChoice(
      mode: mode,
      kind: state.kind,
      anchor: state.anchor,
      custom: state.custom,
    );
  }

  /// Shows a range of [kind] (not [ReportRangeKind.custom]): the one that
  /// holds today when the range shown does, otherwise the one that holds
  /// the first day of the range shown, in the same view ("Ngày" instead of
  /// "Tháng"). The same kind again changes nothing. [shown] is the book on
  /// screen (its range and today).
  void selectKind(ReportRangeKind kind, {BookView? shown}) {
    assert(kind != ReportRangeKind.custom, 'use selectCustom');
    final mode = _modeAfterSheet();
    if (kind == state.kind && mode == state.mode) return;
    final (:range, :today) = _shown(shown);
    state = BookChoice(
      mode: mode,
      kind: kind,
      anchor: range.contains(today) ? null : range.first,
    );
  }

  /// Shows the days of [range], in the same view ("Ngày" instead of
  /// "Tháng").
  void selectCustom(DayRange range) {
    state = BookChoice(
      mode: _modeAfterSheet(),
      kind: ReportRangeKind.custom,
      custom: range,
    );
  }

  /// Shows the range [step] ranges after the one shown (before it when
  /// [step] is negative), of the same kind ([shiftReportRange]). [shown]
  /// is the book on screen (its range and today).
  ///
  /// In the "Tháng" view: the year [step] years after the one shown, and
  /// the range of the chosen kind moves along by [step] years (from today
  /// when it holds today, otherwise from its middle day; a custom range
  /// moves both ends), so the other views then show that year too, as in
  /// Money Manager.
  void step(int step, {BookView? shown}) {
    final settings = _settings();
    if (state.mode == BookViewMode.month) {
      final (:range, :today) = _shown(shown);
      final custom = state.custom;
      final base = _baseRangeOf(
        state,
        today: today,
        startDay: settings.startDay,
        weekStartDay: settings.weekStartDay,
      );
      final from = base.contains(today)
          ? today
          : base.first.addDays(base.dayCount ~/ 2);
      state = BookChoice(
        mode: BookViewMode.month,
        kind: state.kind,
        anchor: custom == null ? _addYears(from, step) : null,
        custom: custom == null
            ? null
            : DayRange(
                _addYears(custom.first, step),
                _addYears(custom.last, step),
              ),
        year: yearOf(range.first, startDay: settings.startDay) + step,
      );
      return;
    }
    final shifted = shiftReportRange(
      _shown(shown).range,
      state.kind,
      step,
      startDay: settings.startDay,
      weekStartDay: settings.weekStartDay,
    );
    state = state.kind == ReportRangeKind.custom
        ? BookChoice(
            mode: state.mode,
            kind: ReportRangeKind.custom,
            custom: shifted,
          )
        : BookChoice(
            mode: state.mode,
            kind: state.kind,
            // The middle day: still in the same year or week when the
            // household's period start day or first day of the week
            // changes.
            anchor: shifted.first.addDays(shifted.dayCount ~/ 2),
          );
  }

  /// Shows the day list of [range] (a row of the "Tuần" or "Tháng" view),
  /// at its top: as a week or a period when it is a whole one of the
  /// household ([exactKindOf]), so ‹ and › then go on by week or period;
  /// otherwise as a custom range of exactly its days.
  void openRange(DayRange range) {
    final settings = _settings();
    final kind = exactKindOf(
      range,
      startDay: settings.startDay,
      weekStartDay: settings.weekStartDay,
    );
    state = kind == ReportRangeKind.custom
        ? BookChoice(kind: kind, custom: range)
        : BookChoice(kind: kind, anchor: range.first);
  }

  /// Shows the day list of the same range, starting at the group of [day]
  /// (a day of the calendar).
  void openDay(CalendarDay day) {
    state = BookChoice(
      kind: state.kind,
      anchor: state.anchor,
      custom: state.custom,
      focusDay: day,
    );
  }

  /// The view after a choice in the sheet "Khoảng báo cáo": the same, but
  /// "Ngày" instead of "Tháng", which always shows a year. The sheet opens
  /// in "Tháng" only on an expanded window (no switcher there), so it is
  /// the way out of the year.
  BookViewMode _modeAfterSheet() =>
      state.mode == BookViewMode.month ? BookViewMode.day : state.mode;

  ({int startDay, int weekStartDay}) _settings() {
    final household = ref.read(currentHouseholdProvider).value;
    return (
      startDay: household?.periodStartDay ?? defaultPeriodStartDay,
      weekStartDay: household?.weekStartDay ?? defaultWeekStartDay,
    );
  }

  /// The range on screen and its today, from [shown] (the [BookView] the
  /// screen built from [bookViewProvider], which this notifier cannot read:
  /// it depends on it); computed afresh only without one.
  ({DayRange range, CalendarDay today}) _shown(BookView? shown) {
    if (shown != null) return (range: shown.range, today: shown.today);
    final settings = _settings();
    final today = ref.read(appTodayProvider);
    return (
      range: bookRangeOf(
        state,
        today: today,
        startDay: settings.startDay,
        weekStartDay: settings.weekStartDay,
      ),
      today: today,
    );
  }
}

/// What the book (S13, S14) shows: the [range] of days of the session's
/// choice ([kind], [BookSelection]) and its [days] ([bookDays]) in
/// [currency], once the ledger has [loaded], shown as [mode] (from
/// [focusDay] for the day list), with the search and filters of the
/// session ([filter]) and the days they keep ([results]).
@immutable
final class BookView {
  /// Creates the view.
  new({
    required this.range,
    required this.kind,
    required this.today,
    required this.periodStartDay,
    required this.weekStartDay,
    required this.currency,
    required this.loaded,
    required List<BookDay> days,
    this.accountId,
    Map<CalendarDay, int> closingBalances = const {},
    this.closingBalance,
    this.carryOver,
    this.mode = BookViewMode.day,
    this.focusDay,
    BookFilter? filter,
    List<BookDay>? results,
    List<DayNote> dayNotes = const [],
    List<DayNote> notes = const [],
  }) : days = List.unmodifiable(days),
       closingBalances = Map.unmodifiable(closingBalances),
       dayNotes = List.unmodifiable(dayNotes),
       notes = List.unmodifiable(notes),
       filter = filter ?? BookFilter(),
       results = results == null ? null : List.unmodifiable(results);

  /// The account whose transactions the view lists (its details, S26), with
  /// amounts and balances in the account's currency; `null` for the book.
  final String? accountId;

  /// The balance at the end of each day of the list, in minor units of
  /// [currency]: the household's net worth in the book ([netWorthByDay]), the
  /// balance of the account in its details. Empty when the days show none
  /// (searched or filtered, a debit card).
  final Map<CalendarDay, int> closingBalances;

  /// The same balance at the end of [range]; `null` when it does not show.
  final int? closingBalance;

  /// The days shown, both ends included.
  final DayRange range;

  /// The kind of [range]: [ReportRangeKind.year] in the "Tháng" view
  /// ([bookShownKindOf]).
  final ReportRangeKind kind;

  /// Today, on the device's calendar.
  final CalendarDay today;

  /// The day of the month the household's periods start on (1 to 28).
  final int periodStartDay;

  /// The household's first day of the week (`DateTime.monday` to
  /// `DateTime.sunday`).
  final int weekStartDay;

  /// The code of the currency of the totals: the household's main currency,
  /// or that of the account of [accountId].
  final String currency;

  /// Whether the ledger had its first load; until then [days] is empty and
  /// the book shows a skeleton.
  final bool loaded;

  /// The days of [range] that have transactions, newest first.
  final List<BookDay> days;

  /// What the period of [range] carries from the periods before it
  /// ("Chuyển từ Kỳ trước", FR-54, [carryOverInto]), in minor units of
  /// [currency]; `null` when carry-over is off, [range] is not a period,
  /// the view is not "Ngày", "Lịch" or "Tổng kết", or no earlier period has
  /// a transaction. Only those three views show it; the totals of [income]
  /// and [expense] never hold it.
  final int? carryOver;

  /// How the book shows [range].
  final BookViewMode mode;

  /// The day the day list starts at, or `null` for its top.
  final CalendarDay? focusDay;

  /// The search and filters of the session as they apply to [range]
  /// ([BookFilter.within]: without days that do not lie within it).
  final BookFilter filter;

  /// The days of the results of [filter] ([bookDays] with its
  /// [BookFilter.matcher], over its [BookFilter.effectiveRange]), newest
  /// first; `null` when [filter] keeps everything. Only the day list and
  /// the book table show them; the other views always show [days].
  final List<BookDay>? results;

  /// The day notes the day list and the calendar show (Story 11.3): the
  /// live notes of the days of [range] (of the days the results come from
  /// while [filter] is on) that [filter] keeps, newest first. They are not
  /// rows of [days] and never change a total.
  final List<DayNote> dayNotes;

  /// The notes of the "Notes" view: every live day note of the household
  /// that [filter] keeps, newest first, whatever the range.
  final List<DayNote> notes;

  /// How many rows the results have ("N Giao dịch khớp"); 0 without
  /// results.
  int get resultCount =>
      results?.fold<int>(0, (sum, day) => sum + day.entries.length) ?? 0;

  /// The income of the results: the sum of their days' income.
  int get resultIncome =>
      results?.fold<int>(0, (sum, day) => sum + day.income) ?? 0;

  /// The expense of the results: the sum of their days' expense.
  int get resultExpense =>
      results?.fold<int>(0, (sum, day) => sum + day.expense) ?? 0;

  /// The income of the range: the sum of the days' income.
  int get income => days.fold(0, (sum, day) => sum + day.income);

  /// The expense of the range: the sum of the days' expense.
  int get expense => days.fold(0, (sum, day) => sum + day.expense);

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
      other is BookView &&
      other.accountId == accountId &&
      other.closingBalance == closingBalance &&
      mapEquals(other.closingBalances, closingBalances) &&
      other.range == range &&
      other.kind == kind &&
      other.today == today &&
      other.periodStartDay == periodStartDay &&
      other.weekStartDay == weekStartDay &&
      other.currency == currency &&
      other.loaded == loaded &&
      other.carryOver == carryOver &&
      other.mode == mode &&
      other.focusDay == focusDay &&
      other.filter == filter &&
      _sameNotes(other.dayNotes, dayNotes) &&
      _sameNotes(other.notes, notes) &&
      _sameDays(other.days, days) &&
      _sameResults(other.results, results);

  @override
  int get hashCode => Object.hash(
    accountId,
    closingBalance,
    range,
    kind,
    today,
    periodStartDay,
    weekStartDay,
    currency,
    loaded,
    carryOver,
    mode,
    focusDay,
    filter,
    Object.hashAll(dayNotes),
    Object.hashAll(notes),
    Object.hashAll(days),
    switch (results) {
      final results? => Object.hashAll(results),
      null => null,
    },
  );
}

bool _sameNotes(List<DayNote> a, List<DayNote> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _sameResults(List<BookDay>? a, List<BookDay>? b) {
  if (a == null || b == null) return a == b;
  return _sameDays(a, b);
}

bool _sameDays(List<BookDay> a, List<BookDay> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Whether the ledger [state] is on its first load: no state yet, or a
/// ledger that has not had every first snapshot. Without a ledger at all
/// (no household open) it is not loading: it is empty.
bool isLedgerLoading(AsyncValue<LedgerState?> state) {
  final ledger = state.value;
  return (state.isLoading && !state.hasValue) ||
      (ledger != null && !ledger.loaded);
}

/// The book of the current household (S13, S14): the range of the
/// session's choice ([bookSelectionProvider], by default the period of
/// today), computed from the household's period start day and first day of
/// the week and the app clock ([bookRangeOf]), and the days of that range
/// ([bookDays]), with the results of the session's search and filters
/// ([bookFilterProvider], Story 4.5) while they keep less than everything;
/// `null` while there is no household shown. Not loaded while
/// the ledger is on its first load ([isLedgerLoading]). Read only from the
/// household's single ledger ([ledgerStateProvider]), never its own query.
@riverpod
BookView? bookView(Ref ref) {
  final household = ref.watch(
    currentHouseholdProvider.select(
      (state) => state.isLoading || state.hasError || state.value == null
          ? null
          : (
              startDay: state.value!.periodStartDay,
              weekStartDay: state.value!.weekStartDay,
              currency: state.value!.mainCurrency,
              carryOver: state.value!.carryOverEnabled,
            ),
    ),
  );
  if (household == null) return null;
  final choice = ref.watch(bookSelectionProvider);
  final today = ref.watch(appTodayProvider);
  final range = bookRangeOf(
    choice,
    today: today,
    startDay: household.startDay,
    weekStartDay: household.weekStartDay,
  );
  final ledgerState = ref.watch(ledgerStateProvider);
  final loaded = !isLedgerLoading(ledgerState);
  final snapshot = ledgerState.value?.snapshot ?? LedgerSnapshot();
  final filter = ref.watch(bookFilterProvider).within(range);
  final resultRange = filter.effectiveRange(range);
  final notes = loaded ? matchingDayNotes(snapshot, filter) : const <DayNote>[];
  // Only the day list and the Notes view are searched and filtered: the
  // other views show every live note of their range.
  final filtered =
      choice.mode == BookViewMode.day || choice.mode == BookViewMode.notes;
  final noteSource = !loaded || filtered ? notes : liveDayNotes(snapshot);
  final noteRange = filtered && filter.isActive ? resultRange : range;
  final days = loaded
      ? bookDays(
          snapshot,
          from: range.first,
          to: range.last,
          mainCurrency: household.currency,
        )
      : const <BookDay>[];
  final dayNotes = [
    for (final note in noteSource)
      if (CalendarDay.tryParse(note.occurredOn) case final day?
          when noteRange.contains(day))
        note,
  ];
  // The balances are those of whole days: none next to the rows of a search
  // or a filter.
  final balances = !loaded || (filtered && filter.isActive)
      ? const <CalendarDay, int>{}
      : netWorthByDay(
          snapshot,
          household.currency,
          days: [
            range.last,
            if (choice.mode == BookViewMode.day) ...[
              for (final day in days) day.day,
              for (final note in dayNotes)
                ?CalendarDay.tryParse(note.occurredOn),
            ],
          ],
          goldTypes: ref.watch(goldTypesByCodeProvider),
        );
  return BookView(
    closingBalances: balances,
    closingBalance: balances[range.last],
    range: range,
    kind: bookShownKindOf(choice),
    today: today,
    periodStartDay: household.startDay,
    weekStartDay: household.weekStartDay,
    currency: household.currency,
    loaded: loaded,
    carryOver:
        loaded &&
            household.carryOver &&
            choice.kind == ReportRangeKind.period &&
            choice.mode != BookViewMode.week &&
            choice.mode != BookViewMode.month &&
            choice.mode != BookViewMode.notes
        ? carryOverInto(
            snapshot,
            periodStart: range.first,
            mainCurrency: household.currency,
          )
        : null,
    mode: choice.mode,
    focusDay: choice.focusDay,
    filter: filter,
    days: days,
    results: loaded && filter.isActive
        ? bookDays(
            snapshot,
            from: resultRange.first,
            to: resultRange.last,
            mainCurrency: household.currency,
            where: filter.matcher(snapshot),
          )
        : null,
    notes: notes,
    dayNotes: dayNotes,
  );
}

/// What the search field and the filters change: the filter of the book
/// ([BookFilterNotifier]) or that of the details of an account.
mixin LedgerFilterActions {
  /// The filter now.
  BookFilter get state;

  /// Replaces the filter.
  set state(BookFilter value);

  /// Searches the notes for [query] (trimmed when matched).
  void setQuery(String query) {
    if (query == state.query) return;
    state = state.copyWith(query: query);
  }

  /// Keeps the transactions of the accounts [ids] and of the accounts of
  /// the [types].
  void setAccounts(Set<String> ids, Set<AccountType> types) {
    state = state.copyWith(accountIds: ids, accountTypes: types);
  }

  /// Keeps the transactions of the categories [ids] and of their
  /// subcategories.
  void setCategories(Set<String> ids) {
    state = state.copyWith(categoryIds: ids);
  }

  /// Keeps the transactions created by the members [uids].
  void setCreators(Set<String> uids) {
    state = state.copyWith(creators: uids);
  }

  /// Keeps the transactions with one of [tags].
  void setTags(Set<String> tags) {
    state = state.copyWith(tags: tags);
  }

  /// Keeps the transactions linked to one of the events [ids] (Story 15.3).
  void setEventIds(Set<String> ids) {
    state = state.copyWith(eventIds: ids);
  }

  /// Keeps the transactions of the [kinds].
  void setKinds(Set<TransactionKind> kinds) {
    state = state.copyWith(kinds: kinds);
  }

  /// Keeps the transactions of [days], or of the whole range when `null`.
  void setDays(DayRange? days) {
    state = days == null
        ? state.without(BookFilterField.days)
        : state.copyWith(days: days);
  }

  /// Drops the condition of [field].
  void clear(BookFilterField field) {
    state = state.without(field);
  }

  /// Drops the query and every condition.
  void clearAll() {
    final none = BookFilter();
    if (state != none) state = none;
  }
}

/// The search and filters of the book in this session ([BookFilter]): by
/// default none. Back to none when another household opens and when the
/// user goes to a destination other than the book (the shell clears it);
/// kept when the view, the range, the orientation or the window size
/// change. Never stored on the device or the server.
@Riverpod(keepAlive: true, name: 'bookFilterProvider')
class BookFilterNotifier extends _$BookFilterNotifier with LedgerFilterActions {
  @override
  BookFilter build() {
    ref.watch(
      currentHouseholdProvider.select((household) => household.value?.id),
    );
    return BookFilter();
  }
}

/// The statement of the one account the book is filtered on (the account
/// card of S14, [accountStatement]), over the days of the results
/// ([BookFilter.effectiveRange]) and ignoring the other conditions, so it
/// matches the account's own details (S26). `null` unless the account chip
/// holds exactly one live account and no type, and while the book is not
/// loaded.
@riverpod
AccountStatement? bookAccountStatement(Ref ref) {
  final view = ref.watch(
    bookViewProvider.select(
      (view) => view == null || !view.loaded
          ? null
          : (range: view.range, filter: view.filter),
    ),
  );
  if (view == null) return null;
  final filter = view.filter;
  if (filter.accountIds.length != 1 || filter.accountTypes.isNotEmpty) {
    return null;
  }
  final snapshot = ref.watch(bookSnapshotProvider);
  final account = snapshot.account(filter.accountIds.single);
  if (account == null || account.deletedAt != null) return null;
  return accountStatement(
    snapshot,
    account,
    range: filter.effectiveRange(view.range),
  );
}

/// The [homeRecentCount] newest rows of the open household's book (Home
/// "Giao dịch gần đây", [book_days.recentEntries]); `null` while the
/// ledger is on its first load ([isLedgerLoading]).
@riverpod
List<BookEntry>? recentEntries(Ref ref) {
  final ledgerState = ref.watch(ledgerStateProvider);
  if (isLedgerLoading(ledgerState)) return null;
  return book_days.recentEntries(
    ledgerState.value?.snapshot ?? LedgerSnapshot(),
    // Explicit, so Home's count does not hang on the default.
    // ignore: avoid_redundant_argument_values
    count: homeRecentCount,
  );
}

/// The ledger snapshot of the open household, empty while there is none.
@riverpod
LedgerSnapshot bookSnapshot(Ref ref) =>
    ref.watch(ledgerStateProvider).value?.snapshot ?? LedgerSnapshot();

/// The account, category and event names of the open household, for the
/// rows of a list that label by name (S31, S32): [BookLabelSource] without
/// member names, `==` by those names only.
@riverpod
BookLabelSource ledgerNames(Ref ref) => BookLabelSource(
  snapshot: ref.watch(bookSnapshotProvider),
  memberNames: null,
  fundOwnerNames: null,
);

/// The names the rows of a list look labels up in ([BookLabelSource]): the
/// ledger and the member names, `==` by the accounts, categories, events
/// and names only, so a row watching it is not rebuilt by an edit of a
/// transaction or by a members stream that repeats the same names.
@riverpod
BookLabelSource bookLabelSource(Ref ref) => BookLabelSource(
  snapshot: ref.watch(bookSnapshotProvider),
  memberNames: ref.watch(memberNamesProvider).value,
  fundOwnerNames: ref.watch(fundOwnerNamesProvider).value,
);

/// The expense of each account over the range of the book (its "Tổng
/// kết", [expenseByAccount]): empty while there is no household shown or
/// the ledger is on its first load. Read only from the household's single
/// ledger, never its own query.
@riverpod
List<AccountExpense> bookAccountExpenses(Ref ref) {
  final view = ref.watch(
    bookViewProvider.select(
      (view) => view == null || !view.loaded
          ? null
          : (range: view.range, currency: view.currency),
    ),
  );
  if (view == null) return const [];
  return expenseByAccount(
    ref.watch(bookSnapshotProvider),
    from: view.range.first,
    to: view.range.last,
    mainCurrency: view.currency,
  );
}

/// The name of every member document of the current household by uid
/// (`null` for a member without a name), whatever the member's status, so
/// a member who left keeps their name on their transactions (FR-6):
/// loading until the members are read, then every change.
@riverpod
Stream<Map<String, String?>> memberNames(Ref ref) {
  final householdId = ref.watch(
    currentHouseholdProvider.select((household) => household.value?.id),
  );
  if (householdId == null) return const Stream.empty();
  return ref
      .watch(membersRepositoryProvider)
      .watchMembers(householdId)
      .map(
        (members) => {
          for (final member in members) member.uid: member.displayName,
        },
      );
}

/// The name of the member of every membership of the current household by
/// `membership_id` (`null` for a member without a name), whatever the
/// member's status, so the private fund of another member reads "Tài khoản
/// riêng của `tên`" (Story 6.3): loading until the members are read, then every
/// change. Past memberships of a member who joined again count too
/// ([fundOwnerNamesOf], Story 6.6), so old transfers keep the name. A
/// member document without any membership is left out.
@riverpod
Stream<Map<String, String?>> fundOwnerNames(Ref ref) {
  final householdId = ref.watch(
    currentHouseholdProvider.select((household) => household.value?.id),
  );
  if (householdId == null) return const Stream.empty();
  return ref
      .watch(membersRepositoryProvider)
      .watchMembers(householdId)
      .map(fundOwnerNamesOf);
}

/// The IDs of the documents of the current household that wait to sync on
/// this device (the outbox, AD-20): empty while nothing waits, while the
/// changes load, and for documents written on another device.
@riverpod
Set<String> pendingIds(Ref ref) {
  final householdId = ref.watch(
    currentHouseholdProvider.select((household) => household.value?.id),
  );
  if (householdId == null) return const {};
  return ref.watch(
    pendingChangesProvider.select(
      (changes) => changes.value?.pendingIdsOf(householdId) ?? const {},
    ),
  );
}
