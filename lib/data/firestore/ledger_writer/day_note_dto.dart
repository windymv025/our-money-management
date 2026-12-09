import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

/// Field names of a `day_notes` document.
abstract final class DayNoteFields {
  /// `occurred_on`: see [DayNoteDto.occurredOn].
  static const String occurredOn = 'occurred_on';

  /// `text`: see [DayNoteDto.text].
  static const String text = 'text';

  /// `color`: see [DayNoteDto.color].
  static const String color = 'color';

  /// Every field this DTO knows, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    occurredOn,
    text,
    color,
    LedgerFields.deletedAt,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// The one DTO of the `day_notes` collection (AD-20, Story 11.3), in the
/// shared book only.
///
/// [createdBy] and [createdAt] are set only when the writer creates the
/// document, and left out of the map otherwise. Unknown fields read from a
/// document stay in [extra] and are written back as they are.
@immutable
final class DayNoteDto {
  /// Creates the DTO.
  const new({
    required this.id,
    required this.occurredOn,
    required this.text,
    required this.stamp,
    this.color,
    this.deletedAt,
    this.createdBy,
    this.createdAt,
    this.extra = const {},
  });

  /// The DTO of [note] with the protocol [stamp]; [createdBy] and
  /// [createdAt] only when the document is created.
  factory fromNote(
    DayNote note, {
    required WriteStamp stamp,
    String? createdBy,
    DateTime? createdAt,
  }) => DayNoteDto(
    id: note.id,
    occurredOn: note.occurredOn,
    text: note.text,
    color: note.color,
    deletedAt: note.deletedAt?.toUtc(),
    createdBy: createdBy,
    createdAt: createdAt?.toUtc(),
    stamp: stamp,
  );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type, `occurred_on` is not a
  /// `YYYY-MM-DD` day, the text is blank or too long, or the colour is not
  /// one of [dayNoteColorKeys].
  static Result<DayNoteDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final dto = DayNoteDto(
      id: reader.string(LedgerFields.id),
      occurredOn: reader.string(DayNoteFields.occurredOn),
      text: reader.string(DayNoteFields.text),
      color: reader.optionalString(DayNoteFields.color),
      deletedAt: reader.optionalTime(LedgerFields.deletedAt),
      createdBy: reader.optionalString(LedgerFields.createdBy),
      createdAt: reader.optionalTime(LedgerFields.createdAt),
      stamp: switch (stamp) {
        Ok(:final value) => value,
        Err() => _emptyStamp,
      },
      extra: reader.extra(DayNoteFields.all),
    );
    final valid =
        reader.ok &&
        stamp.isOk &&
        isDayNoteDate(dto.occurredOn) &&
        dto.text.trim().isNotEmpty &&
        dto.text.length <= dayNoteMaxLength &&
        (dto.color == null || dayNoteColorKeys.contains(dto.color));
    return valid ? Ok(dto) : const Err(InvalidDataFailure());
  }

  static final WriteStamp _emptyStamp = WriteStamp(
    writeOp: WriteOp.create,
    writeId: '',
    editedAt: DateTime.utc(1970),
    updatedBy: '',
  );

  /// The document ID.
  final String id;

  /// The day of the note, `YYYY-MM-DD`.
  final String occurredOn;

  /// The text of the note.
  final String text;

  /// One of [dayNoteColorKeys], or `null` for no colour.
  final String? color;

  /// When the note was soft-deleted, or `null`.
  final DateTime? deletedAt;

  /// The uid of the creator, when known.
  final String? createdBy;

  /// When the note was created, when known.
  final DateTime? createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The whole document; `created_by` and `created_at` are left out when
  /// unknown, so a merge keeps the stored ones. `color` is written as `null`
  /// when there is none, so an update can clear it.
  Map<String, Object?> toMap() => {
    ...extra,
    LedgerFields.id: id,
    DayNoteFields.occurredOn: occurredOn,
    DayNoteFields.text: text,
    DayNoteFields.color: color,
    LedgerFields.deletedAt: deletedAt?.toUtc(),
    LedgerFields.createdBy: ?createdBy,
    LedgerFields.createdAt: ?createdAt?.toUtc(),
    ...stamp.toMap(),
  };

  /// The note this document stores.
  DayNote toNote() => DayNote(
    id: id,
    occurredOn: occurredOn,
    text: text,
    color: color,
    createdBy: createdBy ?? '',
    editedAt: stamp.editedAt,
    deletedAt: deletedAt,
  );
}
