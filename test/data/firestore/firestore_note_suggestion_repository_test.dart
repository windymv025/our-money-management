import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/firestore_note_suggestion_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';

import '../../support/fake_error_reporter.dart';

const String _hid = '019a0000-0000-7000-8000-000000000001';

NoteSuggestion _suggestion(String id, {String text = 'Đi chợ'}) =>
    NoteSuggestion(
      id: id,
      householdId: _hid,
      text: text,
      lastUsedAt: DateTime.utc(2026, 12, 1, 8, 30, 15, 250),
    );

/// The parts of the Firestore adapter that need no Firebase: the wire
/// format and the batches. The query, the writes and their Rules run in
/// `test/rules/` and in the automation test on the Emulator.
void main() {
  group('noteSuggestionToMap', () {
    test('writes exactly the four fields the Rules allow', () {
      final map = noteSuggestionToMap(_suggestion('s1'));
      expect(
        map.keys,
        unorderedEquals(['id', 'household_id', 'text', 'last_used_at']),
      );
      expect(map['id'], 's1');
      expect(map['household_id'], _hid);
      expect(map['text'], 'Đi chợ');
      expect(
        map['last_used_at'],
        Timestamp.fromDate(DateTime.utc(2026, 12, 1, 8, 30, 15, 250)),
      );
    });

    test('reads back what it wrote, in UTC', () {
      final read = noteSuggestionFromMap(
        noteSuggestionToMap(_suggestion('s1')),
      );
      expect(read, _suggestion('s1'));
      expect(read!.lastUsedAt.isUtc, isTrue);
    });
  });

  group('noteSuggestionFromMap', () {
    Map<String, Object?> valid() => noteSuggestionToMap(_suggestion('s1'));

    test('a document without the expected shape gives null', () {
      for (final broken in <Map<String, Object?>>[
        {},
        {...valid()}..remove('id'),
        {...valid(), 'id': ''},
        {...valid(), 'id': 7},
        {...valid()}..remove('household_id'),
        {...valid(), 'household_id': ''},
        {...valid()}..remove('text'),
        {...valid(), 'text': ''},
        {...valid(), 'text': 42},
        {...valid(), 'text': 'x' * (noteSuggestionMaxLength + 1)},
        {...valid()}..remove('last_used_at'),
        {...valid(), 'last_used_at': '2026-12-01'},
        {...valid(), 'last_used_at': 1},
      ]) {
        expect(noteSuggestionFromMap(broken), isNull, reason: '$broken');
      }
    });

    test('ignores an unknown field', () {
      expect(
        noteSuggestionFromMap({...valid(), 'extra': 1}),
        _suggestion('s1'),
      );
    });
  });

  group('noteSuggestionBatches', () {
    test('cuts the writes in batches of at most 500, in order', () {
      final writes = [for (var i = 0; i < 1201; i++) _suggestion('s$i')];
      final batches = noteSuggestionBatches(writes);
      expect(batches.map((batch) => batch.length), [500, 500, 201]);
      expect(batches.expand((batch) => batch).toList(), writes);
      expect(noteSuggestionBatches(const []), isEmpty);
      expect(noteSuggestionBatches(writes.sublist(0, 500)), hasLength(1));
    });
  });

  group('storedNoteSuggestionsFromDocs', () {
    ({String id, Map<String, Object?> data}) doc(
      String id, {
      Map<String, Object?>? data,
    }) => (id: id, data: data ?? noteSuggestionToMap(_suggestion(id)));

    test('an answer from the cache is not from the server', () {
      final stored = storedNoteSuggestionsFromDocs(
        [doc('s1')],
        householdId: _hid,
        isFromCache: true,
      );
      expect(stored.fromServer, isFalse);
      expect(stored.items, [_suggestion('s1')]);
    });

    test('an answer from the server is', () {
      final stored = storedNoteSuggestionsFromDocs(
        const [],
        householdId: _hid,
        isFromCache: false,
      );
      expect(stored.fromServer, isTrue);
      expect(stored.items, isEmpty);
    });

    test('keeps the order and leaves out an id other than the document ID, '
        'another household and a broken document', () {
      final otherHousehold = noteSuggestionToMap(
        _suggestion('s4').copyWith(householdId: 'other-household'),
      );
      final broken = {...noteSuggestionToMap(_suggestion('s5'))}
        ..remove('last_used_at');
      final stored = storedNoteSuggestionsFromDocs(
        [
          doc('s2'),
          doc('s3', data: noteSuggestionToMap(_suggestion('not-s3'))),
          doc('s4', data: otherHousehold),
          doc('s5', data: broken),
          doc('s1'),
        ],
        householdId: _hid,
        isFromCache: false,
      );
      expect(stored.items, [_suggestion('s2'), _suggestion('s1')]);
    });
  });

  group('without Firebase', () {
    test('save of nothing is Ok and touches nothing', () async {
      final reporter = RecordingErrorReporter();
      final repository = FirestoreNoteSuggestionRepository(reporter: reporter);
      expect(
        await repository.save('u1', const []),
        const Ok<void, Failure>(null),
      );
      expect(reporter.recorded, isEmpty);
    });

    test('save never throws and reports the error code only', () async {
      final reporter = RecordingErrorReporter();
      final repository = FirestoreNoteSuggestionRepository(reporter: reporter);
      final result = await repository.save('u1', [
        _suggestion('s1', text: 'Học phí Bin'),
      ]);
      expect(result, isA<Err<void, Failure>>());
      await pumpEventQueue();
      final report = reporter.recorded.single;
      expect(report.error, isA<SaveNoteSuggestionsFailedError>());
      expect(report.reason, saveNoteSuggestionsFailedReason);
      expect(report.error.toString(), isNot(contains('Học phí')));
    });

    test('watch fails as a stream error', () async {
      final repository = FirestoreNoteSuggestionRepository();
      await expectLater(repository.watch('u1', _hid), emitsError(anything));
    });
  });
}
