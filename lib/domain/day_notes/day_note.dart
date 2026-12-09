import 'package:meta/meta.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';

/// The longest text of a day note, in characters.
const int dayNoteMaxLength = 1000;

/// The colour keys a day note may carry (DESIGN `accentPalette`): six chart
/// colours. A note without a colour has `null`, shown with `outline`.
const List<String> dayNoteColorKeys = [
  'chart-1',
  'chart-3',
  'chart-5',
  'chart-6',
  'chart-7',
  'chart-8',
];

/// A day note (Ghi chú theo ngày, Story 11.3): free text attached to one
/// day of the book, with an optional colour. A day can have many notes.
///
/// Day notes live in the shared book only; the owner and recorders without a
/// lock write them, every member reads them. They carry no amount and never
/// change a balance or a total.
@immutable
final class DayNote {
  /// Creates a day note.
  const new({
    required this.id,
    required this.occurredOn,
    required this.text,
    required this.editedAt,
    this.color,
    this.createdBy = '',
    this.deletedAt,
  });

  /// The note ID, a UUID v7 the app generates.
  final String id;

  /// The day the note is for, `YYYY-MM-DD`.
  final String occurredOn;

  /// The text, not empty after trimming, at most [dayNoteMaxLength] characters.
  final String text;

  /// One of [dayNoteColorKeys], or `null` for no colour.
  final String? color;

  /// The user who created the note; the writer stamps it on create.
  final String createdBy;

  /// The device time of the last write, UTC; the writer stamps it.
  final DateTime editedAt;

  /// When the note was deleted (soft delete), or `null`.
  final DateTime? deletedAt;

  /// This note with [deletedAt] changed.
  DayNote withDeletedAt(DateTime? deletedAt) => DayNote(
    id: id,
    occurredOn: occurredOn,
    text: text,
    color: color,
    createdBy: createdBy,
    editedAt: editedAt,
    deletedAt: deletedAt,
  );

  /// This note with the fields the writer owns changed.
  DayNote stamped({
    required String createdBy,
    required DateTime editedAt,
    DateTime? deletedAt,
  }) => DayNote(
    id: id,
    occurredOn: occurredOn,
    text: text,
    color: color,
    createdBy: createdBy,
    editedAt: editedAt,
    deletedAt: deletedAt,
  );

  @override
  bool operator ==(Object other) =>
      other is DayNote &&
      other.id == id &&
      other.occurredOn == occurredOn &&
      other.text == text &&
      other.color == color &&
      other.createdBy == createdBy &&
      other.editedAt == editedAt &&
      other.deletedAt == deletedAt;

  @override
  int get hashCode =>
      Object.hash(id, occurredOn, text, color, createdBy, editedAt, deletedAt);

  @override
  String toString() => 'DayNote($id, $occurredOn)';
}

final RegExp _dateForm = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// Whether [value] is a calendar day of the form `YYYY-MM-DD`.
bool isDayNoteDate(String value) {
  if (!_dateForm.hasMatch(value)) return false;
  final parsed = DateTime.tryParse(value);
  return parsed != null && parsed.toIso8601String().startsWith(value);
}

/// [InvalidDataFailure] unless [note] is valid: a real `YYYY-MM-DD` day, a
/// text that is not blank and not longer than [dayNoteMaxLength], and a colour
/// that is `null` or one of [dayNoteColorKeys].
Result<DayNote, Failure> validateDayNote(DayNote note) {
  if (!isDayNoteDate(note.occurredOn) ||
      note.text.trim().isEmpty ||
      note.text.length > dayNoteMaxLength ||
      (note.color != null && !dayNoteColorKeys.contains(note.color))) {
    return const Err(InvalidDataFailure());
  }
  return Ok(note);
}
