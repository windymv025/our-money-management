import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/day_notes/day_note_use_cases.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/reports/book_filter.dart';

import '../../support/ledger_fixtures.dart';

const LedgerScope _scope = LedgerScope(
  householdId: 'h1',
  uid: 'u1',
  membershipId: 'm1',
);

/// The use cases on a memory backend, through the app's optimistic writer.
final class _Env {
  new() {
    var now = DateTime.now().toUtc();
    final backend = MemoryLedgerBackend(
      server,
      clock: () => now = now.add(const Duration(milliseconds: 1)),
    );
    store = LedgerStore(backend.source(_scope));
    useCases = DayNoteUseCases(
      OptimisticLedgerWriter(
        backend.writer(_scope, (id) => store.current.snapshot.account(id)),
        store,
      ),
    );
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  late final LedgerStore store;
  late final DayNoteUseCases useCases;

  Future<void> loaded() => store.watch().firstWhere((state) => state.loaded);

  LedgerSnapshot get snapshot => store.current.snapshot;

  Iterable<String> get notePaths =>
      server.paths.where((path) => path.contains('/day_notes/'));
}

DayNote _created(Result<DayNote, Failure> result) => switch (result) {
  Ok(:final value) => value,
  Err(:final error) => fail('expected Ok, got $error'),
};

void main() {
  late _Env env;

  setUp(() async {
    env = _Env();
    await env.loaded();
  });

  group('CreateDayNote', () {
    test('writes one document in the shared book, shown at once', () async {
      final note = _created(
        await env.useCases.create(
          occurredOn: '2026-12-05',
          text: '  Sinh nhật mẹ  ',
          color: 'chart-3',
        ),
      );
      expect(env.notePaths, ['households/h1/day_notes/${note.id}']);
      final doc = env.server.document('households/h1/day_notes/${note.id}')!;
      expect(doc['occurred_on'], '2026-12-05');
      expect(doc['text'], 'Sinh nhật mẹ');
      expect(doc['color'], 'chart-3');
      expect(doc['created_by'], 'u1');
      expect(doc['deleted_at'], isNull);
      expect(doc['write_op'], 'create');
      final shown = env.snapshot.dayNote(note.id)!;
      expect(shown.text, 'Sinh nhật mẹ');
      expect(shown.createdBy, 'u1');
    });

    test('the ID is a UUID v7 and each note has its own', () async {
      final a = _created(
        await env.useCases.create(occurredOn: '2026-12-05', text: 'a'),
      );
      final b = _created(
        await env.useCases.create(occurredOn: '2026-12-05', text: 'b'),
      );
      expect(a.id, isNot(b.id));
      expect(a.id[14], '7');
      expect(env.notePaths, hasLength(2));
    });

    test('refuses a blank or long text, a bad day and an unknown colour, '
        'writing nothing', () async {
      final bad = [
        env.useCases.create(occurredOn: '2026-12-05', text: '   '),
        env.useCases.create(
          occurredOn: '2026-12-05',
          text: 'x' * (dayNoteMaxLength + 1),
        ),
        env.useCases.create(occurredOn: '2026-02-30', text: 'a'),
        env.useCases.create(
          occurredOn: '2026-12-05',
          text: 'a',
          color: 'chart-2',
        ),
      ];
      for (final result in await Future.wait(bad)) {
        expect(result, const Err<DayNote, Failure>(InvalidDataFailure()));
      }
      expect(env.notePaths, isEmpty);
    });
  });

  group('UpdateDayNote', () {
    test('changes the day, text and colour of the same document', () async {
      final note = _created(
        await env.useCases.create(occurredOn: '2026-12-05', text: 'a'),
      );
      final result = await env.useCases.update(
        snapshot: env.snapshot,
        id: note.id,
        occurredOn: '2026-12-06',
        text: 'b',
        color: 'chart-8',
      );
      expect(result.isOk, isTrue, reason: '$result');
      expect(env.notePaths, hasLength(1));
      final doc = env.server.document('households/h1/day_notes/${note.id}')!;
      expect(doc['occurred_on'], '2026-12-06');
      expect(doc['text'], 'b');
      expect(doc['color'], 'chart-8');
      expect(doc['write_op'], 'update');
      expect(doc['created_by'], 'u1');
      expect(env.snapshot.dayNote(note.id)!.color, 'chart-8');

      // The colour can be taken off again.
      await env.useCases.update(
        snapshot: env.snapshot,
        id: note.id,
        occurredOn: '2026-12-06',
        text: 'b',
      );
      expect(env.snapshot.dayNote(note.id)!.color, isNull);
      expect(
        env.server.document('households/h1/day_notes/${note.id}')!['color'],
        isNull,
      );
    });

    test('nothing changed writes nothing', () async {
      final note = _created(
        await env.useCases.create(occurredOn: '2026-12-05', text: 'a'),
      );
      final before = env.server.document(
        'households/h1/day_notes/${note.id}',
      )!['write_id'];
      final result = await env.useCases.update(
        snapshot: env.snapshot,
        id: note.id,
        occurredOn: '2026-12-05',
        text: ' a ',
      );
      expect(result.isOk, isTrue);
      expect(
        env.server.document('households/h1/day_notes/${note.id}')!['write_id'],
        before,
      );
    });

    test('a note that is missing or deleted is not found; a blank text is '
        'invalid', () async {
      final missing = await env.useCases.update(
        snapshot: env.snapshot,
        id: 'nope',
        occurredOn: '2026-12-05',
        text: 'a',
      );
      expect(missing, const Err<void, Failure>(NotFoundFailure()));
      final note = _created(
        await env.useCases.create(occurredOn: '2026-12-05', text: 'a'),
      );
      final blank = await env.useCases.update(
        snapshot: env.snapshot,
        id: note.id,
        occurredOn: '2026-12-05',
        text: ' ',
      );
      expect(blank, const Err<void, Failure>(InvalidDataFailure()));
      await env.useCases.delete(snapshot: env.snapshot, id: note.id);
      final deleted = await env.useCases.update(
        snapshot: env.snapshot,
        id: note.id,
        occurredOn: '2026-12-05',
        text: 'b',
      );
      expect(deleted, const Err<void, Failure>(NotFoundFailure()));
    });
  });

  group('DeleteDayNote', () {
    test('soft-deletes: the document stays with deleted_at', () async {
      final note = _created(
        await env.useCases.create(occurredOn: '2026-12-05', text: 'a'),
      );
      final result = await env.useCases.delete(
        snapshot: env.snapshot,
        id: note.id,
      );
      expect(result.isOk, isTrue, reason: '$result');
      final doc = env.server.document('households/h1/day_notes/${note.id}')!;
      expect(doc['deleted_at'], isNotNull);
      expect(doc['write_op'], 'delete');
      expect(liveDayNotes(env.snapshot), isEmpty);
      final again = await env.useCases.delete(
        snapshot: env.snapshot,
        id: note.id,
      );
      expect(again, const Err<void, Failure>(NotFoundFailure()));
    });
  });

  group('reading notes', () {
    final snapshot = LedgerSnapshot(
      dayNotes: [
        dayNote('a', editedAt: DateTime.utc(2026, 12, 5, 1)),
        dayNote('b', editedAt: DateTime.utc(2026, 12, 5, 2), text: 'Chi nhiều'),
        dayNote('c', occurredOn: '2026-12-07', text: 'Họp lớp'),
        dayNote('gone', occurredOn: '2026-12-08', deletedAt: fixedMoment),
      ],
    );

    test('liveDayNotes: newest day first, then the latest write; no deleted '
        'note', () {
      expect(liveDayNotes(snapshot).map((n) => n.id), ['c', 'b', 'a']);
    });

    test('dayNotesByDay: the notes of a day in the order written', () {
      final byDay = dayNotesByDay(liveDayNotes(snapshot));
      expect(byDay.keys.toSet(), {'2026-12-05', '2026-12-07'});
      expect(byDay['2026-12-05']!.map((n) => n.id), ['a', 'b']);
    });

    test('matchingDayNotes: every live note without a filter; the words '
        'match without case or diacritics', () {
      expect(matchingDayNotes(snapshot, BookFilter()), hasLength(3));
      expect(
        matchingDayNotes(
          snapshot,
          BookFilter(query: ' HOP LOP '),
        ).map((n) => n.id),
        ['c'],
      );
      expect(
        matchingDayNotes(
          snapshot,
          BookFilter(query: 'sinh nhat'),
        ).map((n) => n.id),
        ['a'],
      );
      expect(matchingDayNotes(snapshot, BookFilter(query: 'xyz')), isEmpty);
    });

    test('any condition besides the query hides every note', () {
      expect(
        matchingDayNotes(snapshot, BookFilter(categoryIds: const {'food'})),
        isEmpty,
      );
      expect(
        matchingDayNotes(
          snapshot,
          BookFilter(query: 'sinh', tags: const {'x'}),
        ),
        isEmpty,
      );
      expect(BookFilter(query: 'sinh').hidesDayNotes, isFalse);
      expect(BookFilter().hidesDayNotes, isFalse);
    });
  });
}
