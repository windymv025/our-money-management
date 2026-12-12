// The event list (Story 15.2, S48): which events are live, which are
// upcoming or past, which can still be restored. Worked out from the ledger,
// never stored.

import 'package:meta/meta.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/trash.dart';

/// What the row of an event says about its time (the `row-tag`).
enum EventTimeStatus {
  /// Planned and not started yet.
  upcoming,

  /// Planned, started and not over (`startsOn` to `endsOn` hold today).
  ongoing,

  /// Planned and over, not marked done yet.
  past,

  /// Marked done.
  done,
}

/// The last day of [event]: `endsOn`, or `startsOn` for a one-day event.
CalendarDay eventLastDay(Event event) => event.endsOn ?? event.startsOn;

/// The status shown for [event] on [today]. Only `done` is stored; "past" is
/// derived from the last day.
EventTimeStatus eventTimeStatus(Event event, CalendarDay today) {
  if (event.status == EventStatus.done) return EventTimeStatus.done;
  if (eventLastDay(event).isBefore(today)) return EventTimeStatus.past;
  if (event.startsOn.isAfter(today)) return EventTimeStatus.upcoming;
  return EventTimeStatus.ongoing;
}

/// A list of events with value equality, so a provider that derives one
/// notifies only when an event changed.
@immutable
final class EventList {
  /// Creates the list.
  const new([this.events = const []]);

  /// The events, in order.
  final List<Event> events;

  @override
  bool operator ==(Object other) =>
      other is EventList && _sameEvents(events, other.events);

  @override
  int get hashCode => Object.hashAll(events.map((e) => e.id));

  // Events hold names and venues: kept out of logs.
  @override
  String toString() => 'EventList(${events.length})';
}

/// The two groups of S48.
@immutable
final class EventGroups {
  /// Creates the groups.
  const new({this.upcoming = const [], this.past = const []});

  /// "Sắp tới": planned and not over, the nearest first.
  final List<Event> upcoming;

  /// "Đã qua / Đã xong": the rest, the latest first.
  final List<Event> past;

  /// Whether both groups are empty.
  bool get isEmpty => upcoming.isEmpty && past.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is EventGroups &&
      _sameEvents(upcoming, other.upcoming) &&
      _sameEvents(past, other.past);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(upcoming.map((e) => e.id)),
    Object.hashAll(past.map((e) => e.id)),
  );

  // Events hold names and venues: kept out of logs.
  @override
  String toString() => 'EventGroups(${upcoming.length}, ${past.length})';
}

bool _sameEvents(List<Event> a, List<Event> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// The events of [snapshot] that are not deleted.
List<Event> liveEvents(LedgerSnapshot snapshot) => List.unmodifiable(
  snapshot.events.where((event) => event.deletedAt == null),
);

/// The deleted events that may still be restored at [now] ([canRestoreEvent]),
/// the latest delete first, then by ID (last first).
List<Event> deletedEvents(LedgerSnapshot snapshot, {required DateTime now}) {
  final events = [
    for (final event in snapshot.events)
      if (canRestoreEvent(event, now)) event,
  ];
  final sorted = events
    ..sort((a, b) {
      final byDeleted = b.deletedAt!.compareTo(a.deletedAt!);
      return byDeleted != 0 ? byDeleted : b.id.compareTo(a.id);
    });
  return List.unmodifiable(sorted);
}

/// Splits [events] into the groups of S48 on [today]: a planned event whose
/// last day is not before [today] is upcoming (the nearest start first), any
/// other is past (the latest last day first). Ties break by ID.
EventGroups groupEvents(Iterable<Event> events, CalendarDay today) {
  final upcoming = <Event>[];
  final past = <Event>[];
  for (final event in events) {
    final isUpcoming =
        event.status == EventStatus.planned &&
        !eventLastDay(event).isBefore(today);
    (isUpcoming ? upcoming : past).add(event);
  }
  upcoming.sort((a, b) {
    final byStart = a.startsOn.compareTo(b.startsOn);
    return byStart != 0 ? byStart : a.id.compareTo(b.id);
  });
  past.sort((a, b) {
    final byEnd = eventLastDay(b).compareTo(eventLastDay(a));
    if (byEnd != 0) return byEnd;
    final byStart = b.startsOn.compareTo(a.startsOn);
    return byStart != 0 ? byStart : b.id.compareTo(a.id);
  });
  return EventGroups(
    upcoming: List.unmodifiable(upcoming),
    past: List.unmodifiable(past),
  );
}

/// How many transactions that are not deleted carry the event [eventId].
int linkedTransactionCount(LedgerSnapshot snapshot, String eventId) {
  var count = 0;
  for (final transaction in snapshot.transactions) {
    if (transaction.deletedAt != null) continue;
    final linked = switch (transaction) {
      Income(eventId: final id) || Expense(eventId: final id) => id,
      Transfer() => null,
    };
    if (linked == eventId) count++;
  }
  return count;
}
