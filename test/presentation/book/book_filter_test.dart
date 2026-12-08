import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/household/household.dart';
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

/// The chip of [field].
Finder _chip(BookFilterField field) =>
    find.byKey(ValueKey('book-filter-${field.name}'));

/// The ✕ of the chip of [field].
Finder _clear(BookFilterField field) =>
    find.byKey(ValueKey('book-filter-${field.name}-clear'));

final Finder _search = find.byKey(const ValueKey('book-search'));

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

/// Types [text] in the search field and lets the frames settle.
Future<void> _type(WidgetTester tester, String text) async {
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

/// Opens the chip of [field], taps the options [keyNames], then "Xong".
Future<void> _choose(
  WidgetTester tester,
  BookFilterField field,
  List<String> keyNames,
) async {
  await _reveal(tester, field);
  await tester.tap(_chip(field));
  await tester.pumpAndSettle();
  for (final name in keyNames) {
    final option = find.byKey(ValueKey('book-filter-option-$name'));
    await tester.ensureVisible(option);
    await tester.pumpAndSettle();
    await tester.tap(option);
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(const ValueKey('book-filter-done')));
  await tester.pumpAndSettle();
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

  testWidgets('Ngày: the search field with its label, then the six chips in '
      'order, each "<name>: Tất cả" with no ✕; no Quỹ riêng chip', (
    tester,
  ) async {
    await pumpBook(tester);

    expect(_search, findsOneWidget);
    expect(find.text(vi.bookSearchLabel), findsOneWidget);
    final labels = [
      'Tài khoản tiền: Tất cả',
      'Danh mục: Tất cả',
      'Người tạo: Mọi người',
      'Tag: Tất cả',
      'Loại: Tất cả',
      'Khoảng thời gian: Cả Kỳ',
    ];
    var left = double.negativeInfinity;
    for (final (index, field) in BookFilterField.values.indexed) {
      expect(
        find.descendant(of: _chip(field), matching: find.text(labels[index])),
        findsOneWidget,
        reason: field.name,
      );
      expect(_clear(field), findsNothing, reason: field.name);
      final x = tester.getTopLeft(_chip(field)).dx;
      expect(x, greaterThan(left), reason: field.name);
      left = x;
    }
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
    // Not filtered: the Period card as before.
    expect(_results, findsNothing);
    expect(find.byType(SummaryStrip), findsOneWidget);
  });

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

  testWidgets('the sheet keeps its choices until "Xong"; Escape closes it, '
      'changes nothing and gives the focus back to the chip', (tester) async {
    await pumpBook(tester);
    final chip = _chip(BookFilterField.kinds);
    await _reveal(tester, BookFilterField.kinds);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    final income = find.byKey(const ValueKey('book-filter-option-kind-income'));
    expect(income, findsOneWidget);
    expect(
      find.byKey(const ValueKey('book-filter-option-kind-expense')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('book-filter-option-kind-transfer')),
      findsOneWidget,
    );
    final semantics = tester.ensureSemantics();
    await tester.tap(income);
    await tester.pumpAndSettle();
    expect(tester.getSemantics(income), isSemantics(isSelected: true));
    semantics.dispose();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byType(BookFilterSheet), findsNothing);
    expect(
      find.descendant(of: chip, matching: find.text('Loại: Tất cả')),
      findsOneWidget,
    );
    expect(_results, findsNothing);
    expect(hasFocusIn(chip), isTrue);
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
    expect(
      find.descendant(
        of: _chip(BookFilterField.categories),
        matching: find.text('Danh mục: Tất cả'),
      ),
      findsOneWidget,
    );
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
    expect(find.byKey(const ValueKey('book-table-results')), findsOneWidget);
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
    expect(find.text('Ăn uống › Đi chợ'), findsOneWidget);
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
    expect(_clear(BookFilterField.kinds), findsNothing);
    expect(_results, findsNothing);
  });

  testWidgets('"N Giao dịch khớp" is announced once the results stay the '
      'same for a while, and never without a filter', (tester) async {
    await pumpBook(tester);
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
    expect(find.text('Khoảng thời gian: Cả Kỳ'), findsOneWidget);
    expect(_clear(BookFilterField.days), findsNothing);

    // The sheet: "Cả Kỳ" checked and "Chọn ngày…".
    await _reveal(tester, BookFilterField.days);
    await tester.tap(_chip(BookFilterField.days));
    await tester.pumpAndSettle();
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
    testWidgets('filtered: the strip "Tổng của kết quả" at the foot of the '
        'table, the fee of the transfer an expense row of its own; no Period '
        'card when the chip is not one account', (tester) async {
      await pumpBook(tester, size: tallExpandedSize);
      _filter(tester)
          .setKinds({TransactionKind.expense, TransactionKind.income});
      await tester.pumpAndSettle();

      final strip = find.byKey(const ValueKey('book-table-results'));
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
      expect(
        find.descendant(of: strip, matching: find.text(vi.scopeNoteLine)),
        findsOneWidget,
      );
      expect(find.byType(SummaryStrip), findsNothing);
      expect(find.byKey(const ValueKey('book-account-card')), findsNothing);
      expect(find.text('Techcombank → MoMo'), findsNothing);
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
      expect(find.byType(SummaryStrip), findsNothing);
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
      // The table and its strip: the transfer (with its fee) and the
      // income.
      final strip = find.byKey(const ValueKey('book-table-results'));
      expect(
        find.descendant(of: strip, matching: find.text('2 Giao dịch khớp')),
        findsOneWidget,
      );
      expect(find.text('Techcombank → MoMo'), findsOneWidget);
      expect(find.text('Ăn uống › Đi chợ'), findsNothing);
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
      final strip = find.byKey(const ValueKey('book-table-results'));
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

    expect(find.text('Money account: All'), findsOneWidget);
    expect(find.text('Created by: Everyone'), findsOneWidget);
    expect(find.text('Date range: Whole Period'), findsOneWidget);
    expect(find.text(en.bookSearchLabel), findsOneWidget);
    _filter(tester).setCategories({bookFoodId});
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Clear Category filter'), findsOneWidget);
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
    expect(_searchText(tester), '');
    expect(_results, findsNothing);
  });

  testWidgets('expanded: a sidebar destination that is not a tab root '
      'clears the filter; the book opens again unfiltered', (tester) async {
    await pumpBook(tester, size: tallExpandedSize);
    await _type(tester, 'cho');
    _filter(tester).setKinds({TransactionKind.expense});
    await tester.pumpAndSettle();
    final sidebar = find.byType(AppSidebarNav);
    expect(AppDestination.categories.isTabRoot, isFalse);

    await tester.tap(
      find.descendant(
        of: sidebar,
        matching: find.text(AppDestination.categories.label(vi)),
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
    expect(find.byKey(const ValueKey('book-table-results')), findsNothing);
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
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('book-table-results')),
          matching: find.text('1 Giao dịch khớp'),
        ),
        findsOneWidget,
      );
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
      expect(
        find.text('Giao dịch · 20/11/2026 – 24/11/2026 · mới nhất trước'),
        findsOneWidget,
      );
    });
  });

  testWidgets('"Khoảng thời gian": days picked in the date range picker, a '
      'cancelled picker keeps them, "Cả Kỳ" clears them', (tester) async {
    await pumpBook(tester, size: tallCompactSize);
    final chipText = find.descendant(
      of: _chip(BookFilterField.days),
      matching: find.byType(Text),
    );
    String chip() => tester.widget<Text>(chipText).data!;
    Future<void> openSheet() async {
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

    // "Cả Kỳ": the days are gone.
    await openSheet();
    await tester.tap(find.byKey(const ValueKey('book-filter-whole')));
    await tester.pumpAndSettle();
    expect(chip(), 'Khoảng thời gian: Cả Kỳ');
    expect(_clear(BookFilterField.days), findsNothing);
    expect(
      ProviderScope.containerOf(tester.element(find.byType(BookBody)))
          .read(bookFilterProvider)
          .days,
      isNull,
    );
  });
}
