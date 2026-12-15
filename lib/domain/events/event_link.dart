// Linking income and expenses to an event (Story 15.3): which events the
// picker offers, how a transaction names its event, and which planned costs
// of an event have no expense yet. Worked out from the ledger, never stored.

import 'package:meta/meta.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_resolution.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_list.dart';
import 'package:our_money/domain/events/event_totals.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// How many past events the picker lists after the upcoming ones.
const int pickableRecentEventCount = 5;

/// The `eventId` of [transaction]: an income or expense may carry one, a
/// transfer never does.
String? eventIdOf(Transaction transaction) => switch (transaction) {
  Income(:final eventId) || Expense(:final eventId) => eventId,
  Transfer() => null,
};

/// The events the picker of the record form lists on [today]: the events that
/// are not deleted and are upcoming (the nearest first), then the
/// [pickableRecentEventCount] latest of the rest.
List<Event> pickableEvents(LedgerSnapshot snapshot, CalendarDay today) {
  final groups = groupEvents(liveEvents(snapshot), today);
  return List.unmodifiable([
    ...groups.upcoming,
    ...groups.past.take(pickableRecentEventCount),
  ]);
}

/// The events of [snapshot] that are not deleted and whose name holds
/// [query], compared without case or diacritics; an empty [query] gives
/// [pickableEvents]. Upcoming events come first, then the latest.
List<Event> searchPickableEvents(
  LedgerSnapshot snapshot,
  CalendarDay today,
  String query,
) {
  final needle = foldForSearch(query.trim()).text;
  if (needle.isEmpty) return pickableEvents(snapshot, today);
  final groups = groupEvents(liveEvents(snapshot), today);
  return List.unmodifiable([
    for (final event in [...groups.upcoming, ...groups.past])
      if (foldForSearch(event.name).text.contains(needle)) event,
  ]);
}

/// The events the filter sheet "Đám tiệc" of the book lists: the live ones
/// (upcoming first, then the latest), then the deleted ones among [chosen],
/// so a choice of an event deleted since can still be taken off.
List<Event> pickableEventsForFilter(
  LedgerSnapshot snapshot,
  CalendarDay today,
  Set<String> chosen,
) {
  final groups = groupEvents(liveEvents(snapshot), today);
  return List.unmodifiable([
    ...groups.upcoming,
    ...groups.past,
    for (final id in chosen)
      if (snapshot.event(id) case final event? when event.deletedAt != null)
        event,
  ]);
}

/// How a transaction row names its event: the ID, the name as stored, and
/// whether the event is deleted (the row then reads "… (đã xoá)" and cannot
/// be tapped).
@immutable
final class EventLabel {
  /// Creates the label.
  const new({required this.id, required this.name, required this.deleted});

  /// The event ID.
  final String id;

  /// The name of the event.
  final String name;

  /// Whether the event is deleted.
  final bool deleted;

  @override
  bool operator ==(Object other) =>
      other is EventLabel &&
      other.id == id &&
      other.name == name &&
      other.deleted == deleted;

  @override
  int get hashCode => Object.hash(id, name, deleted);

  // The name stays out of logs.
  @override
  String toString() => 'EventLabel($id)';
}

/// The label of the event [transaction] is linked to, or `null` when it has
/// none, or [snapshot] does not have the event (one not loaded yet reads as
/// none).
EventLabel? eventLabelOf(LedgerSnapshot snapshot, Transaction transaction) {
  final id = eventIdOf(transaction);
  if (id == null) return null;
  final event = snapshot.event(id);
  if (event == null) return null;
  return EventLabel(id: id, name: event.name, deleted: event.deletedAt != null);
}

/// A planned cost of an event that has no expense linked yet.
@immutable
final class PlannedEventCost {
  /// Creates the planned cost.
  const new({
    required this.itemId,
    required this.label,
    required this.amount,
    this.categoryId,
  });

  /// The budget item ID.
  final String itemId;

  /// The name of the planned cost.
  final String label;

  /// The planned amount.
  final Money amount;

  /// The category of the item, or `null`.
  final String? categoryId;

  @override
  bool operator ==(Object other) =>
      other is PlannedEventCost &&
      other.itemId == itemId &&
      other.label == label &&
      other.amount == amount &&
      other.categoryId == categoryId;

  @override
  int get hashCode => Object.hash(itemId, label, amount, categoryId);

  // The label stays out of logs.
  @override
  String toString() => 'PlannedEventCost($itemId)';
}

/// The budget items of [event] that are not recorded yet: an item with no
/// category always is; an item with one is recorded as soon as the event has
/// an expense in that category (`totals.spentByCategory`, by the category
/// that took over a deleted one). In the order of the budget.
List<PlannedEventCost> plannedUnrecordedCosts(
  Event event,
  EventTotals totals,
  LedgerSnapshot snapshot,
) {
  final categories = <String, Category>{
    for (final category in snapshot.categories) category.id: category,
  };
  return List.unmodifiable([
    for (final item in event.budgetItems)
      if (item.categoryId == null ||
          !totals.spentByCategory.containsKey(
            effectiveCategoryId(item.categoryId!, categories),
          ))
        PlannedEventCost(
          itemId: item.id,
          label: item.label,
          amount: item.amount,
          categoryId: item.categoryId,
        ),
  ]);
}
