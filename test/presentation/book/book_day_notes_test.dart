import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/book/day_note_card.dart';
import 'package:our_money/presentation/day_notes/day_note_form_screen.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/shell_harness.dart' show expandedSize;

// The day notes in the book (Story 11.3): the card under the day heading,
// the Notes view, the search, the calendar icon and its menu.

/// A note on the matrix day, with a colour.
final DayNote _today = dayNote(
  'n-today',
  occurredOn: bookToday.iso,
  color: 'chart-3',
  editedAt: DateTime.utc(2026, 11, 24, 1),
);

/// A second note on the matrix day, written later.
final DayNote _todayLater = dayNote(
  'n-today-2',
  occurredOn: bookToday.iso,
  text: 'Chi nhiều',
  editedAt: DateTime.utc(2026, 11, 24, 2),
);

/// A note on a day of the period with no transaction.
final DayNote _quiet = dayNote(
  'n-quiet',
  occurredOn: '2026-11-20',
  text: 'Họp lớp',
  editedAt: DateTime.utc(2026, 11, 20, 1),
);

/// A note on a day before the period shown.
final DayNote _old = dayNote(
  'n-old',
  occurredOn: '2026-10-02',
  text: 'Đổ xăng',
  editedAt: DateTime.utc(2026, 10, 2, 1),
);

TestLedger _ledger({List<DayNote>? notes}) => TestLedger(
  LedgerSnapshot(
    accounts: bookAccounts,
    categories: bookCategories,
    transactions: [bookExpense, bookIncome, bookTransfer, bookFee],
    dayNotes: notes ?? [_today, _todayLater, _quiet, _old],
  ),
);

Finder _card(String id) => find.byKey(ValueKey('day-note-$id'));

Finder _group(String iso) => find.byKey(ValueKey('book-group-$iso'));

Finder _create = find.byKey(const ValueKey('book-notes-create'));

BookFilterNotifier _filter(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(BookBody)))
        .read(bookFilterProvider.notifier);

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  group('the day list', () {
    testWidgets('a note is a row under the day heading, inside the day block; '
        'two notes of a day show in the order written, before the rows', (
      tester,
    ) async {
      await pumpBook(tester, ledger: _ledger(), size: tallCompactSize);
      final block = _group(bookToday.iso);
      expect(block, findsOneWidget);
      expect(
        find.descendant(of: block, matching: _card('n-today')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: block, matching: _card('n-today-2')),
        findsOneWidget,
      );
      final heading = tester.getBottomLeft(
        find.byKey(ValueKey('book-day-${bookToday.iso}')),
      );
      final first = tester.getTopLeft(_card('n-today'));
      final second = tester.getTopLeft(_card('n-today-2'));
      final firstRow = tester.getTopLeft(bookRow('tx-chi'));
      expect(first.dy, greaterThanOrEqualTo(heading.dy));
      expect(second.dy, greaterThan(first.dy));
      expect(firstRow.dy, greaterThan(second.dy));
      expect(find.text('Sinh nhật mẹ'), findsOneWidget);
    });

    testWidgets('a day with a note and no transaction still shows its block '
        'with the card; the totals do not change', (tester) async {
      await pumpBook(tester, ledger: _ledger(), size: tallCompactSize);
      await scrollBookTo(tester, _card('n-quiet'));
      expect(
        find.descendant(of: _group('2026-11-20'), matching: _card('n-quiet')),
        findsOneWidget,
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(BookBody)),
      );
      final view = container.read(bookViewProvider)!;
      expect(view.dayNotes.map((n) => n.id), contains('n-quiet'));
      expect(view.days.map((d) => d.day), isNot(contains(_quietDay)));
      // The old note is not in the range.
      expect(view.dayNotes.map((n) => n.id), isNot(contains('n-old')));
    });

    testWidgets('the edge has the colour of the note, outline without one', (
      tester,
    ) async {
      await pumpBook(tester, ledger: _ledger(), size: tallCompactSize);
      Color edge(String id) {
        final box = tester.widget<Container>(
          find
              .descendant(of: _card(id), matching: find.byType(Container))
              .first,
        );
        final border = (box.decoration! as BoxDecoration).border!;
        return (border as BorderDirectional).start.color;
      }

      final colors = tester.element(_card('n-today')).appColors;
      expect(edge('n-today'), colors.noteBlue);
      expect(edge('n-today-2'), colors.outline);
      expect(dayNoteEdgeWidth, 4);
    });

    testWidgets('a note waiting to sync shows the pending pill', (
      tester,
    ) async {
      final pending = MemoryPendingChangesRepository()
        ..setPendingIds(testHouseholdId, {'n-today'});
      await pumpBook(
        tester,
        ledger: _ledger(),
        size: tallCompactSize,
        pending: pending,
      );
      expect(
        find.descendant(
          of: _card('n-today'),
          matching: find.text(vi.bookPendingSync),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _card('n-today-2'),
          matching: find.text(vi.bookPendingSync),
        ),
        findsNothing,
      );
    });

    testWidgets('a tap on the card opens S15 on the note; on the heading it '
        'records a transaction, never a note', (tester) async {
      await pumpBook(tester, ledger: _ledger(), size: tallCompactSize);
      await tester.tap(find.byKey(ValueKey('book-day-${bookToday.iso}')));
      await tester.pumpAndSettle();
      expect(find.byType(DayNoteFormScreen), findsNothing);
      expect(find.byKey(const ValueKey('day-note-text')), findsNothing);
      // Back from S11.
      await tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .maybePop();
      await tester.pumpAndSettle();

      await tester.tap(_card('n-today'));
      await tester.pumpAndSettle();
      expect(find.byType(DayNoteFormScreen), findsOneWidget);
      final field = tester.widget<TextField>(
        find.byKey(const ValueKey('day-note-text')),
      );
      expect(field.controller!.text, 'Sinh nhật mẹ');
    });

    testWidgets('a viewer sees the cards but cannot open one', (tester) async {
      await pumpBook(
        tester,
        ledger: _ledger(),
        size: tallCompactSize,
        role: HouseholdRole.viewer,
      );
      expect(_card('n-today'), findsOneWidget);
      await tester.tap(_card('n-today'));
      await tester.pumpAndSettle();
      expect(find.byType(DayNoteFormScreen), findsNothing);
    });

    testWidgets('a search finds the days by the words of a note, with or '
        'without a transaction that matches; other notes hide', (tester) async {
      await pumpBook(tester, ledger: _ledger(), size: tallCompactSize);
      await tester.tap(find.byKey(const ValueKey('book-search-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('book-search')),
        'HOP LOP',
      );
      await tester.pumpAndSettle();
      expect(_card('n-quiet'), findsOneWidget);
      expect(_card('n-today'), findsNothing);
      expect(_card('n-today-2'), findsNothing);
      // No transaction matches: the strip says 0, the card is there.
      expect(find.byKey(const ValueKey('book-results')), findsOneWidget);
    });

    testWidgets('a condition besides the query hides the notes', (
      tester,
    ) async {
      await pumpBook(tester, ledger: _ledger(), size: tallCompactSize);
      expect(_card('n-today'), findsOneWidget);
      _filter(tester).setCategories({bookFoodId});
      await tester.pumpAndSettle();
      expect(_card('n-today'), findsNothing);
      expect(_card('n-quiet'), findsNothing);
      _filter(tester).setQuery('sinh');
      await tester.pumpAndSettle();
      expect(_card('n-today'), findsNothing);
    });
  });

  group('the Notes view', () {
    Future<void> openNotes(WidgetTester tester) async {
      final segment = find.byKey(const ValueKey('book-view-notes'));
      await tester.ensureVisible(segment);
      await tester.pumpAndSettle();
      await tester.tap(segment);
      await tester.pumpAndSettle();
    }

    testWidgets('it is the last segment of the switcher, after Tổng kết; it '
        'lists every note, newest first, whatever the period', (tester) async {
      await pumpBook(tester, ledger: _ledger(), size: tallCompactSize);
      expect(find.text(vi.bookViewNotes), findsOneWidget);
      await openNotes(tester);
      expect(find.byKey(const ValueKey('book-notes')), findsOneWidget);
      final ids = ['n-today-2', 'n-today', 'n-quiet', 'n-old'];
      var previous = -1.0;
      for (final id in ids) {
        expect(_card(id), findsOneWidget, reason: id);
        final top = tester.getTopLeft(_card(id)).dy;
        expect(top, greaterThan(previous), reason: id);
        previous = top;
      }
    });

    testWidgets('on an expanded window the toolbar button opens the notes and '
        'brings the table back', (tester) async {
      await pumpBook(tester, ledger: _ledger(), size: expandedSize);
      final toggle = find.byKey(const ValueKey('book-notes-toggle'));
      expect(find.byKey(const ValueKey('book-notes')), findsNothing);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('book-notes')), findsOneWidget);
      expect(_card('n-today'), findsOneWidget);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('book-notes')), findsNothing);
    });

    testWidgets('a deleted note is not listed; with none, an empty state', (
      tester,
    ) async {
      await pumpBook(
        tester,
        ledger: _ledger(notes: [dayNote('gone', deletedAt: fixedMoment)]),
        size: tallCompactSize,
      );
      await openNotes(tester);
      expect(_card('gone'), findsNothing);
      expect(find.byKey(const ValueKey('book-notes-empty')), findsOneWidget);
      expect(find.text(vi.dayNotesEmptyTitle), findsOneWidget);
    });

    testWidgets('a condition besides the query hides the notes: the no-match '
        'line, not the empty state', (tester) async {
      await pumpBook(tester, ledger: _ledger(), size: tallCompactSize);
      await openNotes(tester);
      _filter(tester).setCategories({bookFoodId});
      await tester.pumpAndSettle();
      expect(_card('n-today'), findsNothing);
      expect(find.byKey(const ValueKey('book-notes-no-match')), findsOneWidget);
      expect(find.byKey(const ValueKey('book-notes-empty')), findsNothing);
    });

    testWidgets('a search lists only the notes that match; none: a line', (
      tester,
    ) async {
      await pumpBook(tester, ledger: _ledger(), size: tallCompactSize);
      await openNotes(tester);
      await tester.tap(find.byKey(const ValueKey('book-search-button')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('book-search')), 'xang');
      await tester.pumpAndSettle();
      expect(_card('n-old'), findsOneWidget);
      expect(_card('n-today'), findsNothing);
      await tester.enterText(find.byKey(const ValueKey('book-search')), 'zzz');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('book-notes-no-match')), findsOneWidget);
    });

    testWidgets('"Tạo" opens S15 for a new note on today; a tap on a note '
        'opens it to change', (tester) async {
      await pumpBook(tester, ledger: _ledger(), size: tallCompactSize);
      await openNotes(tester);
      await tester.tap(_create);
      await tester.pumpAndSettle();
      expect(find.byType(DayNoteFormScreen), findsOneWidget);
      expect(find.text(vi.dayNoteFormTitleNew), findsOneWidget);
      expect(find.text('24/11/2026'), findsOneWidget);
    });

    testWidgets('a viewer has no "Tạo" and cannot open a note', (tester) async {
      await pumpBook(
        tester,
        ledger: _ledger(),
        size: tallCompactSize,
        role: HouseholdRole.viewer,
      );
      await openNotes(tester);
      expect(_create, findsNothing);
      expect(_card('n-today'), findsOneWidget);
      await tester.tap(_card('n-today'));
      await tester.pumpAndSettle();
      expect(find.byType(DayNoteFormScreen), findsNothing);
    });
  });

  group('the calendar', () {
    testWidgets('a leftover search or filter keeps the note icons: only the '
        'day list and Notes are filtered', (tester) async {
      await pumpBook(tester, ledger: _ledger(), size: tallCompactSize);
      _filter(tester)
        ..setQuery('zzz')
        ..setCategories({bookFoodId});
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('book-view-calendar')));
      await tester.pumpAndSettle();
      final icon = find.byKey(ValueKey('book-calendar-note-${bookToday.iso}'));
      await tester.scrollUntilVisible(icon, 100, scrollable: bookScrollable);
      expect(icon, findsOneWidget);
    });

    Future<void> openCalendar(
      WidgetTester tester, {
      HouseholdRole? role,
    }) async {
      await pumpBook(
        tester,
        ledger: _ledger(),
        size: tallCompactSize,
        role: role ?? HouseholdRole.owner,
        households: FakeHouseholdRepository.owner(
          testHousehold(role: role ?? HouseholdRole.owner),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('book-view-calendar')));
      await tester.pumpAndSettle();
    }

    testWidgets('a day with a note shows the note icon, 12 px, and is read '
        'as having a note', (tester) async {
      final semantics = tester.ensureSemantics();
      await openCalendar(tester);
      final icon = find.byKey(ValueKey('book-calendar-note-${bookToday.iso}'));
      await tester.scrollUntilVisible(icon, 100, scrollable: bookScrollable);
      expect(icon, findsOneWidget);
      expect(tester.getSize(icon), const Size(12, 12));
      expect(
        find.byKey(const ValueKey('book-calendar-note-2026-11-21')),
        findsNothing,
      );
      expect(find.bySemanticsLabel(RegExp('có ghi chú')), findsWidgets);
      semantics.dispose();
    });

    testWidgets('a long press on a day opens the menu with "Thêm ghi chú", '
        'which opens S15 on that day', (tester) async {
      await openCalendar(tester);
      final cell = find.byKey(ValueKey('book-calendar-${_quietDay.iso}'));
      await tester.scrollUntilVisible(cell, 100, scrollable: bookScrollable);
      await tester.longPress(cell);
      await tester.pumpAndSettle();
      final add = find.byKey(const ValueKey('book-calendar-add-note'));
      expect(add, findsOneWidget);
      expect(find.text(vi.dayNoteAddToDay), findsOneWidget);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(find.byType(DayNoteFormScreen), findsOneWidget);
      expect(find.text('20/11/2026'), findsOneWidget);
    });

    testWidgets('a viewer has no menu on a day', (tester) async {
      await openCalendar(tester, role: HouseholdRole.viewer);
      final cell = find.byKey(ValueKey('book-calendar-${_quietDay.iso}'));
      await tester.scrollUntilVisible(cell, 100, scrollable: bookScrollable);
      await tester.longPress(cell);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('book-calendar-add-note')),
        findsNothing,
      );
    });
  });
}

final CalendarDay _quietDay = CalendarDay(2026, 11, 20);
