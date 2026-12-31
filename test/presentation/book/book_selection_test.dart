import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/book/book_selection.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/book/transaction_row.dart';

import '../../support/book_harness.dart';
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_members_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';

const ValueKey<String> _bar = ValueKey('batch-action-bar');
const ValueKey<String> _count = ValueKey('batch-count');
const ValueKey<String> _exit = ValueKey('batch-exit');

Finder _countText(String text) => find.byWidgetPredicate(
  (widget) => widget is Text && widget.key == _count && widget.data == text,
);

Finder _rowInk(String id) =>
    find.descendant(of: bookRow(id), matching: find.byType(InkWell));

/// The same transaction of the matrix day as another member's transfer to
/// their private fund: it cannot be chosen.
final Transaction _privateFundTransfer = transfer(
  'tx-pf',
  amount: vnd(300000),
  from: owned(bookWalletId),
  to: const AccountRef.privateFundOf(lanMembershipId),
  occurredOn: bookToday,
  occurredAt: localAt(bookToday, 10),
  createdBy: 'uid-lan',
);

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(BookBody)));

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  group('compact', () {
    testWidgets('a long press starts the selection mode; a tap chooses '
        'another row; ✕ leaves it', (tester) async {
      final server = bookServer();
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallCompactSize,
      );

      expect(find.byKey(_bar), findsNothing);
      await tester.longPress(bookRow('tx-thu'));
      await tester.pumpAndSettle();

      expect(find.byKey(_bar), findsOneWidget);
      expect(_countText(vi.bookSelectionCount(1)), findsOneWidget);
      // A checkbox replaces the icon of every row.
      expect(find.byType(Checkbox), findsWidgets);

      await tester.tap(bookRow('tx-chi'));
      await tester.pumpAndSettle();
      expect(_countText(vi.bookSelectionCount(2)), findsOneWidget);

      await tester.tap(bookRow('tx-chi'));
      await tester.pumpAndSettle();
      expect(_countText(vi.bookSelectionCount(1)), findsOneWidget);

      await tester.tap(find.byKey(_exit));
      await tester.pumpAndSettle();
      expect(find.byKey(_bar), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
    });

    testWidgets('the ⋮ menu has "Chọn", which starts with nothing chosen; '
        'a row tap does not open its details', (tester) async {
      final server = bookServer();
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallCompactSize,
      );

      await tester.tap(find.byKey(const ValueKey('book-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('book-select')));
      await tester.pumpAndSettle();

      expect(_countText(vi.bookSelectionCount(0)), findsOneWidget);
      await tester.tap(bookRow('tx-thu'));
      await tester.pumpAndSettle();
      expect(_countText(vi.bookSelectionCount(1)), findsOneWidget);
      expect(
        find.byKey(const ValueKey('transaction-detail-delete')),
        findsNothing,
      );
    });

    testWidgets('the day heading does not open the record form in selection '
        'mode', (tester) async {
      final server = bookServer();
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallCompactSize,
      );
      final button = find.descendant(
        of: find.byType(DayGroupHeader),
        matching: find.byType(InkWell),
      );
      expect(button, findsWidgets);

      await tester.longPress(bookRow('tx-thu'));
      await tester.pumpAndSettle();

      expect(button, findsNothing);
    });

    testWidgets('Back leaves the selection mode', (tester) async {
      final server = bookServer();
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallCompactSize,
      );
      await tester.longPress(bookRow('tx-thu'));
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byKey(_bar), findsNothing);
    });

    testWidgets('Esc leaves the selection mode', (tester) async {
      final server = bookServer();
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallCompactSize,
      );
      await tester.longPress(bookRow('tx-thu'));
      await tester.pumpAndSettle();
      tester.widget<InkWell>(_rowInk('tx-thu')).focusNode!.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.byKey(_bar), findsNothing);
    });

    testWidgets('a viewer has no "Chọn" and no bar', (tester) async {
      await pumpBook(tester, size: tallCompactSize, role: HouseholdRole.viewer);

      expect(find.byType(Checkbox), findsNothing);
      await tester.tap(find.byKey(const ValueKey('book-more')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('book-select')), findsNothing);
      expect(find.byKey(const ValueKey('book-export')), findsOneWidget);
    });

    testWidgets("a transfer into another member's private fund has its box "
        'off but takes the focus and reads why', (tester) async {
      final server = bookServer();
      seedTransaction(server, _privateFundTransfer);
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallCompactSize,
      );
      await tester.longPress(bookRow('tx-thu'));
      await tester.pumpAndSettle();

      final box = find.descendant(
        of: bookRow('tx-pf'),
        matching: find.byType(Checkbox),
      );
      expect(tester.widget<Checkbox>(box).onChanged, isNull);
      await tester.tap(bookRow('tx-pf'));
      await tester.pumpAndSettle();
      expect(_countText(vi.bookSelectionCount(1)), findsOneWidget);

      final ink = tester.widget<InkWell>(_rowInk('tx-pf'));
      expect(ink.canRequestFocus, isTrue);
      expect(ink.onTap, isNotNull);
      final handle = tester.ensureSemantics();
      expect(
        tester.getSemantics(bookRow('tx-pf')).label,
        contains(vi.bookSelectionBlocked('Lan')),
      );
      handle.dispose();
    });

    testWidgets('delete: confirmation says the trash, then all rows are '
        'soft-deleted and the mode ends', (tester) async {
      final server = bookServer();
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallCompactSize,
      );
      await tester.longPress(bookRow('tx-thu'));
      await tester.pumpAndSettle();
      await tester.tap(bookRow('tx-chi'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('batch-delete')));
      await tester.pumpAndSettle();
      expect(find.text(vi.bookBulkConfirmDelete(2)), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('bulk-confirm')));
      await tester.pumpAndSettle();

      expect(storedTransaction(server, 'tx-thu')!['deleted_at'], isNotNull);
      expect(storedTransaction(server, 'tx-chi')!['deleted_at'], isNotNull);
      expect(storedTransaction(server, 'tx-ck')!['deleted_at'], isNull);
      expect(find.text(vi.bookBulkDeleted(2)), findsOneWidget);
      expect(find.byKey(_bar), findsNothing);
    });

    testWidgets('a note change: the confirmation counts the changed and the '
        'skipped, then the notes are replaced', (tester) async {
      final server = bookServer();
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallCompactSize,
      );
      await tester.longPress(bookRow('tx-thu'));
      await tester.pumpAndSettle();
      await tester.tap(bookRow('tx-chi'));
      await tester.pumpAndSettle();
      // The expense already has this note: skipped.
      await tester.tap(find.byKey(const ValueKey('batch-note')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('bulk-note-field')),
        'Chợ',
      );
      await tester.tap(find.byKey(const ValueKey('bulk-note-next')));
      await tester.pumpAndSettle();

      expect(
        find.text(
          vi.bookBulkConfirmChangeSkip(1, 1, vi.bookBulkReasonUnchanged),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('bulk-confirm')));
      await tester.pumpAndSettle();

      expect(storedTransaction(server, 'tx-thu')!['note'], 'Chợ');
      expect(find.text(vi.bookBulkChanged(1)), findsOneWidget);
    });

    testWidgets('over 100 transactions offline: nothing is written, a '
        'snackbar says a connection is needed', (tester) async {
      final server = bookServer([
        for (var i = 0; i < 101; i++) bookExpenseAt('e$i', bookToday, 8),
      ]);
      final connectivity = FakeConnectivityService.offline();
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallCompactSize,
        connectivity: connectivity,
      );
      _container(tester)
          .read(rowSelectionProvider.notifier)
          .selectAll([for (var i = 0; i < 101; i++) 'e$i']);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('batch-delete')));
      await tester.pumpAndSettle();

      expect(find.text(vi.bookBulkNeedsNetwork), findsOneWidget);
      expect(find.byKey(const ValueKey('bulk-confirm')), findsNothing);
      expect(storedTransaction(server, 'e0')!['deleted_at'], isNull);
      expect(find.byKey(_bar), findsOneWidget);
    });

    testWidgets('"Chọn tất cả kết quả" chooses every result, also the rows '
        'not scrolled to', (tester) async {
      // 23 days of two matching rows each, and one row that does not match.
      final server = bookServer([
        for (var i = 0; i < 46; i++)
          bookExpenseAt(
            'e$i',
            bookToday.addDays(-(i ~/ 2)),
            8 + i % 2,
          ).copyWith(note: 'tìm $i'),
        bookIncome,
      ]);
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallCompactSize,
      );
      _container(tester).read(bookFilterProvider.notifier).setQuery('tìm');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('book-select-all-results')));
      await tester.pumpAndSettle();

      expect(_countText(vi.bookSelectionCount(46)), findsOneWidget);
      // Fewer rows are built than chosen: the rest are off screen.
      expect(find.byType(TransactionRow).evaluate().length, lessThan(46));
    });
  });

  group('compact: more', () {
    testWidgets('a new search or filter leaves the selection mode', (
      tester,
    ) async {
      final server = bookServer();
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallCompactSize,
      );
      await tester.longPress(bookRow('tx-thu'));
      await tester.pumpAndSettle();
      expect(find.byKey(_bar), findsOneWidget);

      _container(tester).read(bookFilterProvider.notifier).setQuery('Chợ');
      await tester.pumpAndSettle();

      expect(find.byKey(_bar), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
    });

    testWidgets('category: only expense categories for expenses; the income '
        'is skipped with the reason', (tester) async {
      final server = bookServer([
        bookExpense,
        bookExpenseAt('e1', bookToday, 8),
        bookExpenseAt('e2', bookToday, 7),
        bookIncome,
      ]);
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallCompactSize,
      );

      // Mixed: the expense is changed, the income is skipped.
      await tester.longPress(bookRow('tx-thu'));
      await tester.pumpAndSettle();
      await tester.tap(bookRow('e1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('batch-category')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('category-picker-$bookFeeCategoryId')),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(vi.bookBulkConfirmChangeSkip(1, 1, vi.bookBulkReasonKind)),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('bulk-confirm')));
      await tester.pumpAndSettle();
      expect(
        storedTransaction(server, 'e1')!['category_id'],
        bookFeeCategoryId,
      );
      expect(storedTransaction(server, 'tx-thu')!['category_id'], bookSalaryId);

      // Expenses only: the picker offers expense categories.
      await tester.longPress(bookRow('e2'));
      await tester.pumpAndSettle();
      await tester.tap(bookRow('tx-chi'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('batch-category')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('category-picker-$bookSalaryId')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey('category-picker-$bookFeeCategoryId')),
      );
      await tester.pumpAndSettle();
      expect(find.text(vi.bookBulkConfirmChange(2)), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('bulk-confirm')));
      await tester.pumpAndSettle();
      expect(
        storedTransaction(server, 'e2')!['category_id'],
        bookFeeCategoryId,
      );
      expect(
        storedTransaction(server, 'tx-chi')!['category_id'],
        bookFeeCategoryId,
      );
    });
  });

  group('expanded', () {
    testWidgets('the table has a checkbox column; a click chooses, the bar '
        'shows while something is chosen, and Space and Esc work', (
      tester,
    ) async {
      final server = bookServer();
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallExpandedSize,
      );
      expect(find.byKey(_bar), findsNothing);
      expect(find.byType(Checkbox), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('book-table-check-tx-thu')));
      await tester.pumpAndSettle();
      expect(find.byKey(_bar), findsOneWidget);
      expect(_countText(vi.bookSelectionCount(1)), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('book-table-check-tx-thu')));
      await tester.pumpAndSettle();
      expect(find.byKey(_bar), findsNothing);

      // Space on the focused row chooses it, Esc clears the choice.
      Focus.of(tester.element(find.byKey(const ValueKey('book-table'))))
          .requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(_countText(vi.bookSelectionCount(1)), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(_bar), findsNothing);
    });

    testWidgets('Space does nothing for a viewer', (tester) async {
      await pumpBook(
        tester,
        size: tallExpandedSize,
        role: HouseholdRole.viewer,
      );
      Focus.of(tester.element(find.byKey(const ValueKey('book-table'))))
          .requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();

      expect(find.byKey(_bar), findsNothing);
    });

    testWidgets('a viewer has no checkbox column', (tester) async {
      await pumpBook(
        tester,
        size: tallExpandedSize,
        role: HouseholdRole.viewer,
      );

      expect(find.byType(Checkbox), findsNothing);
    });

    testWidgets("a transfer into another member's private fund has its box "
        'off', (tester) async {
      final server = bookServer();
      seedTransaction(server, _privateFundTransfer);
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallExpandedSize,
      );

      final box = find.descendant(
        of: find.byKey(const ValueKey('book-table-check-tx-pf')),
        matching: find.byType(Checkbox),
      );
      expect(tester.widget<Checkbox>(box).onChanged, isNull);
      await tester.tap(find.byKey(const ValueKey('book-table-check-tx-pf')));
      await tester.pumpAndSettle();
      expect(find.byKey(_bar), findsNothing);
    });
  });
}
