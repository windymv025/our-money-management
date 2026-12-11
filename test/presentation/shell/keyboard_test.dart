import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';

import '../../support/book_harness.dart';
import '../../support/record_harness.dart';

// Story 11.5: the keyboard on the expanded layout.

const ValueKey<String> _bar = ValueKey('batch-action-bar');

String? _focusLabel() => FocusManager.instance.primaryFocus?.debugLabel;

Future<void> _press(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  List<LogicalKeyboardKey> held = const [],
}) async {
  for (final modifier in held) {
    await tester.sendKeyDownEvent(modifier);
  }
  await tester.sendKeyEvent(key);
  for (final modifier in held.reversed) {
    await tester.sendKeyUpEvent(modifier);
  }
  await tester.pumpAndSettle();
}

Future<void> _typeAmount(WidgetTester tester) async {
  for (final (key, character) in [
    (LogicalKeyboardKey.digit5, '5'),
    (LogicalKeyboardKey.digit0, '0'),
    (LogicalKeyboardKey.digit0, '0'),
    (LogicalKeyboardKey.digit0, '0'),
  ]) {
    await tester.sendKeyDownEvent(key, character: character);
    await tester.sendKeyUpEvent(key);
  }
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  Future<void> pumpExpandedBook(
    WidgetTester tester, {
    HouseholdRole role = HouseholdRole.owner,
  }) async {
    await pumpRecord(
      tester,
      bookServer(),
      location: '/book',
      size: tallExpandedSize,
      role: role,
    );
  }

  group('skip link', () {
    testWidgets('the first Tab stop is "Bỏ qua tới bảng Giao dịch"; Enter '
        'moves the focus into the table', (tester) async {
      await pumpExpandedBook(tester);

      await _press(tester, LogicalKeyboardKey.tab);
      expect(_focusLabel(), 'SkipToTable');
      expect(find.text(vi.skipToTable), findsOneWidget);

      await _press(tester, LogicalKeyboardKey.enter);
      expect(_focusLabel(), 'BookTable');
      // The link hides once it lost the focus.
      expect(find.text(vi.skipToTable), findsNothing);
    });

    testWidgets('a screen without a table has no link', (tester) async {
      await pumpRecord(tester, bookServer(), size: tallExpandedSize);

      await _press(tester, LogicalKeyboardKey.tab);
      expect(_focusLabel(), isNot('SkipToTable'));
    });
  });

  group('N and /', () {
    testWidgets('N opens a new expense for the owner', (tester) async {
      await pumpExpandedBook(tester);

      await _press(tester, LogicalKeyboardKey.keyN);

      expect(find.byType(RecordFormPanel), findsOneWidget);
    });

    testWidgets('N works with the focus in the table too', (tester) async {
      await pumpExpandedBook(tester);
      await _press(tester, LogicalKeyboardKey.tab);
      await _press(tester, LogicalKeyboardKey.enter);

      await _press(tester, LogicalKeyboardKey.keyN);

      expect(find.byType(RecordFormPanel), findsOneWidget);
    });

    testWidgets('N does nothing for a viewer', (tester) async {
      await pumpExpandedBook(tester, role: HouseholdRole.viewer);

      await _press(tester, LogicalKeyboardKey.keyN);

      expect(find.byType(RecordFormPanel), findsNothing);
    });

    testWidgets('N typed in the search field is a letter, not a shortcut', (
      tester,
    ) async {
      await pumpExpandedBook(tester);
      await tester.tap(find.byKey(const ValueKey('book-search')));
      await tester.pump();

      await _press(tester, LogicalKeyboardKey.keyN);

      expect(find.byType(RecordFormPanel), findsNothing);
    });

    testWidgets('/ moves the focus to the search field', (tester) async {
      await pumpExpandedBook(tester);
      await _press(tester, LogicalKeyboardKey.tab);
      await _press(tester, LogicalKeyboardKey.enter);
      expect(_focusLabel(), 'BookTable');

      await _press(tester, LogicalKeyboardKey.slash);

      expect(_focusLabel(), 'book-search');
    });

    testWidgets('N opens the form on a compact window', (tester) async {
      await pumpRecord(
        tester,
        bookServer(),
        location: '/book',
        size: tallCompactSize,
      );

      await _press(tester, LogicalKeyboardKey.keyN);

      expect(find.byKey(recordAmount), findsOneWidget);
    });

    testWidgets('/ opens the search on a compact window', (tester) async {
      await pumpRecord(
        tester,
        bookServer(),
        location: '/book',
        size: tallCompactSize,
      );
      expect(find.byKey(const ValueKey('book-search')), findsNothing);

      await _press(tester, LogicalKeyboardKey.slash);

      expect(find.byKey(const ValueKey('book-search')), findsOneWidget);
      expect(_focusLabel(), 'book-search');
    });
  });

  group('selection', () {
    testWidgets('Shift+Tab from the table goes to the action bar, Esc clears '
        'the selection', (tester) async {
      await pumpExpandedBook(tester);
      await _press(tester, LogicalKeyboardKey.tab);
      await _press(tester, LogicalKeyboardKey.enter);
      await _press(tester, LogicalKeyboardKey.space);
      expect(find.byKey(_bar), findsOneWidget);

      await _press(
        tester,
        LogicalKeyboardKey.tab,
        held: [LogicalKeyboardKey.shiftLeft],
      );
      expect(_focusLabel(), 'BatchBar');

      await _press(tester, LogicalKeyboardKey.escape);
      expect(find.byKey(_bar), findsNothing);
    });

    testWidgets('Shift+Tab goes on as usual while nothing is chosen', (
      tester,
    ) async {
      await pumpExpandedBook(tester);
      await _press(tester, LogicalKeyboardKey.tab);
      await _press(tester, LogicalKeyboardKey.enter);

      await _press(
        tester,
        LogicalKeyboardKey.tab,
        held: [LogicalKeyboardKey.shiftLeft],
      );

      expect(_focusLabel(), isNot('BatchBar'));
    });
  });

  group('record form', () {
    testWidgets('Ctrl+Enter saves from the note; the new row of the table '
        'takes the focus', (tester) async {
      final server = bookServer();
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallExpandedSize,
      );
      await _press(tester, LogicalKeyboardKey.keyN);
      await _typeAmount(tester);
      await chooseCategory(tester, marketId, parentId: foodId);
      await chooseAccount(tester, walletId);
      await tapShown(tester, find.byKey(recordNote));
      final before = storedTransactions(server).length;

      await _press(
        tester,
        LogicalKeyboardKey.enter,
        held: [LogicalKeyboardKey.controlLeft],
      );

      expect(find.byType(RecordFormPanel), findsNothing);
      expect(storedTransactions(server).length, before + 1);
      expect(_focusLabel(), 'BookTable');
    });

    testWidgets('Cmd+Enter saves too', (tester) async {
      final server = bookServer();
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallExpandedSize,
      );
      await _press(tester, LogicalKeyboardKey.keyN);
      await _typeAmount(tester);
      await chooseCategory(tester, marketId, parentId: foodId);
      await chooseAccount(tester, walletId);
      await tapShown(tester, find.byKey(recordNote));

      await _press(
        tester,
        LogicalKeyboardKey.enter,
        held: [LogicalKeyboardKey.metaLeft],
      );

      expect(find.byType(RecordFormPanel), findsNothing);
    });

    testWidgets('Enter saves from the amount field', (tester) async {
      final server = bookServer();
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallExpandedSize,
      );
      await _press(tester, LogicalKeyboardKey.keyN);
      await _typeAmount(tester);
      await chooseCategory(tester, marketId, parentId: foodId);
      await chooseAccount(tester, walletId);
      await tester.tap(find.byKey(recordAmount));
      await tester.pumpAndSettle();

      await _press(tester, LogicalKeyboardKey.enter);

      expect(find.byType(RecordFormPanel), findsNothing);
    });

    testWidgets('Enter in the multi-line note does not save', (tester) async {
      final server = bookServer();
      await pumpRecord(
        tester,
        server,
        location: '/book',
        size: tallExpandedSize,
      );
      await _press(tester, LogicalKeyboardKey.keyN);
      await _typeAmount(tester);
      await chooseCategory(tester, marketId, parentId: foodId);
      await chooseAccount(tester, walletId);
      await tapShown(tester, find.byKey(recordNote));
      final before = storedTransactions(server).length;

      await _press(tester, LogicalKeyboardKey.enter);

      expect(find.byType(RecordFormPanel), findsOneWidget);
      expect(storedTransactions(server).length, before);
    });
  });

  group('shortcut list', () {
    testWidgets('"Phím tắt" in the user menu opens the list', (tester) async {
      await pumpExpandedBook(tester);

      await tester.tap(
        find.descendant(
          of: find.byType(AppSidebarNav),
          matching: find.byIcon(Symbols.more_vert_rounded),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('account-menu-shortcuts')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('keyboard-shortcuts')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('keyboard-shortcuts')),
          matching: find.text(vi.shortcutsRowNew),
        ),
        findsOneWidget,
      );
      expect(find.text(vi.shortcutsRowSaveAny), findsOneWidget);
    });
  });
}
