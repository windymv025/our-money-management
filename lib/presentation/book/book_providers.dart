import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/reports/book_days.dart' hide recentEntries;
import 'package:our_money/domain/reports/book_days.dart'
    as book_days
    show recentEntries;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'book_providers.g.dart';

/// How many rows Home's "Giao dịch gần đây" shows (UX-DR124).
const int homeRecentCount = 5;

/// What the book (S13, S14) shows: the current [period] of the household
/// and its [days] ([bookDays]) in [currency], once the ledger has [loaded].
@immutable
final class BookView {
  /// Creates the view.
  new({
    required this.period,
    required this.currency,
    required this.loaded,
    required List<BookDay> days,
  }) : days = List.unmodifiable(days);

  /// The current period.
  final Period period;

  /// The ISO 4217 code of the household's main currency.
  final String currency;

  /// Whether the ledger had its first load; until then [days] is empty and
  /// the book shows a skeleton.
  final bool loaded;

  /// The days of the period that have transactions, newest first.
  final List<BookDay> days;

  /// The income of the period: the sum of the days' income.
  int get income => days.fold(0, (sum, day) => sum + day.income);

  /// The expense of the period: the sum of the days' expense.
  int get expense => days.fold(0, (sum, day) => sum + day.expense);

  @override
  bool operator ==(Object other) =>
      other is BookView &&
      other.period == period &&
      other.currency == currency &&
      other.loaded == loaded &&
      _sameDays(other.days, days);

  @override
  int get hashCode =>
      Object.hash(period, currency, loaded, Object.hashAll(days));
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

/// The calendar day of [day], a UTC midnight of a [Period].
CalendarDay periodDayOf(DateTime day) =>
    CalendarDay(day.year, day.month, day.day);

/// The book of the current household (S13, S14): its current period (as
/// Home, from the household's period start day and the app clock) and the
/// days of that period ([bookDays]); `null` while there is no household
/// shown. Not loaded while the ledger is on its first load
/// ([isLedgerLoading]). Read only from the household's single ledger
/// ([ledgerStateProvider]), never its own query.
@riverpod
BookView? bookView(Ref ref) {
  final household = ref.watch(
    currentHouseholdProvider.select(
      (state) => state.isLoading || state.hasError || state.value == null
          ? null
          : (
              startDay: state.value!.periodStartDay,
              currency: state.value!.mainCurrency,
            ),
    ),
  );
  if (household == null) return null;
  final today = ref.watch(appClockProvider)();
  final period = currentPeriod(startDay: household.startDay, today: today);
  final ledgerState = ref.watch(ledgerStateProvider);
  if (isLedgerLoading(ledgerState)) {
    return BookView(
      period: period,
      currency: household.currency,
      loaded: false,
      days: const [],
    );
  }
  return BookView(
    period: period,
    currency: household.currency,
    loaded: true,
    days: bookDays(
      ledgerState.value?.snapshot ?? LedgerSnapshot(),
      from: periodDayOf(period.start),
      to: periodDayOf(period.end),
      mainCurrency: household.currency,
    ),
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
