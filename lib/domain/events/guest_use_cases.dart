// The guest use cases (Story 15.4): add, change, delete and restore a guest
// (Khách mời) of an event. The owner and recorders without a lock write them;
// the screens and the rules check the role. Every write goes through
// `LedgerWriter`, so it works offline.

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';

/// The value of `editedAt` before the writer stamps it.
final DateTime _unstamped = DateTime.utc(1970);

/// What the guest sheet collects: every field of a guest the user edits.
final class GuestDraft {
  /// Creates a draft.
  const new({
    required this.name,
    required this.gift,
    this.relation = '',
    this.companions = 0,
    this.attendance = GuestAttendance.unknown,
    this.giftVia,
    this.giftGold,
    this.giftInKind,
    this.note = '',
  });

  /// The draft that holds the editable fields of [guest].
  new fromGuest(EventGuest guest)
    : name = guest.name,
      gift = guest.gift,
      relation = guest.relation,
      companions = guest.companions,
      attendance = guest.attendance,
      giftVia = guest.giftVia,
      giftGold = guest.giftGold,
      giftInKind = guest.giftInKind,
      note = guest.note;

  /// The name.
  final String name;

  /// The gift money, 0 or more.
  final Money gift;

  /// The relation, as typed or chosen.
  final String relation;

  /// The people who come with the guest.
  final int companions;

  /// Whether the guest comes.
  final GuestAttendance attendance;

  /// How the gift came, or `null` when not said.
  final GiftVia? giftVia;

  /// The gold given, a quantity of a household gold type, or `null`.
  final Money? giftGold;

  /// The in-kind gift as a note; counts in no total.
  final String? giftInKind;

  /// The note.
  final String note;
}

String? _trimmedOrNull(String? value) {
  final text = value?.trim();
  return text == null || text.isEmpty ? null : text;
}

EventGuest _guestOf(
  GuestDraft draft, {
  required String id,
  required String eventId,
  required DateTime editedAt,
  String createdBy = '',
  String? importBatchId,
}) => EventGuest(
  id: id,
  eventId: eventId,
  name: draft.name.trim(),
  gift: draft.gift,
  editedAt: editedAt,
  relation: draft.relation.trim(),
  companions: draft.companions,
  attendance: draft.attendance,
  giftVia: draft.giftVia,
  giftGold: draft.giftGold,
  giftInKind: _trimmedOrNull(draft.giftInKind),
  note: draft.note.trim(),
  importBatchId: importBatchId,
  createdBy: createdBy,
);

/// Adds a guest to a live event.
///
/// [NotFoundFailure] when the event does not exist or is deleted;
/// [InvalidDataFailure], with nothing written, when [validateEventGuest]
/// refuses the guest (a blank or long name and so on). A guest with the same
/// name as another is saved: the screen only warns.
final class CreateGuest {
  /// Creates the use case writing through [_writer]; [_newGuestId] makes the
  /// ID (a UUID v7).
  const new(this._writer, {this._newGuestId = newId});

  final LedgerWriter _writer;
  final String Function() _newGuestId;

  /// Adds the guest of [draft] to event [eventId] of [snapshot].
  Future<Result<EventGuest, Failure>> call({
    required LedgerSnapshot snapshot,
    required String eventId,
    required GuestDraft draft,
  }) async {
    final event = snapshot.event(eventId);
    if (event == null || event.deletedAt != null) {
      return const Err(NotFoundFailure());
    }
    final guest = _guestOf(
      draft,
      id: _newGuestId(),
      eventId: eventId,
      editedAt: _unstamped,
    );
    if (validateEventGuest(guest).isErr) return const Err(InvalidDataFailure());
    final result = await _writer.write([
      LedgerOperation(EventGuestChange.create(guest)),
    ]);
    return result.map((_) => guest);
  }
}

/// Changes a live guest of a live event.
///
/// [NotFoundFailure] when the guest or its event does not exist or is
/// deleted; [InvalidDataFailure] as for [CreateGuest]. Nothing is written
/// when nothing changed.
final class UpdateGuest {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Changes the guest [id] of [snapshot] to [draft].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required String id,
    required GuestDraft draft,
  }) async {
    final before = _liveGuest(snapshot, id);
    if (before == null) return const Err(NotFoundFailure());
    final after = _guestOf(
      draft,
      id: id,
      eventId: before.eventId,
      editedAt: before.editedAt,
      createdBy: before.createdBy,
      importBatchId: before.importBatchId,
    );
    if (validateEventGuest(after).isErr) return const Err(InvalidDataFailure());
    if (after == before) return const Ok(null);
    final result = await _writer.write([
      LedgerOperation(EventGuestChange.update(before: before, after: after)),
    ]);
    return result.map((_) {});
  }
}

/// Deletes a guest (soft delete).
///
/// [NotFoundFailure] when the guest or its event does not exist or is
/// deleted already.
final class DeleteGuest {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Deletes the guest [id] of [snapshot].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required String id,
  }) async {
    final guest = _liveGuest(snapshot, id);
    if (guest == null) return const Err(NotFoundFailure());
    final result = await _writer.write([
      LedgerOperation(EventGuestChange.delete(guest)),
    ]);
    return result.map((_) {});
  }
}

/// Restores a deleted guest (the Hoàn tác of the delete snackbar).
///
/// [NotFoundFailure] when the guest or its event does not exist or the event
/// is deleted; [InvalidDataFailure], with nothing written, when the guest is
/// not deleted.
final class RestoreGuest {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Restores the guest [id] of [snapshot].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required String id,
  }) async {
    final guest = snapshot.eventGuests
        .where((guest) => guest.id == id)
        .firstOrNull;
    final event = guest == null ? null : snapshot.event(guest.eventId);
    if (guest == null || event == null || event.deletedAt != null) {
      return const Err(NotFoundFailure());
    }
    if (guest.deletedAt == null) return const Err(InvalidDataFailure());
    final result = await _writer.write([
      LedgerOperation(EventGuestChange.restore(guest)),
    ]);
    return result.map((_) {});
  }
}

EventGuest? _liveGuest(LedgerSnapshot snapshot, String id) {
  final guest = snapshot.eventGuests
      .where((guest) => guest.id == id)
      .firstOrNull;
  if (guest == null || guest.deletedAt != null) return null;
  final event = snapshot.event(guest.eventId);
  return event == null || event.deletedAt != null ? null : guest;
}

/// Every guest use case of Story 15.4, on one writer.
final class EventGuestUseCases {
  /// Creates the use cases writing through [writer].
  new(LedgerWriter writer)
    : create = CreateGuest(writer),
      update = UpdateGuest(writer),
      delete = DeleteGuest(writer),
      restore = RestoreGuest(writer);

  /// See [CreateGuest].
  final CreateGuest create;

  /// See [UpdateGuest].
  final UpdateGuest update;

  /// See [DeleteGuest].
  final DeleteGuest delete;

  /// See [RestoreGuest].
  final RestoreGuest restore;
}
