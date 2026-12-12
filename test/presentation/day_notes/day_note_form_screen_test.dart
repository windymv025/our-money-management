import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/day_notes/day_note_form_screen.dart';

import '../../support/book_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';

// S15, the form of a day note (Story 11.3).

const String _notes = 'households/$testHouseholdId/day_notes';

final Finder _text = find.byKey(const ValueKey('day-note-text'));
final Finder _save = find.byKey(const ValueKey('day-note-save'));
final Finder _delete = find.byKey(const ValueKey('day-note-delete'));

Finder _color(String key) => find.byKey(ValueKey('day-note-color-$key'));

Iterable<String> _paths(MemoryLedgerServer server) =>
    server.paths.where((path) => path.startsWith('$_notes/'));

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  testWidgets('a new note: the day from the link, the six colours and '
      '"Không màu" each with a name; Save writes one document and goes back', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final server = bookServer();
    await pumpRecord(
      tester,
      server,
      location: '/day-notes/new?date=2026-11-20',
    );

    expect(find.byType(DayNoteFormScreen), findsOneWidget);
    expect(find.text(vi.dayNoteFormTitleNew), findsOneWidget);
    expect(find.text('20/11/2026'), findsOneWidget);
    for (final name in [
      vi.dayNoteColorNone,
      vi.dayNoteColorChart1,
      vi.dayNoteColorChart3,
      vi.dayNoteColorChart5,
      vi.dayNoteColorChart6,
      vi.dayNoteColorChart7,
      vi.dayNoteColorChart8,
    ]) {
      expect(find.bySemanticsLabel(name), findsOneWidget, reason: name);
    }
    expect(_delete, findsNothing);

    await tester.enterText(_text, '  Sinh nhật mẹ, chi nhiều  ');
    await tester.tap(_color('chart-3'));
    await tester.pumpAndSettle();
    await tester.tap(_save);
    await tester.pumpAndSettle();

    final paths = _paths(server).toList();
    expect(paths, hasLength(1));
    final doc = server.document(paths.single)!;
    expect(doc['occurred_on'], '2026-11-20');
    expect(doc['text'], 'Sinh nhật mẹ, chi nhiều');
    expect(doc['color'], 'chart-3');
    expect(doc['created_by'], testUser.uid);
    expect(doc['write_op'], 'create');
    // Left the form.
    expect(find.byType(DayNoteFormScreen), findsNothing);
    semantics.dispose();
  });

  testWidgets('a blank text is not saved: the field says why', (tester) async {
    final server = bookServer();
    await pumpRecord(
      tester,
      server,
      location: '/day-notes/new?date=2026-11-20',
    );
    await tester.enterText(_text, '   ');
    await tester.tap(_save);
    await tester.pumpAndSettle();

    expect(find.text(vi.dayNoteTextRequired), findsOneWidget);
    expect(find.byType(DayNoteFormScreen), findsOneWidget);
    expect(_paths(server), isEmpty);
    // Typing clears the message.
    await tester.enterText(_text, 'a');
    await tester.pumpAndSettle();
    expect(find.text(vi.dayNoteTextRequired), findsNothing);
  });

  testWidgets('an existing note: its text, colour and day; Save changes the '
      'same document; "Không màu" takes the colour off', (tester) async {
    final server = bookServer();
    seedDayNote(
      server,
      dayNote('n1', occurredOn: '2026-11-20', color: 'chart-5'),
    );
    await pumpRecord(tester, server, location: '/day-notes/edit/n1');

    expect(find.text(vi.dayNoteFormTitleEdit), findsOneWidget);
    expect(tester.widget<TextField>(_text).controller!.text, 'Sinh nhật mẹ');
    expect(find.text('20/11/2026'), findsOneWidget);
    expect(_delete, findsOneWidget);

    await tester.enterText(_text, 'Đổi nội dung');
    await tester.tap(_color('none'));
    await tester.pumpAndSettle();
    await tester.tap(_save);
    await tester.pumpAndSettle();

    expect(_paths(server), ['$_notes/n1']);
    final doc = server.document('$_notes/n1')!;
    expect(doc['text'], 'Đổi nội dung');
    expect(doc['color'], isNull);
    expect(doc['occurred_on'], '2026-11-20');
    expect(doc['write_op'], 'update');
  });

  testWidgets('Delete asks first; confirming soft-deletes the note and goes '
      'back; cancelling keeps it', (tester) async {
    final server = bookServer();
    seedDayNote(server, dayNote('n1', occurredOn: '2026-11-20'));
    await pumpRecord(tester, server, location: '/day-notes/edit/n1');

    await tester.ensureVisible(_delete);
    await tester.pumpAndSettle();
    await tester.tap(_delete);
    await tester.pumpAndSettle();
    expect(find.text(vi.dayNoteDeleteTitle), findsOneWidget);
    await tester.tap(find.text(vi.commonCancel));
    await tester.pumpAndSettle();
    expect(server.document('$_notes/n1')!['deleted_at'], isNull);
    expect(find.byType(DayNoteFormScreen), findsOneWidget);

    await tester.tap(_delete);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('day-note-delete-confirm')));
    await tester.pumpAndSettle();
    final doc = server.document('$_notes/n1')!;
    expect(doc['deleted_at'], isNotNull);
    expect(doc['write_op'], 'delete');
    expect(find.byType(DayNoteFormScreen), findsNothing);
  });

  testWidgets('a note that is gone says so, without a form', (tester) async {
    final server = bookServer();
    await pumpRecord(tester, server, location: '/day-notes/edit/missing');
    expect(find.byKey(const ValueKey('day-note-form-gone')), findsOneWidget);
    expect(_save, findsNothing);
  });

  testWidgets('a viewer keeps the form but cannot save or delete: the band '
      'says so', (tester) async {
    final server = bookServer();
    seedDayNote(server, dayNote('n1', occurredOn: '2026-11-20'));
    await pumpRecord(
      tester,
      server,
      role: HouseholdRole.viewer,
      location: '/day-notes/edit/n1',
    );
    expect(find.text(vi.writeAccessLost), findsOneWidget);
    expect(tester.widget<FilledButton>(_save).onPressed, isNull);
    expect(tester.widget<DangerTonalButton>(_delete).onPressed, isNull);
  });

  testWidgets('in English the title and the colours read in English', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final server = bookServer();
    await pumpRecord(
      tester,
      server,
      locale: const Locale('en'),
      location: '/day-notes/new?date=2026-11-20',
    );
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(en.dayNoteFormTitleNew), findsOneWidget);
    expect(find.bySemanticsLabel(en.dayNoteColorNone), findsOneWidget);
    expect(find.bySemanticsLabel(en.dayNoteColorChart1), findsOneWidget);
    semantics.dispose();
  });
}
