import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/day_note_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

final DateTime _edited = DateTime.utc(2026, 12, 2, 4, 5, 6, 7);

WriteStamp _stamp({WriteOp op = WriteOp.create}) =>
    WriteStamp(writeOp: op, writeId: 'w1', editedAt: _edited, updatedBy: 'u1');

T _ok<T>(Result<T, Failure> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final error) => fail('expected Ok, got $error'),
};

void main() {
  final note = DayNote(
    id: 'N',
    occurredOn: '2026-12-05',
    text: 'Sinh nhật mẹ',
    color: 'chart-3',
    createdBy: 'u1',
    editedAt: _edited,
  );

  test('writes every field, created_by and created_at only when known', () {
    final created = DayNoteDto.fromNote(
      note,
      stamp: _stamp(),
      createdBy: 'u1',
      createdAt: _edited,
    ).toMap();
    expect(created, {
      'id': 'N',
      'occurred_on': '2026-12-05',
      'text': 'Sinh nhật mẹ',
      'color': 'chart-3',
      'deleted_at': null,
      'created_by': 'u1',
      'created_at': _edited,
      ..._stamp().toMap(),
    });
    final updated = DayNoteDto.fromNote(
      note,
      stamp: _stamp(op: WriteOp.update),
    ).toMap();
    expect(updated.containsKey('created_by'), isFalse);
    expect(updated.containsKey('created_at'), isFalse);
  });

  test('a note without a colour writes null, so an update can clear it', () {
    final map = DayNoteDto.fromNote(
      DayNote(id: 'N', occurredOn: '2026-12-05', text: 'a', editedAt: _edited),
      stamp: _stamp(),
    ).toMap();
    expect(map.containsKey('color'), isTrue);
    expect(map['color'], isNull);
  });

  test('reads back what it writes, with the stamp as the edit time, and '
      'keeps unknown fields', () {
    final map = {
      ...DayNoteDto.fromNote(
        note,
        stamp: _stamp(),
        createdBy: 'u1',
        createdAt: _edited,
      ).toMap(),
      'later_field': 'x',
    };
    final read = _ok(DayNoteDto.fromMap(map));
    expect(read.extra, {'later_field': 'x'});
    expect(read.toMap(), map);
    expect(read.toNote(), note);
  });

  test('a deleted note keeps its deleted_at', () {
    final deleted = note.withDeletedAt(_edited);
    final map = DayNoteDto.fromNote(deleted, stamp: _stamp()).toMap();
    expect(map['deleted_at'], _edited);
    expect(_ok(DayNoteDto.fromMap(map)).toNote().deletedAt, _edited);
  });

  test('refuses a missing or wrong field, a blank or long text, a bad day '
      'and an unknown colour', () {
    final map = DayNoteDto.fromNote(note, stamp: _stamp()).toMap();
    for (final broken in [
      {...map, 'text': 5},
      {...map, 'text': '   '},
      {...map, 'text': 'x' * (dayNoteMaxLength + 1)},
      {...map, 'occurred_on': '2026-02-30'},
      {...map, 'occurred_on': null},
      {...map, 'color': 'chart-2'},
      {...map, 'color': 3},
      {...map}..remove('id'),
      {...map}..remove('write_id'),
    ]) {
      expect(DayNoteDto.fromMap(broken).isErr, isTrue, reason: '$broken');
    }
    expect(DayNoteFields.all, contains(LedgerFields.createdBy));
  });
}
