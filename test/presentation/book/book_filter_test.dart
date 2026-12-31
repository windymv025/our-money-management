import 'dart:io';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/account_detail.dart';
import 'package:our_money/domain/reports/book_filter.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_filter_bar.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/book/book_table.dart';
import 'package:our_money/presentation/book/book_toolbar.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/shell_harness.dart';

const Set<String> _goldenPlatforms = {'linux', 'windows'};

/// The chip of [field].
Finder _chip(BookFilterField field) =>
    find.byKey(ValueKey('book-filter-${field.name}'));

/// The ✕ of the chip of [field].
Finder _clear(BookFilterField field) =>
    find.byKey(ValueKey('book-filter-${field.name}-clear'));

final Finder _search = find.byKey(const ValueKey('book-search'));

final Finder _searchButton = find.byKey(const ValueKey('book-search-button'));

final Finder _filterButton = find.byKey(const ValueKey('book-filter-button'));

/// The row of the filter sheet or popover for [row].
Finder _row(BookFilterRow row) =>
    find.byKey(ValueKey('book-filter-row-${row.name}'));

/// Taps 🔍 on a compact window when the search field is not open yet.
Future<void> _openSearch(WidgetTester tester) async {
  if (_search.evaluate().isNotEmpty) return;
  await tester.tap(_searchButton);
  await tester.pumpAndSettle();
}

/// Opens the filter sheet (compact) or popover (expanded) and taps [row],
/// which opens the menu of its field.
Future<void> _openRow(WidgetTester tester, BookFilterRow row) async {
  await tester.tap(_filterButton);
  await tester.pumpAndSettle();
  await tester.ensureVisible(_row(row));
  await tester.pumpAndSettle();
  await tester.tap(_row(row));
  await tester.pumpAndSettle();
}

/// Closes the filter sheet when it is still open (compact).
Future<void> _closeSheet(WidgetTester tester) async {
  final done = find.byKey(const ValueKey('book-filter-sheet-done'));
  if (done.evaluate().isEmpty) return;
  await tester.tap(done);
  await tester.pumpAndSettle();
}

final Finder _results = find.byKey(const ValueKey('book-results'));

/// The text in the search field.
String _searchText(WidgetTester tester) =>
    tester.widget<TextField>(_search).controller!.text;

/// [minor] VND as shown with [tone].
String _money(int minor, AmountTone tone) =>
    formatSignedMoney(Money(minor, 'VND'), tone, AppLanguage.vi);

/// The search and filters of the book in the app under test.
BookFilterNotifier _filter(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(BookBody)))
        .read(bookFilterProvider.notifier);

/// The search and filters of the book as they are now.
BookFilter _filterState(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(BookBody)))
        .read(bookFilterProvider);

/// Types [text] in the search field and lets the frames settle.
Future<void> _type(WidgetTester tester, String text) async {
  await _openSearch(tester);
  await tester.enterText(_search, text);
  await tester.pumpAndSettle();
}

/// Scrolls the chip of [field] into view sideways, keeping the list where it
/// is when the chip already shows.
Future<void> _reveal(WidgetTester tester, BookFilterField field) async {
  await Scrollable.ensureVisible(
    tester.element(_chip(field)),
    alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
  );
  await tester.pumpAndSettle();
}

/// The row of the filter sheet that sets [field].
BookFilterRow _rowOf(BookFilterField field) => switch (field) {
  BookFilterField.kinds => BookFilterRow.kinds,
  BookFilterField.categories => BookFilterRow.categories,
  BookFilterField.accounts => BookFilterRow.accounts,
  BookFilterField.creators => BookFilterRow.creators,
  BookFilterField.tags => BookFilterRow.tags,
  BookFilterField.events => BookFilterRow.events,
  BookFilterField.days => BookFilterRow.days,
};

/// Opens the filter button, the row of [field], taps the options
/// [keyNames], then "Xong" of the menu and of the sheet.
Future<void> _choose(
  WidgetTester tester,
  BookFilterField field,
  List<String> keyNames, {
  BookFilterRow? row,
}) async {
  await _openRow(tester, row ?? _rowOf(field));
  for (final name in keyNames) {
    final option = find.byKey(ValueKey('book-filter-option-$name'));
    await tester.ensureVisible(option);
    await tester.pumpAndSettle();
    await tester.tap(option);
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(const ValueKey('book-filter-done')));
  await tester.pumpAndSettle();
  await _closeSheet(tester);
}

/// The rows built in the day list.
Finder _anyRow(String id) => bookRow(id);

/// The debit card linked to "Techcombank".
const String _cardId = 'acc-card';

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  testWidgets(
    'Ngày: no search field and no chip until used; the buttons 🔍 and '
    '"Bộ lọc" read by name; the strip is the Period one',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpBook(tester);

      expect(_search, findsNothing);
      expect(find.byType(BookFilterChips), findsNothing);
      expect(find.byKey(const ValueKey('book-filter-badge')), findsNothing);
      expect(find.bySemanticsLabel(vi.bookSearchOpen), findsOneWidget);
      expect(find.bySemanticsLabel(vi.bookFilterButton), findsOneWidget);
      expect(_results, findsNothing);
      expect(find.byType(SummaryStrip), findsOneWidget);

      await tester.tap(_searchButton);
      await tester.pumpAndSettle();
      expect(_search, findsOneWidget);
      expect(find.text(vi.bookSearchLabel), findsOneWidget);
      // The field is focused and has "Đóng tìm" after it.
      expect(hasFocusIn(_search), isTrue);
      expect(find.byKey(const ValueKey('book-search-close')), findsOneWidget);
      semantics.dispose();
    },
  );

  testWidgets(
    'a chip for each condition that is on, in order, each with its '
    '✕; the badge counts them, not the search words; no Tài khoản riêng chip',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpBook(tester);
      _filter(tester)
        ..setQuery('cho')
        ..setAccounts({bookBankId}, const {})
        ..setCategories({bookFoodId})
        ..setCreators({'uid-lan'})
        ..setKinds({TransactionKind.expense})
        ..setDays(
          DayRange(CalendarDay(2026, 11, 10), CalendarDay(2026, 11, 28)),
        );
      await tester.pumpAndSettle();

      var left = double.negativeInfinity;
      for (final field in [
        BookFilterField.accounts,
        BookFilterField.categories,
        BookFilterField.creators,
        BookFilterField.kinds,
        BookFilterField.days,
      ]) {
        expect(_clear(field), findsOneWidget, reason: field.name);
        final x = tester.getTopLeft(_chip(field)).dx;
        expect(x, greaterThan(left), reason: field.name);
        left = x;
      }
      // No chip for the tags, which keep everything.
      expect(_chip(BookFilterField.tags), findsNothing);
      expect(find.byType(BookFilterChips), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(BookFilterChips),
          matching: find.textContaining('Quỹ'),
        ),
        findsNothing,
      );
      // At least 48 tall to touch.
      expect(
        tester.getSize(_chip(BookFilterField.categories)).height,
        greaterThanOrEqualTo(48),
      );
      // Five conditions, the words of the search not counted.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('book-filter-badge')),
          matching: find.text('5'),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Bộ lọc, đang lọc 5 điều kiện'),
        findsOneWidget,
      );
      semantics.dispose();
    },
  );

  testWidgets('typing " cho " keeps the note "Chợ": "1 Giao dịch khớp" with '
      'the totals of the result, and only its row', (tester) async {
    await pumpBook(tester, size: tallCompactSize);

    await _type(tester, ' cho ');

    expect(_results, findsOneWidget);
    expect(
      find.descendant(of: _results, matching: find.text('1 Giao dịch khớp')),
      findsOneWidget,
    );
    final card = tester.widget<SummaryStrip>(_results);
    expect(card.matchCount, 1);
    expect(card.income, 0);
    expect(card.expense, 392000);
    expect(
      find.descendant(of: _results, matching: find.text(vi.bookRemaining)),
      findsOneWidget,
    );
    expect(_anyRow('tx-chi'), findsOneWidget);
    expect(_anyRow('tx-ck'), findsNothing);
    expect(_anyRow('tx-thu'), findsNothing);
    expect(find.byKey(const ValueKey('book-search-clear')), findsOneWidget);

    // The clear button empties the search: the book as before.
    await tester.tap(find.byKey(const ValueKey('book-search-clear')));
    await tester.pumpAndSettle();
    expect(_results, findsNothing);
    expect(_searchText(tester), '');
    expect(_anyRow('tx-thu'), findsOneWidget);
  });

  testWidgets('"Techcombank" from the sheet: the transfer with its fee and '
      'the income; the chip shows a check, the name and its own ✕', (
    tester,
  ) async {
    await pumpBook(tester, size: tallCompactSize);

    await _choose(tester, BookFilterField.accounts, [bookBankId]);

    expect(
      find.descendant(
        of: _chip(BookFilterField.accounts),
        matching: find.text('Tài khoản tiền: Techcombank'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _chip(BookFilterField.accounts),
        matching: find.byIcon(Symbols.check_rounded),
      ),
      findsOneWidget,
    );
    expect(_clear(BookFilterField.accounts), findsOneWidget);
    expect(_anyRow('tx-ck'), findsOneWidget);
    expect(_anyRow('tx-thu'), findsOneWidget);
    expect(_anyRow('tx-chi'), findsNothing);
    final card = tester.widget<SummaryStrip>(_results);
    expect(card.matchCount, 2);
    expect(card.income, 5000000);
    expect(card.expense, 3300);

    // "Loại" Thu as well: only the income of Techcombank (and between the
    // chips).
    await _choose(tester, BookFilterField.kinds, ['kind-income']);
    expect(
      find.descendant(
        of: _chip(BookFilterField.kinds),
        matching: find.text('Loại: Thu'),
      ),
      findsOneWidget,
    );
    expect(_anyRow('tx-thu'), findsOneWidget);
    expect(_anyRow('tx-ck'), findsNothing);
    expect(tester.widget<SummaryStrip>(_results).matchCount, 1);
  });

  testWidgets('the menu keeps its choices until "Xong"; Escape closes it, '
      'changes nothing and gives the focus back to the chip', (tester) async {
    await pumpBook(tester);
    _filter(tester).setKinds({TransactionKind.income});
    await tester.pumpAndSettle();
    final chip = _chip(BookFilterField.kinds);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    final income = find.byKey(const ValueKey('book-filter-option-kind-income'));
    final expense = find.byKey(
      const ValueKey('book-filter-option-kind-expense'),
    );
    expect(income, findsOneWidget);
    expect(expense, findsOneWidget);
    expect(
      find.byKey(const ValueKey('book-filter-option-kind-transfer')),
      findsOneWidget,
    );
    final semantics = tester.ensureSemantics();
    expect(tester.getSemantics(income), isSemantics(isSelected: true));
    await tester.tap(expense);
    await tester.pumpAndSettle();
    expect(tester.getSemantics(expense), isSemantics(isSelected: true));
    semantics.dispose();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byType(BookFilterSheet), findsNothing);
    expect(
      find.descendant(of: chip, matching: find.text('Loại: Thu')),
      findsOneWidget,
    );
    expect(hasFocusIn(chip), isTrue);
  });

  testWidgets(
    'the filter button opens the sheet "Bộ lọc": seven rows in the '
    'order of FR-25, each "name · what it keeps"; a choice applies at once, '
    '"Xoá bộ lọc" clears the conditions but not the words, "Xong" closes it',
    (tester) async {
      await pumpBook(tester, size: tallCompactSize);
      await _type(tester, 'cho');

      await tester.tap(_filterButton);
      await tester.pumpAndSettle();

      final rows = [
        (BookFilterRow.kinds, 'Loại'),
        (BookFilterRow.categories, 'Danh mục'),
        (BookFilterRow.accounts, 'Tài khoản tiền'),
        (BookFilterRow.funds, 'Quỹ'),
        (BookFilterRow.creators, 'Người tạo'),
        (BookFilterRow.tags, 'Tag'),
        (BookFilterRow.events, 'Đám tiệc'),
        (BookFilterRow.days, 'Khoảng thời gian'),
      ];
      var top = double.negativeInfinity;
      for (final (row, name) in rows) {
        expect(
          find.descendant(of: _row(row), matching: find.text(name)),
          findsOneWidget,
          reason: name,
        );
        final y = tester.getTopLeft(_row(row)).dy;
        expect(y, greaterThan(top), reason: name);
        top = y;
      }
      expect(
        find.descendant(
          of: _row(BookFilterRow.kinds),
          matching: find.text('Tất cả'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _row(BookFilterRow.creators),
          matching: find.text('Mọi người'),
        ),
        findsOneWidget,
      );

      // "Loại": the menu opens over the sheet; the choice applies at once.
      await tester.tap(_row(BookFilterRow.kinds));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('book-filter-option-kind-expense')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('book-filter-done')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: _row(BookFilterRow.kinds),
          matching: find.text('Chi'),
        ),
        findsOneWidget,
      );
      expect(_results, findsOneWidget);
      expect(_filterState(tester).kinds, {TransactionKind.expense});

      await tester.tap(find.byKey(const ValueKey('book-filter-sheet-clear')));
      await tester.pumpAndSettle();
      expect(_filterState(tester).kinds, isEmpty);
      expect(_filterState(tester).query, 'cho');

      await tester.tap(find.byKey(const ValueKey('book-filter-sheet-done')));
      await tester.pumpAndSettle();
      expect(find.byType(BookFilterListSheet), findsNothing);
      expect(hasFocusIn(_filterButton), isTrue);
    },
  );

  group('the event filter (Story 15.3)', () {
    final linked = (bookExpense as Expense).copyWith(eventId: 'ev-wedding');
    TestLedger ledgerWithEvents() => TestLedger(
      LedgerSnapshot(
        accounts: bookAccounts,
        categories: bookCategories,
        events: [
          event('ev-wedding', name: 'Cưới Hà'),
          event('ev-house', name: 'Tân gia'),
          event('ev-dead', name: 'Đã xoá', deletedAt: DateTime.utc(2026, 11)),
        ],
        transactions: [linked, bookIncome, bookTransfer, bookFee],
      ),
    );

    testWidgets('the sheet lists the live events; the choice keeps only the '
        'transactions of that event, with a chip', (tester) async {
      await pumpBook(tester, size: tallCompactSize, ledger: ledgerWithEvents());
      expect(_anyRow(bookIncome.id), findsOneWidget);

      await _openRow(tester, BookFilterRow.events);
      expect(
        find.byKey(const ValueKey('book-filter-option-event-ev-wedding')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('book-filter-option-event-ev-house')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('book-filter-option-event-ev-dead')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey('book-filter-option-event-ev-wedding')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('book-filter-done')));
      await tester.pumpAndSettle();
      await _closeSheet(tester);

      expect(_filterState(tester).eventIds, {'ev-wedding'});
      expect(find.text('Đám tiệc: Cưới Hà'), findsOneWidget);
      expect(_anyRow(linked.id), findsOneWidget);
      expect(_anyRow(bookIncome.id), findsNothing);

      // The ✕ of the chip drops the condition.
      await tester.tap(_clear(BookFilterField.events));
      await tester.pumpAndSettle();
      expect(_chip(BookFilterField.events), findsNothing);
      expect(_anyRow(bookIncome.id), findsOneWidget);
    });

    testWidgets('"and" with another chip; "Tổng của kết quả" follows both', (
      tester,
    ) async {
      await pumpBook(tester, size: tallCompactSize, ledger: ledgerWithEvents());
      _filter(tester)
        ..setEventIds({'ev-wedding'})
        ..setKinds({TransactionKind.income});
      await tester.pumpAndSettle();

      expect(_anyRow(linked.id), findsNothing);
      expect(_anyRow(bookIncome.id), findsNothing);
      expect(find.byKey(const ValueKey('book-no-match')), findsOneWidget);

      _filter(tester).setKinds({TransactionKind.expense});
      await tester.pumpAndSettle();
      expect(_anyRow(linked.id), findsOneWidget);
      final card = tester.widget<SummaryStrip>(_results);
      expect(card.matchCount, 1);
    });

    testWidgets('a deleted event that is chosen still reads "(đã xoá)"', (
      tester,
    ) async {
      await pumpBook(tester, size: tallCompactSize, ledger: ledgerWithEvents());
      _filter(tester).setEventIds({'ev-dead'});
      await tester.pumpAndSettle();

      expect(find.text('Đám tiệc: Đã xoá (đã xoá)'), findsOneWidget);
    });

    testWidgets('a household without events says so in the sheet', (
      tester,
    ) async {
      await pumpBook(tester, size: tallCompactSize);
      await _openRow(tester, BookFilterRow.events);

      expect(find.byKey(const ValueKey('book-filter-empty')), findsOneWidget);
      expect(find.text('Chưa có Đám tiệc nào.'), findsOneWidget);
    });
  });

  testWidgets('"Quỹ" and "Tài khoản tiền" are two views of one condition: a '
      'choice in one keeps what the other holds, one chip says all of it', (
    tester,
  ) async {
    await pumpBook(
      tester,
      size: tallCompactSize,
      ledger: TestLedger(
        bookLedger(
          [bookExpense, bookIncome, bookTransfer, bookFee],
          [account('acc-fund', name: 'Quỹ chung', type: AccountType.fund)],
        ),
      ),
    );
    await _choose(tester, BookFilterField.accounts, [bookBankId]);
    expect(_filterState(tester).accountIds, {bookBankId});

    await _choose(tester, BookFilterField.accounts, [
      'type-fund',
    ], row: BookFilterRow.funds);

    final filter = _filterState(tester);
    expect(filter.accountIds, {bookBankId});
    expect(filter.accountTypes, {AccountType.fund});
    expect(find.text('Tài khoản tiền: Mọi Quỹ +1'), findsOneWidget);
    // The badge counts the one condition once.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('book-filter-badge')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('"Đóng tìm" and Back close the search field and drop its words', (
    tester,
  ) async {
    await pumpBook(tester);
    await _type(tester, 'cho');
    expect(_results, findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('book-search-close')));
    await tester.pumpAndSettle();
    expect(_search, findsNothing);
    expect(_filterState(tester).query, '');
    expect(_results, findsNothing);
    expect(hasFocusIn(_searchButton), isTrue);

    // Back closes it too, before it leaves the book.
    await _type(tester, 'cho');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_search, findsNothing);
    expect(_filterState(tester).query, '');
    expect(find.byType(BookBody), findsOneWidget);
  });

  testWidgets('each active chip has its own ✕, read "Xoá bộ lọc <name>", '
      'which clears that chip only', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBook(tester);
    _filter(tester)
      ..setCategories({bookFoodId})
      ..setKinds({TransactionKind.expense});
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: _chip(BookFilterField.categories),
        matching: find.text('Danh mục: Ăn uống'),
      ),
      findsOneWidget,
    );
    // The parent holds its subcategory: the expense of "Đi chợ".
    expect(_anyRow('tx-chi'), findsOneWidget);
    expect(find.bySemanticsLabel('Xoá bộ lọc Danh mục'), findsOneWidget);
    expect(find.bySemanticsLabel('Xoá bộ lọc Loại'), findsOneWidget);
    expect(
      tester.getSize(_clear(BookFilterField.categories)).width,
      greaterThanOrEqualTo(48),
    );

    await Scrollable.ensureVisible(
      tester.element(_clear(BookFilterField.categories)),
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    await tester.pumpAndSettle();
    await tester.tap(_clear(BookFilterField.categories));
    await tester.pumpAndSettle();
    expect(_clear(BookFilterField.categories), findsNothing);
    // A field that keeps everything has no chip.
    expect(_chip(BookFilterField.categories), findsNothing);
    expect(_clear(BookFilterField.kinds), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('no match: the card at 0, "Không có Giao dịch khớp." and "Xoá '
      'bộ lọc", which clears the search and every chip', (tester) async {
    await pumpBook(tester);
    _filter(tester).setKinds({TransactionKind.income});
    await tester.pumpAndSettle();
    await _type(tester, 'xyz');

    expect(find.byKey(const ValueKey('book-no-match')), findsOneWidget);
    expect(find.text(vi.bookNoMatchTitle), findsOneWidget);
    final card = tester.widget<SummaryStrip>(_results);
    expect(card.matchCount, 0);
    expect(card.income, 0);
    expect(card.expense, 0);
    expect(find.text('0 Giao dịch khớp'), findsOneWidget);

    final clearAll = find.byKey(const ValueKey('book-filter-clear-all'));
    await tester.ensureVisible(clearAll);
    await tester.pumpAndSettle();
    await tester.tap(clearAll);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('book-no-match')), findsNothing);
    expect(_results, findsNothing);
    expect(_searchText(tester), '');
    expect(_clear(BookFilterField.kinds), findsNothing);
    expect(_anyRow('tx-chi'), findsOneWidget);
  });

  testWidgets('a range without transactions, searched: the no-match state, '
      'not the empty period', (tester) async {
    await pumpBook(tester, ledger: TestLedger(bookLedger(const [])));
    expect(find.byType(BookEmptyPeriod), findsOneWidget);

    await _type(tester, 'xyz');

    expect(find.byType(BookEmptyPeriod), findsNothing);
    expect(find.byKey(const ValueKey('book-no-match')), findsOneWidget);
    expect(tester.widget<SummaryStrip>(_results).matchCount, 0);

    await resizeView(tester, expandedSize);

    expect(find.byType(BookEmptyPeriod), findsNothing);
    expect(find.byKey(const ValueKey('book-no-match')), findsOneWidget);
    expect(_results, findsOneWidget);
  });

  testWidgets('another view is not filtered and has no search; back on '
      '"Ngày" the filter is still there', (tester) async {
    await pumpBook(tester);
    await _type(tester, 'cho');
    expect(_results, findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('book-view-calendar')));
    await tester.pumpAndSettle();
    expect(_search, findsNothing);
    expect(find.byType(BookFilterChips), findsNothing);
    expect(_results, findsNothing);
    // The calendar's card is the range's, not the results'.
    expect(
      tester.widget<SummaryStrip>(find.byType(SummaryStrip)).income,
      5000000,
    );

    await tester.tap(find.byKey(const ValueKey('book-view-day')));
    await tester.pumpAndSettle();
    expect(_searchText(tester), 'cho');
    expect(_results, findsOneWidget);
    expect(_anyRow('tx-thu'), findsNothing);
  });

  testWidgets('compact to expanded: S14 keeps the search and the chips, and '
      'its table shows only the results', (tester) async {
    await pumpBook(tester);
    await _type(tester, 'cho');
    _filter(tester).setKinds({TransactionKind.expense});
    await tester.pumpAndSettle();

    await resizeView(tester, expandedSize);

    expect(find.byType(BookTable), findsOneWidget);
    expect(_searchText(tester), 'cho');
    expect(
      find.descendant(
        of: _chip(BookFilterField.kinds),
        matching: find.text('Loại: Chi'),
      ),
      findsOneWidget,
    );
    expect(find.text('Đi chợ · Ăn uống'), findsOneWidget);
    expect(find.text('Techcombank → MoMo'), findsNothing);

    await resizeView(tester, compactSize);
    expect(_searchText(tester), 'cho');
    expect(_results, findsOneWidget);
  });

  testWidgets('going to Home clears the search and the filters; the book '
      'opens again unfiltered', (tester) async {
    await pumpBook(tester);
    await _type(tester, 'cho');
    _filter(tester).setKinds({TransactionKind.expense});
    await tester.pumpAndSettle();
    final nav = find.byType(AppBottomNav);

    await tester.tap(find.descendant(of: nav, matching: find.text(vi.navHome)));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: nav, matching: find.text(vi.navBook)));
    await tester.pumpAndSettle();

    expect(_searchText(tester), '');
    expect(_filterState(tester), BookFilter());
    expect(_clear(BookFilterField.kinds), findsNothing);
    expect(_results, findsNothing);
  });

  testWidgets('"N Giao dịch khớp" is announced once the results stay the '
      'same for a while, and never without a filter', (tester) async {
    await pumpBook(tester);
    await _openSearch(tester);
    tester.takeAnnouncements();

    await tester.enterText(_search, 'c');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // Another letter restarts the wait.
    await tester.enterText(_search, 'cho');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeAnnouncements(), isEmpty);
    await tester.pump(bookMatchAnnounceDelay);
    expect(tester.takeAnnouncements(), [
      isAccessibilityAnnouncement('1 Giao dịch khớp'),
    ]);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeAnnouncements(), isEmpty);

    await tester.enterText(_search, '');
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeAnnouncements(), isEmpty);
  });

  testWidgets('"Khoảng thời gian": some days of the period, then › to the '
      'next period: the chip says "Cả Kỳ" again', (tester) async {
    await pumpBook(tester);
    _filter(
      tester,
    ).setDays(DayRange(CalendarDay(2026, 11, 10), CalendarDay(2026, 11, 15)));
    await tester.pumpAndSettle();
    expect(find.text('Khoảng thời gian: 10/11 – 15/11/2026'), findsOneWidget);
    // Nothing on those days.
    expect(find.byKey(const ValueKey('book-no-match')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('book-period-next')));
    await tester.pumpAndSettle();
    // The days are not in this period: no chip, no ✕.
    expect(_chip(BookFilterField.days), findsNothing);
    expect(_clear(BookFilterField.days), findsNothing);

    // The menu: "Cả Kỳ" checked and "Chọn ngày…".
    await _openRow(tester, BookFilterRow.days);
    expect(find.byKey(const ValueKey('book-filter-whole')), findsOneWidget);
    expect(find.byKey(const ValueKey('book-filter-pick-days')), findsOneWidget);
  });

  testWidgets('a viewer searches and filters too', (tester) async {
    await pumpBook(tester, role: HouseholdRole.viewer);
    await _choose(tester, BookFilterField.creators, ['uid-lan']);

    expect(find.text('Người tạo: Lan'), findsOneWidget);
    expect(_anyRow('tx-chi'), findsOneWidget);
    expect(_anyRow('tx-thu'), findsNothing);
    expect(tester.widget<SummaryStrip>(_results).matchCount, 1);
  });

  group('S14', () {
    testWidgets('filtered: the strip "Tổng của kết quả" above the table, none '
        'at its foot, the fee of the transfer an expense row of its own; no '
        'account card when the chip is not one account', (tester) async {
      await pumpBook(tester, size: tallExpandedSize);
      _filter(tester)
          .setKinds({TransactionKind.expense, TransactionKind.income});
      await tester.pumpAndSettle();

      final strip = find.byKey(const ValueKey('book-results'));
      expect(strip, findsOneWidget);
      expect(
        find.descendant(of: strip, matching: find.text('3 Giao dịch khớp')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: strip,
          matching: find.text(_money(5000000, AmountTone.income)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: strip,
          matching: find.text(_money(395300, AmountTone.expense)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: strip,
          matching: find.text(_money(4604700, AmountTone.neutral)),
        ),
        findsOneWidget,
      );
      // The scope note beside it.
      expect(find.text(vi.scopeNoteLine), findsOneWidget);
      // Above the heading row of the table; nothing under the rows.
      expect(
        tester.getBottomLeft(strip).dy,
        lessThan(
          tester
              .getTopLeft(find.byKey(const ValueKey('book-table-heading')))
              .dy,
        ),
      );
      expect(find.byKey(const ValueKey('book-table-results')), findsNothing);
      expect(find.byType(SummaryStrip), findsOneWidget);
      expect(find.byKey(const ValueKey('book-account-card')), findsNothing);
      expect(find.text('Techcombank → MoMo · Chuyển khoản'), findsNothing);
    });

    testWidgets('one account: the account card, its balances from the '
        'ledger and the closing equation', (tester) async {
      final older = income(
        'older',
        amount: vnd(10000000),
        categoryId: bookSalaryId,
        account: owned(bookBankId),
        occurredOn: CalendarDay(2026, 10, 20),
        occurredAt: localAt(CalendarDay(2026, 10, 20), 9),
      );
      final snapshot = bookLedger([
        bookExpense,
        bookIncome,
        bookTransfer,
        bookFee,
        older,
      ]);
      final semantics = tester.ensureSemantics();
      await pumpBook(
        tester,
        size: tallExpandedSize,
        ledger: TestLedger(snapshot),
      );
      await _choose(tester, BookFilterField.accounts, [bookBankId]);

      final card = find.byKey(const ValueKey('book-account-card'));
      expect(card, findsOneWidget);
      // The strip of the results stays with the range, over the card.
      expect(_results, findsOneWidget);
      expect(
        find.descendant(
          of: card,
          matching: find.text('Techcombank · 01/11/2026 – 30/11/2026'),
        ),
        findsOneWidget,
      );
      final bank = snapshot.account(bookBankId)!;
      final opening = accountBalanceAt(
        snapshot,
        bank,
        day: CalendarDay(2026, 10, 31),
      )!;
      final closing = accountBalanceAt(
        snapshot,
        bank,
        day: CalendarDay(2026, 11, 30),
      )!;
      expect(opening, 10000000);
      expect(closing, opening + 5000000 - 3300 + 0 - 2000000);
      Finder inTile(String key, String text) => find.descendant(
        of: find.byKey(ValueKey('book-account-$key')),
        matching: find.text(text),
      );
      expect(
        inTile('opening', _money(opening, AmountTone.neutral)),
        findsOneWidget,
      );
      expect(inTile('opening', '01/11/2026'), findsOneWidget);
      expect(
        inTile('income', _money(5000000, AmountTone.income)),
        findsOneWidget,
      );
      expect(inTile('income', '1 Giao dịch'), findsOneWidget);
      expect(
        inTile('expense', _money(3300, AmountTone.expense)),
        findsOneWidget,
      );
      expect(
        inTile('expense', '0 Giao dịch + 1 phí chuyển khoản'),
        findsOneWidget,
      );
      expect(inTile('transfer-in', '0 Chuyển khoản'), findsOneWidget);
      expect(
        inTile('transfer-out', _money(2000000, AmountTone.transfer)),
        findsOneWidget,
      );
      expect(inTile('transfer-out', '1 Chuyển khoản'), findsOneWidget);
      expect(
        inTile('closing', _money(closing, AmountTone.neutral)),
        findsOneWidget,
      );
      expect(inTile('closing', '30/11/2026'), findsOneWidget);
      expect(find.text(vi.bookAccountFormula), findsOneWidget);
      // Each tile is one item.
      expect(
        find.bySemanticsLabel(
          'Số dư đầu: '
          '${spokenMoney(vi, AppLanguage.vi, Money(opening, 'VND'))}, '
          '01/11/2026',
        ),
        findsOneWidget,
      );
      // The table: the transfer (with its fee) and the income.
      expect(find.text('Techcombank → MoMo · Chuyển khoản'), findsOneWidget);
      expect(find.text('Đi chợ · Ăn uống'), findsNothing);
      semantics.dispose();
    });

    testWidgets('a debit card: its balances show "—"', (tester) async {
      final card = account(
        _cardId,
        name: 'Thẻ Techcombank',
        type: AccountType.debitCard,
        linkedAccountId: bookBankId,
      );
      final spend = expense(
        'card-spend',
        amount: vnd(150000),
        categoryId: bookFoodId,
        account: owned(_cardId),
        occurredOn: bookToday,
        occurredAt: localAt(bookToday, 12),
      );
      await pumpBook(
        tester,
        size: tallExpandedSize,
        ledger: TestLedger(
          bookLedger([bookExpense, bookIncome, spend], [card]),
        ),
      );
      await _choose(tester, BookFilterField.accounts, [_cardId]);

      for (final key in ['opening', 'closing']) {
        expect(
          find.descendant(
            of: find.byKey(ValueKey('book-account-$key')),
            matching: find.text('—'),
          ),
          findsOneWidget,
          reason: key,
        );
      }
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('book-account-expense')),
          matching: find.text(_money(150000, AmountTone.expense)),
        ),
        findsOneWidget,
      );
    });

    testWidgets('no match: the strip at 0 and the empty state instead of '
        'the table', (tester) async {
      await pumpBook(tester, size: expandedSize);
      await _type(tester, 'xyz');

      expect(find.byKey(const ValueKey('book-no-match')), findsOneWidget);
      final strip = _results;
      expect(
        find.descendant(of: strip, matching: find.text('0 Giao dịch khớp')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: strip,
          matching: find.text(_money(0, AmountTone.income)),
        ),
        findsNWidgets(3),
      );
      expect(find.byKey(const ValueKey('book-table-heading')), findsNothing);
    });
  });

  testWidgets('200% text at 360 px: the chips scroll sideways, their text '
      'whole, nothing overflows', (tester) async {
    await pumpBook(tester, textScale: 2);
    _filter(tester)
      ..setAccounts({bookBankId, bookMomoId}, {AccountType.fund})
      ..setCategories({bookFoodId})
      ..setKinds({TransactionKind.expense, TransactionKind.income})
      ..setCreators({'uid-lan', 'test-uid'})
      ..setDays(DayRange(CalendarDay(2026, 11, 10), CalendarDay(2026, 11, 28)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final row = find.byKey(const ValueKey('book-filter-chips'));
    expect(row, findsOneWidget);
    for (final field in BookFilterField.values) {
      if (field == BookFilterField.tags || field == BookFilterField.events) {
        continue;
      }
      await _reveal(tester, field);
      expect(tester.takeException(), isNull, reason: field.name);
    }
    expect(find.text('Tài khoản tiền: Mọi Quỹ +2'), findsOneWidget);
    await _type(tester, 'xyz');
    expect(tester.takeException(), isNull);
    // Below the tall header: built once scrolled to.
    await scrollBookTo(tester, find.byKey(const ValueKey('book-no-match')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('English: the labels, the ✕ and the count', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBook(tester, locale: const Locale('en'));

    expect(find.bySemanticsLabel(en.bookSearchOpen), findsOneWidget);
    expect(find.bySemanticsLabel('Filters'), findsOneWidget);
    await tester.tap(_filterButton);
    await tester.pumpAndSettle();
    for (final label in [
      'Type',
      'Category',
      'Money account',
      'Fund',
      'Created by',
      'Tag',
      'Event',
      'Date range',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('Everyone'), findsOneWidget);
    expect(find.text('Whole Period'), findsOneWidget);
    await _closeSheet(tester);

    _filter(tester).setCategories({bookFoodId});
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Clear Category filter'), findsOneWidget);
    expect(find.bySemanticsLabel('Filters, 1 condition on'), findsOneWidget);
    await _type(tester, 'cho');
    expect(find.text('1 transaction matches'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('another household opens: no search and no filter', (
    tester,
  ) async {
    final households = FakeHouseholdRepository.owner(testHousehold());
    await pumpBook(tester, households: households);
    await _type(tester, 'cho');
    _filter(tester).setKinds({TransactionKind.expense});
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(BookBody)),
    );

    households.emit([testHousehold(id: testInviteHouseholdId)]);
    await tester.pumpAndSettle();

    expect(container.read(bookFilterProvider), BookFilter());
    expect(_results, findsNothing);
  });

  testWidgets('expanded: a sidebar destination that is not a tab root '
      'clears the filter; the book opens again unfiltered', (tester) async {
    await pumpBook(tester, size: tallExpandedSize);
    await _type(tester, 'cho');
    _filter(tester).setKinds({TransactionKind.expense});
    await tester.pumpAndSettle();
    final sidebar = find.byType(AppSidebarNav);
    expect(AppDestination.householdHub.isTabRoot, isFalse);

    await tester.tap(
      find.descendant(
        of: sidebar,
        matching: find.text(AppDestination.householdHub.label(vi)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BookBody), findsNothing);
    await tester.tap(
      find.descendant(
        of: sidebar,
        matching: find.text(AppDestination.book.label(vi)),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      ProviderScope.containerOf(tester.element(find.byType(BookBody)))
          .read(bookFilterProvider),
      BookFilter(),
    );
    expect(_searchText(tester), '');
    expect(_results, findsNothing);
  });

  group('S14 account card', () {
    final card = find.byKey(const ValueKey('book-account-card'));

    /// The texts of the tiles of the account card, by tile.
    Map<String, List<String>> tiles(WidgetTester tester) => {
      for (final key in [
        'opening',
        'income',
        'expense',
        'transfer-in',
        'transfer-out',
        'closing',
      ])
        key: [
          for (final text in tester.widgetList<Text>(
            find.descendant(
              of: find.byKey(ValueKey('book-account-$key')),
              matching: find.byType(Text),
            ),
          ))
            text.data ?? '',
        ],
    };

    testWidgets('two accounts, or an account and a type: no card', (
      tester,
    ) async {
      await pumpBook(tester, size: tallExpandedSize);

      _filter(tester).setAccounts({bookBankId, bookMomoId}, const {});
      await tester.pumpAndSettle();
      expect(card, findsNothing);
      expect(tester.takeException(), isNull);

      _filter(tester).setAccounts({bookBankId}, {AccountType.fund});
      await tester.pumpAndSettle();
      expect(card, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('one account and "Loại: Thu": the tiles stay those of the '
        'account over the range', (tester) async {
      await pumpBook(tester, size: tallExpandedSize);
      _filter(tester).setAccounts({bookBankId}, const {});
      await tester.pumpAndSettle();
      expect(card, findsOneWidget);
      final before = tiles(tester);

      _filter(tester).setKinds({TransactionKind.income});
      await tester.pumpAndSettle();

      expect(card, findsOneWidget);
      expect(tiles(tester), before);
      // The strip is that of the results.
      expect(tester.widget<SummaryStrip>(_results).matchCount, 1);
      expect(find.text('Techcombank → MoMo · Chuyển khoản'), findsNothing);
      expect(find.text('Lương'), findsOneWidget);
    });

    testWidgets('one account and some days: the title and the caption say '
        'those days', (tester) async {
      await pumpBook(tester, size: tallExpandedSize);
      _filter(tester)
        ..setAccounts({bookBankId}, const {})
        ..setDays(
          DayRange(CalendarDay(2026, 11, 20), CalendarDay(2026, 11, 24)),
        );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: card,
          matching: find.text('Techcombank · 20/11/2026 – 24/11/2026'),
        ),
        findsOneWidget,
      );
      // The table caption is read, not shown.
      final semantics = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.byKey(const ValueKey('book-table-caption'))),
        isSemantics(
          label: 'Giao dịch · 20/11/2026 – 24/11/2026 · mới nhất trước',
        ),
      );
      semantics.dispose();
    });
  });

  testWidgets('"Khoảng thời gian": days picked in the date range picker, a '
      'cancelled picker keeps them, "Cả Kỳ" clears them', (tester) async {
    await pumpBook(tester, size: tallCompactSize);
    String chip() => tester
        .widget<Text>(
          find.descendant(
            of: _chip(BookFilterField.days),
            matching: find.byType(Text),
          ),
        )
        .data!;
    Future<void> openSheet() async {
      if (_chip(BookFilterField.days).evaluate().isEmpty) {
        await _openRow(tester, BookFilterRow.days);
        return;
      }
      await _reveal(tester, BookFilterField.days);
      await tester.tap(_chip(BookFilterField.days));
      await tester.pumpAndSettle();
    }

    final picker = find.byType(DateRangePickerDialog);
    await openSheet();
    await tester.tap(find.byKey(const ValueKey('book-filter-pick-days')));
    await tester.pumpAndSettle();
    expect(picker, findsOneWidget);
    final material = MaterialLocalizations.of(tester.element(picker));
    await tester.tap(
      find.descendant(of: picker, matching: find.byIcon(Icons.edit_outlined)),
    );
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: picker,
      matching: find.byType(TextField),
    );
    await tester.enterText(
      fields.at(0),
      material.formatCompactDate(DateTime(2026, 11, 10)),
    );
    await tester.enterText(
      fields.at(1),
      material.formatCompactDate(DateTime(2026, 11, 24)),
    );
    await tester.tap(find.text(material.okButtonLabel));
    await tester.pumpAndSettle();
    expect(chip(), 'Khoảng thời gian: 10/11 – 24/11/2026');
    expect(_clear(BookFilterField.days), findsOneWidget);
    await _closeSheet(tester);

    // The picker again, cancelled: the same days.
    await openSheet();
    await tester.tap(find.byKey(const ValueKey('book-filter-pick-days')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: picker, matching: find.byIcon(Symbols.close_rounded)),
    );
    await tester.pumpAndSettle();
    expect(picker, findsNothing);
    expect(chip(), 'Khoảng thời gian: 10/11 – 24/11/2026');

    // "Cả Kỳ": the days are gone, and so is the chip.
    await openSheet();
    await tester.tap(find.byKey(const ValueKey('book-filter-whole')));
    await tester.pumpAndSettle();
    expect(_chip(BookFilterField.days), findsNothing);
    expect(_clear(BookFilterField.days), findsNothing);
    expect(
      ProviderScope.containerOf(tester.element(find.byType(BookBody)))
          .read(bookFilterProvider)
          .days,
      isNull,
    );
  });

  testWidgets('S13 filtered compact golden: the pinned header with the search '
      'open, the badge and the chips', (tester) async {
    await pumpBook(tester, size: tallCompactSize);
    _filter(tester)
      ..setQuery('cho')
      ..setCategories({bookFoodId})
      ..setKinds({TransactionKind.expense});
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/book_filter_active_compact.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('S14 filtered golden: "Bộ lọc (2)", the chips, the strip over '
      'the table', (tester) async {
    await pumpBook(tester, size: expandedSize);
    _filter(tester)
      ..setQuery('cho')
      ..setCategories({bookFoodId})
      ..setKinds({TransactionKind.expense});
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/book_table_filtered_expanded.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
}
