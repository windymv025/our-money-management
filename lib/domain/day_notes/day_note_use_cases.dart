// The day note use cases (Story 11.3): create, change and delete a note of a
// day. The owner and recorders without a lock write them; the screens and the
// rules check the role. Every write goes through `LedgerWriter`.

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/reports/book_filter.dart';

/// The day notes that are not deleted, newest first: by day, then by the time
/// of the last write (both latest first).
List<DayNote> liveDayNotes(LedgerSnapshot snapshot) => List.unmodifiable(
  snapshot.dayNotes.where((note) => note.deletedAt == null).toList()
    ..sort((a, b) {
      final byDay = b.occurredOn.compareTo(a.occurredOn);
      if (byDay != 0) return byDay;
      final byTime = b.editedAt.compareTo(a.editedAt);
      return byTime != 0 ? byTime : b.id.compareTo(a.id);
    }),
);

/// The live notes that [filter] keeps (`BookFilter.dayNoteMatcher`), newest
/// first. With any condition besides the query set, none.
List<DayNote> matchingDayNotes(LedgerSnapshot snapshot, BookFilter filter) {
  final matches = filter.dayNoteMatcher();
  return List.unmodifiable(liveDayNotes(snapshot).where(matches));
}

/// [notes] grouped by day (`YYYY-MM-DD`); the notes of one day in the order
/// they were written (`editedAt`, oldest first).
Map<String, List<DayNote>> dayNotesByDay(Iterable<DayNote> notes) {
  final byDay = <String, List<DayNote>>{};
  for (final note in notes) {
    byDay.putIfAbsent(note.occurredOn, () => []).add(note);
  }
  for (final list in byDay.values) {
    list.sort((a, b) {
      final byTime = a.editedAt.compareTo(b.editedAt);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
  }
  return byDay;
}

/// The value of `editedAt` before the writer stamps it.
final DateTime _unstamped = DateTime.utc(1970);

/// Creates a note of the day `occurredOn` (a recorder or the owner).
///
/// [InvalidDataFailure], with nothing written, when the day is not a real
/// `YYYY-MM-DD` day, the text is blank or longer than [dayNoteMaxLength], or
/// the colour is not one of [dayNoteColorKeys]. The text is stored trimmed.
final class CreateDayNote {
  /// Creates the use case writing through [_writer]; [_newNoteId] makes the
  /// ID (a UUID v7).
  const new(this._writer, {this._newNoteId = newId});

  final LedgerWriter _writer;
  final String Function() _newNoteId;

  /// Creates the note and returns it.
  Future<Result<DayNote, Failure>> call({
    required String occurredOn,
    required String text,
    String? color,
  }) async {
    final note = DayNote(
      id: _newNoteId(),
      occurredOn: occurredOn,
      text: text.trim(),
      color: color,
      editedAt: _unstamped,
    );
    if (validateDayNote(note).isErr) return const Err(InvalidDataFailure());
    final result = await _writer.write([
      LedgerOperation(DayNoteChange.create(note)),
    ]);
    return result.map((_) => note);
  }
}

/// Changes the day, text and colour of a live note (a recorder or the owner).
///
/// [NotFoundFailure] when the note does not exist or is deleted;
/// [InvalidDataFailure] as for [CreateDayNote]. Nothing is written when
/// nothing changed.
final class UpdateDayNote {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Changes the note [id] of [snapshot].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required String id,
    required String occurredOn,
    required String text,
    String? color,
  }) async {
    final before = snapshot.dayNote(id);
    if (before == null || before.deletedAt != null) {
      return const Err(NotFoundFailure());
    }
    final after = DayNote(
      id: id,
      occurredOn: occurredOn,
      text: text.trim(),
      color: color,
      createdBy: before.createdBy,
      editedAt: before.editedAt,
    );
    if (validateDayNote(after).isErr) return const Err(InvalidDataFailure());
    if (after == before) return const Ok(null);
    final result = await _writer.write([
      LedgerOperation(DayNoteChange.update(before: before, after: after)),
    ]);
    return result.map((_) {});
  }
}

/// Deletes a note (soft delete; a recorder or the owner).
///
/// [NotFoundFailure] when the note does not exist or is deleted already.
final class DeleteDayNote {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Deletes the note [id] of [snapshot].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required String id,
  }) async {
    final note = snapshot.dayNote(id);
    if (note == null || note.deletedAt != null) {
      return const Err(NotFoundFailure());
    }
    final result = await _writer.write([
      LedgerOperation(DayNoteChange.delete(note)),
    ]);
    return result.map((_) {});
  }
}

/// Every day note use case of Story 11.3, on one writer.
final class DayNoteUseCases {
  /// Creates the use cases writing through [writer].
  new(LedgerWriter writer)
    : create = CreateDayNote(writer),
      update = UpdateDayNote(writer),
      delete = DeleteDayNote(writer);

  /// See [CreateDayNote].
  final CreateDayNote create;

  /// See [UpdateDayNote].
  final UpdateDayNote update;

  /// See [DeleteDayNote].
  final DeleteDayNote delete;
}
