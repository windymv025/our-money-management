import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/day_notes/day_note.dart';

import '../../support/ledger_fixtures.dart';

void main() {
  group('isDayNoteDate', () {
    test('accepts a real day and nothing else', () {
      expect(isDayNoteDate('2026-12-05'), isTrue);
      expect(isDayNoteDate('2028-02-29'), isTrue);
      for (final bad in [
        '',
        '2026-12',
        '2026-13-01',
        '2026-02-30',
        '2027-02-29',
        '26-12-05',
        '2026/12/05',
        '2026-12-05 ',
      ]) {
        expect(isDayNoteDate(bad), isFalse, reason: bad);
      }
    });
  });

  group('validateDayNote', () {
    test('accepts a note with or without a colour', () {
      expect(validateDayNote(dayNote('a')).isOk, isTrue);
      for (final key in dayNoteColorKeys) {
        expect(validateDayNote(dayNote('a', color: key)).isOk, isTrue);
      }
    });

    test('there are six colours, none of them amber', () {
      expect(dayNoteColorKeys, [
        'chart-1',
        'chart-3',
        'chart-5',
        'chart-6',
        'chart-7',
        'chart-8',
      ]);
    });

    test('refuses a blank text, a text over 1000 characters, an unknown '
        'colour and a bad day', () {
      final bad = [
        dayNote('a', text: ''),
        dayNote('a', text: '   \n '),
        dayNote('a', text: 'x' * (dayNoteMaxLength + 1)),
        dayNote('a', color: 'chart-2'),
        dayNote('a', occurredOn: '2026-12-32'),
      ];
      for (final note in bad) {
        expect(
          validateDayNote(note).isErr,
          isTrue,
          reason: '${note.text.length} ${note.color} ${note.occurredOn}',
        );
        expect(
          validateDayNote(note),
          const Err<DayNote, Failure>(InvalidDataFailure()),
        );
      }
      expect(
        validateDayNote(dayNote('a', text: 'x' * dayNoteMaxLength)).isOk,
        isTrue,
      );
    });
  });
}
