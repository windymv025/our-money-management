import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/book_filter.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_filter_bar.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/book/book_table.dart';
import 'package:our_money/presentation/book/book_toolbar.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/book_harness.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/shell_harness.dart';

/// The pinned header and its content.
final Finder _pinned = find.byKey(const ValueKey('book-toolbar'));
final Finder _content = find.byType(BookToolbar);
final Finder _filterButton = find.byKey(const ValueKey('book-filter-button'));

/// One expense a day on the [count] days up to [bookToday].
List<Transaction> _daily(int count) => [
  for (var i = 0; i < count; i++)
    expense(
      'day-$i',
      amount: vnd(1000 + i),
      categoryId: bookFoodId,
      account: owned(bookWalletId),
      occurredOn: bookToday.addDays(-i),
      occurredAt: localAt(bookToday.addDays(-i), 12),
      note: 'd$i',
    ),
];

BookFilter _filterOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(BookBody)))
        .read(bookFilterProvider);

BookFilterNotifier _notifier(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(BookBody)))
        .read(bookFilterProvider.notifier);

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  group('compact', () {
    testWidgets('360 × 800, 100%, no filter: the header is at most 180 tall '
        'and the first day starts high on the screen', (tester) async {
      await pumpBook(tester);

      expect(_pinned, findsOneWidget);
      expect(tester.getSize(_content).height, lessThanOrEqualTo(180));
      // The switcher over the header: the range with the buttons, the strip.
      final switcher = tester.getRect(
        find.byKey(const ValueKey('book-view-switcher')),
      );
      final range = tester.getRect(
        find.byKey(const ValueKey('book-period-range')),
      );
      final strip = tester.getRect(find.byType(SummaryStrip));
      expect(switcher.bottom, lessThan(range.top));
      expect(range.bottom, lessThan(strip.top));
      final search = tester.getRect(
        find.byKey(const ValueKey('book-search-button')),
      );
      final filter = tester.getRect(_filterButton);
      expect(search.center.dy, moreOrLessEquals(range.center.dy, epsilon: 8));
      expect(filter.left, greaterThanOrEqualTo(search.right));
      expect(search.width, BookToolbarTokens.iconButtonSize);
      expect(filter.height, BookToolbarTokens.iconButtonSize);
      // The first day shows on the first screen, under the header (the scope
      // note of its totals is at the foot of the list).
      final firstDay = tester.getTopLeft(find.byType(DayGroupHeader).first).dy;
      expect(firstDay, tester.getBottomLeft(_pinned).dy);
      expect(firstDay, lessThanOrEqualTo(260));
    });

    testWidgets('the switcher scrolls away and the header stays on top, with '
        'a hairline under it', (tester) async {
      await pumpBook(
        tester,
        size: const Size(360, 600),
        ledger: TestLedger(bookLedger(_daily(20))),
      );
      final colors = Theme.of(tester.element(_pinned)).colorScheme;
      final switcher = find.byKey(const ValueKey('book-view-switcher'));
      final top = tester.getTopLeft(switcher).dy;

      await tester.drag(bookScrollable, const Offset(0, -500));
      await tester.pumpAndSettle();

      expect(switcher.hitTestable(), findsNothing);
      expect(tester.getTopLeft(_pinned).dy, lessThanOrEqualTo(top));
      expect(find.byType(SummaryStrip).hitTestable(), findsOneWidget);
      final decoration =
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: _pinned,
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      expect(decoration.border!.bottom.color, colors.outlineVariant);
    });

    testWidgets('a header taller than 40% of the window is not pinned: it '
        'scrolls with the list', (tester) async {
      await pumpBook(
        tester,
        size: const Size(360, 520),
        textScale: 2,
        ledger: TestLedger(bookLedger(_daily(20))),
      );

      expect(_pinned, findsNothing);
      expect(
        tester.getSize(_content).height,
        greaterThan(520 * BookToolbarTokens.maxPinnedShare),
      );
      final before = tester.getTopLeft(_content).dy;
      await tester.drag(bookScrollable, const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(_content).dy, lessThan(before));
      // The search field keeps working in it.
      expect(find.byType(BookToolbar), findsOneWidget);
    });

    testWidgets('scrolled down, the search makes the header too tall to '
        'pin: the field stays open, in view and focused', (tester) async {
      await pumpBook(
        tester,
        size: const Size(360, 440),
        ledger: TestLedger(bookLedger(_daily(20))),
      );
      expect(_pinned, findsOneWidget);
      await tester.drag(bookScrollable, const Offset(0, -600));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('book-search-button')));
      await tester.pumpAndSettle();

      expect(_pinned, findsNothing);
      final field = find.byKey(const ValueKey('book-search'));
      expect(field.hitTestable(), findsOneWidget);
      expect(hasFocusIn(field), isTrue);
    });

    testWidgets('a wide window on its side: not pinned either; back to '
        'upright, it is pinned again', (tester) async {
      await pumpBook(tester, size: const Size(640, 260));
      expect(_pinned, findsNothing);

      await resizeView(tester, const Size(360, 800));
      expect(_pinned, findsOneWidget);
    });

    testWidgets('100%, 130%, 200%, light and dark: the range and the two '
        'buttons fit, nothing overflows or is cut', (tester) async {
      for (final brightness in Brightness.values) {
        for (final scale in [1.0, 1.3, 2.0]) {
          await pumpBook(tester, textScale: scale, brightness: brightness);
          expect(tester.takeException(), isNull, reason: '$brightness $scale');
          final range = find.byKey(const ValueKey('book-period-range'));
          expect(range, findsOneWidget);
          // The range wraps, never cut: its box holds its text.
          expect(tester.getSize(range).width, greaterThan(40));
          expect(
            tester.getRect(_filterButton).right,
            lessThanOrEqualTo(360),
            reason: '$brightness $scale',
          );
          if (scale >= bookToolbarBreakScale) {
            // The buttons on a line under the range.
            expect(
              tester.getRect(_filterButton).top,
              greaterThanOrEqualTo(tester.getRect(range).bottom),
              reason: '$brightness $scale',
            );
          }
        }
      }
    });

    testWidgets('the badge counts the conditions, not the words of the '
        'search; opened from elsewhere with a filter, chip and badge show', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpBook(tester);
      final badge = find.byKey(const ValueKey('book-filter-badge'));
      expect(badge, findsNothing);

      _notifier(tester)
        ..setQuery('cho')
        ..setCategories({bookFoodId});
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: badge, matching: find.text('1')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Bộ lọc, đang lọc 1 điều kiện'),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('book-filter-categories')),
          matching: find.text('Danh mục: Ăn uống'),
        ),
        findsOneWidget,
      );
      // The badge is `on-primary` on `primary`.
      final colors = Theme.of(tester.element(badge)).colorScheme;
      final decoration =
          tester.widget<DecoratedBox>(badge).decoration as BoxDecoration;
      expect(decoration.color, colors.primary);
      expect(
        tester
            .widget<Text>(find.descendant(of: badge, matching: find.text('1')))
            .style!
            .color,
        colors.onPrimary,
      );
      semantics.dispose();
    });

    testWidgets('🔍 opens the field in a row of its own, focused; the words '
        'keep it open in another view and back; "Đóng tìm" closes it', (
      tester,
    ) async {
      await pumpBook(tester);
      await tester.tap(find.byKey(const ValueKey('book-search-button')));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('book-search'));
      expect(hasFocusIn(field), isTrue);
      // Under the range row.
      expect(
        tester.getTopLeft(field).dy,
        greaterThan(
          tester
              .getBottomLeft(find.byKey(const ValueKey('book-period-range')))
              .dy,
        ),
      );

      await tester.enterText(field, 'cho');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('book-view-calendar')));
      await tester.pumpAndSettle();
      expect(field, findsNothing);
      expect(find.byKey(const ValueKey('book-search-button')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('book-view-day')));
      await tester.pumpAndSettle();
      expect(field, findsOneWidget);
      expect(_filterOf(tester).query, 'cho');

      await tester.tap(find.byKey(const ValueKey('book-search-close')));
      await tester.pumpAndSettle();
      expect(field, findsNothing);
      expect(_filterOf(tester).query, '');
    });

    testWidgets('the other views are not searched or filtered: no buttons '
        'there, the strip still pinned', (tester) async {
      await pumpBook(tester);
      for (final view in ['calendar', 'week', 'month', 'summary']) {
        await tester.tap(find.byKey(ValueKey('book-view-$view')));
        await tester.pumpAndSettle();
        expect(_filterButton, findsNothing, reason: view);
        expect(find.byType(SummaryStrip), findsOneWidget, reason: view);
        expect(_pinned, findsOneWidget, reason: view);
      }
    });
  });

  group('expanded', () {
    testWidgets('1280 × 800: the field and "Bộ lọc" in the title row; the '
        'range and the totals in the card, over the heading row; nine days '
        'in view', (tester) async {
      await pumpBook(
        tester,
        size: const Size(1280, 800),
        ledger: TestLedger(bookLedger(_daily(30))),
      );

      final range = tester.getRect(
        find.byKey(const ValueKey('book-period-range')),
      );
      final field = tester.getRect(find.byKey(const ValueKey('book-search')));
      final button = tester.getRect(_filterButton);
      expect(field.width, closeTo(BookToolbarTokens.searchFieldWidthTitle, 24));
      expect(button.center.dy, moreOrLessEquals(field.center.dy, epsilon: 16));
      expect(field.right, lessThan(button.left));
      expect(find.text(vi.bookFilterButton), findsOneWidget);
      expect(find.byKey(const ValueKey('book-search-button')), findsNothing);

      final strip = tester.getRect(find.byType(SummaryStrip));
      final heading = tester.getRect(
        find.byKey(const ValueKey('book-table-heading')),
      );
      expect(range.top, greaterThan(field.bottom));
      expect(range.center.dy, moreOrLessEquals(strip.center.dy, epsilon: 16));
      expect(range.right, lessThan(strip.left));
      expect(strip.bottom, lessThanOrEqualTo(heading.top));
      expect(heading.top, lessThanOrEqualTo(220));
      expect(tester.takeException(), isNull);
    });

    testWidgets('1024 × 800: no room in the title row, the field and "Bộ '
        'lọc" are over the card', (tester) async {
      await pumpBook(tester, size: const Size(1024, 800));
      final field = tester.getRect(find.byKey(const ValueKey('book-search')));
      expect(
        field.width,
        closeTo(BookToolbarTokens.searchFieldWidthExpanded, 24),
      );
      expect(
        field.bottom,
        lessThan(
          tester.getTopLeft(find.byKey(const ValueKey('book-period-range'))).dy,
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('the range, the totals and the heading row stay on top while '
        'the rows scroll', (tester) async {
      await pumpBook(
        tester,
        size: const Size(1280, 800),
        ledger: TestLedger(bookLedger(_daily(30))),
      );
      final heading = find.byKey(const ValueKey('book-table-heading'));
      final before = tester.getTopLeft(heading).dy;

      await tester.drag(find.byType(BookTable), const Offset(0, -700));
      await tester.pumpAndSettle();

      final after = tester.getTopLeft(heading).dy;
      expect(after, lessThan(before));
      expect(find.byType(SummaryStrip).hitTestable(), findsOneWidget);
      // Pinned right under the top of the window area, still visible.
      expect(heading.hitTestable(), findsOneWidget);
      expect(after, greaterThanOrEqualTo(0));
      expect(after, lessThan(200));
    });

    testWidgets('"Bộ lọc (1)" opens a popover of the same rows: ↑/↓ between '
        'them, Enter opens the menu of the field, Escape closes a layer and '
        'gives the focus back', (tester) async {
      await pumpBook(tester, size: const Size(1280, 800));
      _notifier(tester).setKinds({TransactionKind.expense});
      await tester.pumpAndSettle();
      expect(find.text(vi.bookFilterButtonCount(1)), findsOneWidget);
      // The chip of the condition is in the row under.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('book-filter-kinds')),
          matching: find.text('Loại: Chi'),
        ),
        findsOneWidget,
      );

      await tester.tap(_filterButton);
      await tester.pumpAndSettle();
      for (final row in BookFilterRow.values) {
        expect(
          find.byKey(ValueKey('book-filter-row-${row.name}')),
          findsOneWidget,
          reason: row.name,
        );
      }

      // Enter opens the menu of the field the focus is on.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(BookFilterSheet), findsOneWidget);

      // Escape closes the menu, then the focus is on the button.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(BookFilterSheet), findsNothing);
      expect(hasFocusIn(_filterButton), isTrue);
      expect(_filterOf(tester).kinds, {TransactionKind.expense});
    });

    testWidgets('a long day: the strip and the table do not overflow at '
        '200% text', (tester) async {
      await pumpBook(
        tester,
        size: const Size(1280, 800),
        textScale: 2,
        ledger: TestLedger(bookLedger(_daily(5))),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(BookToolbar), findsOneWidget);
    });
  });

  testWidgets('the date helper of the fixtures: days go back from today', (
    tester,
  ) async {
    expect(bookToday.addDays(-1), CalendarDay(2026, 11, 23));
  });
}
