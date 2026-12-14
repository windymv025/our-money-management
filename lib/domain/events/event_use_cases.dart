// The event use cases (Story 15.2): create, change, delete and restore an
// event (Đám tiệc). The owner and recorders without a lock write them; the
// screens and the rules check the role. Every write goes through
// `LedgerWriter`.

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/trash.dart';

/// The value of `editedAt` before the writer stamps it.
final DateTime _unstamped = DateTime.utc(1970);

/// What the event form collects: every field of an [Event] the user edits.
final class EventDraft {
  /// Creates a draft.
  const new({
    required this.eventType,
    required this.name,
    required this.startsOn,
    this.eventTypeLabel,
    this.endsOn,
    this.venue = '',
    this.vendorNotes = '',
    this.notes = '',
    this.budget,
    this.budgetItems = const [],
    this.status = EventStatus.planned,
  });

  /// The draft that holds the editable fields of [event].
  new fromEvent(Event event)
    : eventType = event.eventType,
      name = event.name,
      startsOn = event.startsOn,
      eventTypeLabel = event.eventTypeLabel,
      endsOn = event.endsOn,
      venue = event.venue,
      vendorNotes = event.vendorNotes,
      notes = event.notes,
      budget = event.budget,
      budgetItems = event.budgetItems,
      status = event.status;

  /// The kind of event.
  final EventType eventType;

  /// The label the user typed, only with [EventType.other].
  final String? eventTypeLabel;

  /// The name.
  final String name;

  /// The first day.
  final CalendarDay startsOn;

  /// The last day, or `null` for a one-day event.
  final CalendarDay? endsOn;

  /// The venue.
  final String venue;

  /// The vendor and contact notes.
  final String vendorNotes;

  /// The notes.
  final String notes;

  /// The planned budget, or `null`.
  final Money? budget;

  /// The planned costs.
  final List<EventBudgetItem> budgetItems;

  /// Planned or done.
  final EventStatus status;
}

/// The text of [value] trimmed, or `null` when nothing is left.
String? _trimmedOrNull(String? value) {
  final text = value?.trim();
  return text == null || text.isEmpty ? null : text;
}

Event _eventOf(
  EventDraft draft, {
  required String id,
  required DateTime editedAt,
  String createdBy = '',
}) => Event(
  id: id,
  eventType: draft.eventType,
  eventTypeLabel: draft.eventType == EventType.other
      ? _trimmedOrNull(draft.eventTypeLabel)
      : null,
  name: draft.name.trim(),
  startsOn: draft.startsOn,
  endsOn: draft.endsOn,
  venue: draft.venue.trim(),
  vendorNotes: draft.vendorNotes.trim(),
  notes: draft.notes.trim(),
  budget: draft.budget,
  budgetItems: List.unmodifiable(draft.budgetItems),
  status: draft.status,
  editedAt: editedAt,
  createdBy: createdBy,
);

/// Creates an event (a recorder or the owner).
///
/// [InvalidDataFailure], with nothing written, when [validateEvent] refuses
/// it: a blank or long name, an end before the start, too many budget items
/// and so on. The texts are stored trimmed.
final class CreateEvent {
  /// Creates the use case writing through [_writer]; [_newEventId] makes the
  /// ID (a UUID v7).
  const new(this._writer, {this._newEventId = newId});

  final LedgerWriter _writer;
  final String Function() _newEventId;

  /// Creates the event of [draft] and returns it.
  Future<Result<Event, Failure>> call(EventDraft draft) async {
    final event = _eventOf(draft, id: _newEventId(), editedAt: _unstamped);
    if (validateEvent(event).isErr) return const Err(InvalidDataFailure());
    final result = await _writer.write([
      LedgerOperation(EventChange.create(event)),
    ]);
    return result.map((_) => event);
  }
}

/// Changes a live event, including marking it done or planned again.
///
/// [NotFoundFailure] when the event does not exist or is deleted;
/// [InvalidDataFailure] as for [CreateEvent]. Nothing is written when
/// nothing changed.
final class UpdateEvent {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Changes the event [id] of [snapshot] to [draft].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required String id,
    required EventDraft draft,
  }) async {
    final before = snapshot.event(id);
    if (before == null || before.deletedAt != null) {
      return const Err(NotFoundFailure());
    }
    final after = _eventOf(
      draft,
      id: id,
      editedAt: before.editedAt,
      createdBy: before.createdBy,
    );
    if (validateEvent(after).isErr) return const Err(InvalidDataFailure());
    if (after == before) return const Ok(null);
    final result = await _writer.write([
      LedgerOperation(EventChange.update(before: before, after: after)),
    ]);
    return result.map((_) {});
  }
}

/// Deletes an event (soft delete, one document). Its guests are hidden on
/// read and its transactions keep their link.
///
/// [NotFoundFailure] when the event does not exist or is deleted already.
final class DeleteEvent {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Deletes the event [id] of [snapshot].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required String id,
  }) async {
    final event = snapshot.event(id);
    if (event == null || event.deletedAt != null) {
      return const Err(NotFoundFailure());
    }
    final result = await _writer.write([
      LedgerOperation(EventChange.delete(event)),
    ]);
    return result.map((_) {});
  }
}

/// Restores a deleted event within [restoreWindow].
///
/// [NotFoundFailure] when the event does not exist; [InvalidDataFailure],
/// with nothing written, when it is not deleted or its window is over at
/// `now` ([canRestoreEvent]).
final class RestoreEvent {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Restores the event [id] of [snapshot].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required String id,
    required DateTime now,
  }) async {
    final event = snapshot.event(id);
    if (event == null) return const Err(NotFoundFailure());
    if (!canRestoreEvent(event, now)) return const Err(InvalidDataFailure());
    final result = await _writer.write([
      LedgerOperation(EventChange.restore(event)),
    ]);
    return result.map((_) {});
  }
}

/// Every event use case of Story 15.2, on one writer.
final class EventUseCases {
  /// Creates the use cases writing through [writer].
  new(LedgerWriter writer)
    : create = CreateEvent(writer),
      update = UpdateEvent(writer),
      delete = DeleteEvent(writer),
      restore = RestoreEvent(writer);

  /// See [CreateEvent].
  final CreateEvent create;

  /// See [UpdateEvent].
  final UpdateEvent update;

  /// See [DeleteEvent].
  final DeleteEvent delete;

  /// See [RestoreEvent].
  final RestoreEvent restore;
}
