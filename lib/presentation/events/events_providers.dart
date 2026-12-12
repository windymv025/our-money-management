import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_link.dart';
import 'package:our_money/domain/events/event_list.dart';
import 'package:our_money/domain/events/event_totals.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/presentation/book/book_providers.dart'
    show bookSnapshotProvider, pendingIdsProvider;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'events_providers.g.dart';

/// The tabs of the event detail (S49, DESIGN `primary-tabs`), in order.
enum EventDetailTab {
  /// Tổng quan: the budget and the planned costs.
  overview,

  /// Chi phí: the costs (Story 15.3).
  costs,

  /// Khách mời: the guests (Story 15.4).
  guests,
}

/// The tab of the event detail for event [eventId], kept while the screen is
/// open.
@riverpod
class EventDetailTabSelection extends _$EventDetailTabSelection {
  @override
  EventDetailTab build(String eventId) => EventDetailTab.overview;

  /// Shows [tab].
  // ignore: use_setters_to_change_properties
  void select(EventDetailTab tab) => state = tab;
}

/// Whether the signed-in member may create, change, delete and restore
/// events: the owner and a recorder whose writes are not locked
/// ([HouseholdPermission.recordTransactions]). Viewers and locked recorders
/// only read.
@riverpod
bool canWriteEvents(Ref ref) => ref.watch(
  currentHouseholdProvider.select(
    (state) =>
        state.value?.can(HouseholdPermission.recordTransactions) ?? false,
  ),
);

/// Whether the ledger of the household is still on its first load.
@riverpod
bool eventsLoading(Ref ref) => ref.watch(
  ledgerStateProvider.select(
    (state) => state.isLoading || (state.value != null && !state.value!.loaded),
  ),
);

/// The events of the household that are not deleted (no particular order).
@riverpod
EventList events(Ref ref) {
  final snapshot = ref.watch(
    ledgerStateProvider.select((state) => state.value?.snapshot),
  );
  if (snapshot == null) return const EventList();
  return EventList(liveEvents(snapshot));
}

/// The two groups of S48 on today ([groupEvents]).
@riverpod
EventGroups eventGroups(Ref ref) {
  final events = ref.watch(eventsProvider);
  final today = ref.watch(appTodayProvider);
  return groupEvents(events.events, today);
}

/// The deleted events that may still be restored, the latest delete first.
@riverpod
EventList deletedEventList(Ref ref) {
  final snapshot = ref.watch(
    ledgerStateProvider.select((state) => state.value?.snapshot),
  );
  // Worked out again right after each midnight, as the days left change.
  ref.watch(appTodayProvider);
  final now = ref.watch(appClockProvider)();
  if (snapshot == null) return const EventList();
  return EventList(deletedEvents(snapshot, now: now));
}

/// The event [id] when it exists and is not deleted, otherwise `null`.
@riverpod
Event? event(Ref ref, String id) => ref.watch(
  ledgerStateProvider.select((state) {
    final event = state.value?.snapshot.event(id);
    return event == null || event.deletedAt != null ? null : event;
  }),
);

/// How many transactions that are not deleted carry the event [id].
@riverpod
int eventLinkedCount(Ref ref, String id) => ref.watch(
  ledgerStateProvider.select((state) {
    final snapshot = state.value?.snapshot;
    return snapshot == null ? 0 : linkedTransactionCount(snapshot, id);
  }),
);

/// Whether the event [id] waits to sync on this device.
@riverpod
bool eventPending(Ref ref, String id) =>
    ref.watch(pendingIdsProvider.select((ids) => ids.contains(id)));

/// What the Chi phí tab of S49 shows for one event (Story 15.3): the days of
/// the income and expenses linked to it that the member may see, the totals
/// of them in the main currency and the planned costs with no expense yet.
@immutable
final class EventCostsView {
  /// Creates the view.
  new({
    required List<BookDay> days,
    required this.income,
    required this.spent,
    required List<PlannedEventCost> planned,
  }) : days = List.unmodifiable(days),
       planned = List.unmodifiable(planned);

  /// The days with a linked transaction, newest first.
  final List<BookDay> days;

  /// Thu: the income linked to the event.
  final Money income;

  /// Chi: the expenses linked to the event.
  final Money spent;

  /// The planned costs not recorded yet, in the order of the budget.
  final List<PlannedEventCost> planned;

  /// Whether there is nothing to show: no linked transaction, no planned
  /// cost left.
  bool get isEmpty => days.isEmpty && planned.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is EventCostsView &&
      other.income == income &&
      other.spent == spent &&
      _same(other.days, days) &&
      _same(other.planned, planned);

  @override
  int get hashCode =>
      Object.hash(income, spent, Object.hashAll(days), Object.hashAll(planned));

  // Amounts and names stay out of logs.
  @override
  String toString() => 'EventCostsView(${days.length}, ${planned.length})';

  static bool _same<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The Chi phí tab of event [id]: the transactions linked to it as days of
/// the book ([bookDays], so another member's private fund never shows),
/// Thu and Chi from [eventTotals], and the planned costs not recorded yet
/// ([plannedUnrecordedCosts]). `null` while the event or the household is
/// missing. Worked out once per ledger change, never in a row.
@riverpod
EventCostsView? eventCosts(Ref ref, String id) {
  final event = ref.watch(eventProvider(id));
  final currency = ref.watch(
    currentHouseholdProvider.select((state) => state.value?.mainCurrency),
  );
  if (event == null || currency == null) return null;
  final snapshot = ref.watch(bookSnapshotProvider);
  final totals = eventTotals(event, snapshot, mainCurrency: currency);
  return EventCostsView(
    days: bookDays(
      snapshot,
      from: CalendarDay(1970, 1, 1),
      to: CalendarDay(2999, 12, 31),
      mainCurrency: currency,
      where: (transaction) => eventIdOf(transaction) == id,
    ),
    income: totals.income,
    spent: totals.spent,
    planned: plannedUnrecordedCosts(event, totals, snapshot),
  );
}
