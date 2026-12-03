import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/household/create_household.dart'
    show defaultPeriodStartDay;
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/period/report_range.dart';
import 'package:our_money/domain/reports/book_days.dart' hide recentEntries;
import 'package:our_money/domain/reports/book_days.dart'
    as book_days
    show recentEntries;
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
}

/// What the user chose to see in the book during this session: the [mode],
/// the [kind] of range and a day it holds ([anchor], today when `null`),
/// or the [custom] range, and the day the day list opens at ([focusDay]).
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

  @override
  bool operator ==(Object other) =>
      other is BookChoice &&
      other.mode == mode &&
      other.kind == kind &&
      other.anchor == anchor &&
      other.custom == custom &&
      other.focusDay == focusDay;

  @override
  int get hashCode => Object.hash(mode, kind, anchor, custom, focusDay);

  @override
  String toString() =>
      'BookChoice(${mode.name}, ${kind.name}, $anchor, $custom, $focusDay)';
}

/// The days of the range of [choice]: its [BookChoice.custom] range, or the
/// range of its kind that holds its anchor (or [today]), with periods from
/// day [startDay] and weeks from [weekStartDay] ([reportRangeOf]).
DayRange bookRangeOf(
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

/// The choice of the book in this session ([BookChoice]): by default the
/// day list of the period of today. Back to the default when another
/// household opens. Kept while the app runs, never stored.
@Riverpod(keepAlive: true)
class BookSelection extends _$BookSelection {
  @override
  BookChoice build() {
    ref.watch(
      currentHouseholdProvider.select((household) => household.value?.id),
    );
    return const BookChoice();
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
  /// the first day of the range shown. The same kind again changes
  /// nothing. [shown] is the book on screen (its range and today).
  void selectKind(ReportRangeKind kind, {BookView? shown}) {
    assert(kind != ReportRangeKind.custom, 'use selectCustom');
    if (kind == state.kind) return;
    final (:range, :today) = _shown(shown);
    state = BookChoice(
      mode: state.mode,
      kind: kind,
      anchor: range.contains(today) ? null : range.first,
    );
  }

  /// Shows the days of [range].
  void selectCustom(DayRange range) {
    state = BookChoice(
      mode: state.mode,
      kind: ReportRangeKind.custom,
      custom: range,
    );
  }

  /// Shows the range [step] ranges after the one shown (before it when
  /// [step] is negative), of the same kind ([shiftReportRange]). [shown]
  /// is the book on screen (its range and today).
  void step(int step, {BookView? shown}) {
    final settings = _settings();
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
    final today = CalendarDay.localDateOf(ref.read(appClockProvider)());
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
/// [focusDay] for the day list).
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
    this.mode = BookViewMode.day,
    this.focusDay,
  }) : days = List.unmodifiable(days);

  /// The days shown, both ends included.
  final DayRange range;

  /// The kind of [range].
  final ReportRangeKind kind;

  /// Today, on the device's calendar.
  final CalendarDay today;

  /// The day of the month the household's periods start on (1 to 28).
  final int periodStartDay;

  /// The household's first day of the week (`DateTime.monday` to
  /// `DateTime.sunday`).
  final int weekStartDay;

  /// The ISO 4217 code of the household's main currency.
  final String currency;

  /// Whether the ledger had its first load; until then [days] is empty and
  /// the book shows a skeleton.
  final bool loaded;

  /// The days of [range] that have transactions, newest first.
  final List<BookDay> days;

  /// How the book shows [range].
  final BookViewMode mode;

  /// The day the day list starts at, or `null` for its top.
  final CalendarDay? focusDay;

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
      other.range == range &&
      other.kind == kind &&
      other.today == today &&
      other.periodStartDay == periodStartDay &&
      other.weekStartDay == weekStartDay &&
      other.currency == currency &&
      other.loaded == loaded &&
      other.mode == mode &&
      other.focusDay == focusDay &&
      _sameDays(other.days, days);

  @override
  int get hashCode => Object.hash(
    range,
    kind,
    today,
    periodStartDay,
    weekStartDay,
    currency,
    loaded,
    mode,
    focusDay,
    Object.hashAll(days),
  );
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
/// ([bookDays]); `null` while there is no household shown. Not loaded while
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
            ),
    ),
  );
  if (household == null) return null;
  final choice = ref.watch(bookSelectionProvider);
  final today = CalendarDay.localDateOf(ref.watch(appClockProvider)());
  final range = bookRangeOf(
    choice,
    today: today,
    startDay: household.startDay,
    weekStartDay: household.weekStartDay,
  );
  final ledgerState = ref.watch(ledgerStateProvider);
  final loaded = !isLedgerLoading(ledgerState);
  return BookView(
    range: range,
    kind: choice.kind,
    today: today,
    periodStartDay: household.startDay,
    weekStartDay: household.weekStartDay,
    currency: household.currency,
    loaded: loaded,
    mode: choice.mode,
    focusDay: choice.focusDay,
    days: loaded
        ? bookDays(
            ledgerState.value?.snapshot ?? LedgerSnapshot(),
            from: range.first,
            to: range.last,
            mainCurrency: household.currency,
          )
        : const [],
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
