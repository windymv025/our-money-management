import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/period/report_range.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_period_rows.dart';
import 'package:our_money/presentation/book/book_period_selector.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/book/book_table.dart';
import 'package:our_money/presentation/book/book_view_switcher.dart';
import 'package:our_money/presentation/home/period_card.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/shell_harness.dart';

/// The space between an amount and its symbol.
const String _nbsp = ' ';

final CalendarDay _nov10 = CalendarDay(2026, 11, 10);
final CalendarDay _nov18 = CalendarDay(2026, 11, 18);
final CalendarDay _nov20 = CalendarDay(2026, 11, 20);

/// An income of [amount] ₫ "Lương" into "Techcombank" on [day].
Transaction _incomeOn(String id, CalendarDay day, int amount) => income(
  id,
  amount: vnd(amount),
  categoryId: bookSalaryId,
  account: owned(bookBankId),
  occurredOn: day,
  occurredAt: localAt(day, 9),
  createdBy: 'test-uid',
);

/// An expense of [amount] ₫ "Đi chợ" from "Ví" on [day].
Transaction _expenseOn(String id, CalendarDay day, int amount) => expense(
  id,
  amount: vnd(amount),
  categoryId: bookMarketId,
  account: owned(bookWalletId),
  occurredOn: day,
  occurredAt: localAt(day, 12),
  createdBy: 'test-uid',
);

/// The matrix day (24/11), an expense of 10.000 ₫ yesterday and one on
/// 10/11, and in the week 16 – 22/11 an income of 5.000.000 ₫ and an
/// expense of 392.000 ₫; plus [extra].
TestLedger _ledger([List<Transaction> extra = const []]) => TestLedger(
  bookLedger([
    bookExpense,
    bookIncome,
    bookTransfer,
    bookFee,
    bookExpenseAt('tx-yesterday', bookYesterday, 12),
    bookExpenseAt('tx-old', _nov10, 9),
    _incomeOn('tx-nov18', _nov18, 5000000),
    _expenseOn('tx-nov20', _nov20, 392000),
    ...extra,
  ]),
);

/// The row of the part of the range that starts on [month]/[day] (2026
/// unless [year]).
Finder _row(int month, int day, {int year = 2026}) => find.byKey(
  ValueKey('book-period-row-${CalendarDay(year, month, day).iso}'),
);

Finder _inRow(Finder row, Finder matching) =>
    find.descendant(of: row, matching: matching);

final Finder _weeks = find.byKey(const ValueKey('book-week-rows'));
final Finder _months = find.byKey(const ValueKey('book-month-rows'));
final Finder _label = find.byKey(const ValueKey('book-period-label'));

/// The range the selector shows.
String _range(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('book-period-range'))).data!;

/// The line under the range.
String _caption(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey('book-period-caption')))
    .data!;

/// The book of a household with periods from day 5 and weeks from
/// [weekStartDay], on the view [view] ("week" or "month").
Future<void> _pumpView(
  WidgetTester tester, {
  String view = 'week',
  TestLedger? ledger,
  int weekStartDay = DateTime.monday,
  Locale locale = const Locale('vi'),
  double textScale = 1,
  Size size = compactSize,
}) async {
  await pumpBook(
    tester,
    ledger: ledger ?? _ledger(),
    households: FakeHouseholdRepository.owner(
      testHousehold(periodStartDay: 5, weekStartDay: weekStartDay),
    ),
    locale: locale,
    textScale: textScale,
    size: size,
  );
  await _switchTo(tester, view);
}

/// Taps the segment [view] of the switcher: into view sideways, with the
/// book back at its top, under the top bar.
Future<void> _switchTo(WidgetTester tester, String view) async {
  final segment = find.byKey(ValueKey('book-view-$view'));
  await tester.ensureVisible(segment);
  await tester.pumpAndSettle();
  await tester.drag(find.byType(Scrollable).first, const Offset(0, 5000));
  await tester.pumpAndSettle();
  await tester.tap(segment);
  await tester.pumpAndSettle();
}

/// The rows shown, top to bottom, by the first day of each, after
/// scrolling through the whole view.
Future<List<String>> _rowsInOrder(WidgetTester tester) async {
  final seen = <String, double>{};
  final scrollable = find.byType(Scrollable).first;
  void collect() {
    for (final element
        in find
            .byWidgetPredicate(
              (widget) =>
                  widget is PeriodRow &&
                  (widget.key! as ValueKey<String>).value.startsWith(
                    'book-period-row-',
                  ),
            )
            .evaluate()) {
      final key = (element.widget.key! as ValueKey<String>).value;
      seen.putIfAbsent(
        key.substring('book-period-row-'.length),
        () =>
            tester.getTopLeft(find.byKey(element.widget.key!)).dy +
            (tester.state<ScrollableState>(scrollable).position.pixels),
      );
    }
  }

  collect();
  for (var i = 0; i < 20; i++) {
    final position = tester.state<ScrollableState>(scrollable).position;
    if (position.pixels >= position.maxScrollExtent) break;
    await tester.drag(scrollable, const Offset(0, -300));
    await tester.pumpAndSettle();
    collect();
  }
  await tester.drag(scrollable, const Offset(0, 10000));
  await tester.pumpAndSettle();
  return (seen.entries.toList()..sort((a, b) => a.value.compareTo(b.value)))
      .map((entry) => entry.key)
      .toList();
}

/// Taps [finder] once it is in the middle of the view (clear of the bars).
Future<void> _tapInView(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    150,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(BookBody)));

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  testWidgets('Tuần in the period 05/11 – 04/12 from Monday: a row per '
      'week, newest first, the future empty week left out; the card keeps '
      'the totals of the period', (tester) async {
    await _pumpView(tester);

    expect(_weeks, findsOneWidget);
    expect(find.byType(PeriodCard), findsOneWidget);
    expect(find.byType(BookPeriodSelector), findsOneWidget);
    expect(find.byType(BookViewSwitcher), findsOneWidget);
    expect(_range(tester), '05/11/2026 – 04/12/2026');
    expect(find.text(vi.bookViewComingSoonTitle), findsNothing);
    final card = tester.widget<PeriodCard>(find.byType(PeriodCard));
    expect(card.income, 10000000);
    expect(card.expense, 395300 + 10000 + 10000 + 392000);

    expect(await _rowsInOrder(tester), [
      '2026-11-23',
      '2026-11-16',
      '2026-11-09',
      '2026-11-05',
    ]);
    expect(_row(11, 30), findsNothing);

    // The week of today: its range, then Thu / Chi / Còn lại with signs
    // and colours.
    final week = _row(11, 23);
    expect(_inRow(week, find.text('23/11/2026 – 29/11/2026')), findsOne);
    for (final text in [
      vi.homePeriodIncome,
      vi.homePeriodExpense,
      vi.bookRemaining,
    ]) {
      expect(_inRow(week, find.text(text)), findsOneWidget, reason: text);
    }
    final income = _inRow(week, find.text('+5.000.000$_nbsp₫'));
    final expense = _inRow(week, find.text('−405.300$_nbsp₫'));
    final remaining = _inRow(week, find.text('4.594.700$_nbsp₫'));
    expect(income, findsOneWidget);
    expect(expense, findsOneWidget);
    expect(remaining, findsOneWidget);
    final colors = tester.element(week).appColors;
    expect(tester.widget<Text>(income).style!.color, colors.incomeText);
    expect(tester.widget<Text>(expense).style!.color, colors.expenseText);
    expect(tester.widget<Text>(remaining).style!.color, colors.onSurface);
    // The row: `surface-container-lowest`, at least 56 high.
    expect(tester.getSize(week).height, greaterThanOrEqualTo(56));
    final material = tester.widget<Material>(
      _inRow(week, find.byType(Material)).first,
    );
    expect(material.color, colors.surfaceContainerLowest);
    // The week cut at the start of the period, empty: 0 everywhere.
    await tester.scrollUntilVisible(
      _row(11, 5),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(_inRow(_row(11, 5), find.text('05/11/2026 – 08/11/2026')), findsOne);
    expect(_inRow(_row(11, 5), find.text('0$_nbsp₫')), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('weeks from Sunday: the oldest row 05/11 – 07/11, then '
      '08/11 – 14/11', (tester) async {
    await _pumpView(tester, weekStartDay: DateTime.sunday);

    final rows = await _rowsInOrder(tester);
    expect(rows.last, '2026-11-05');
    expect(rows[rows.length - 2], '2026-11-08');
    await tester.scrollUntilVisible(
      _row(11, 5),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(_inRow(_row(11, 5), find.text('05/11/2026 – 07/11/2026')), findsOne);
    expect(_inRow(_row(11, 8), find.text('08/11/2026 – 14/11/2026')), findsOne);
  });

  testWidgets('Tháng: the year of today, "Năm 2026", a row per period up '
      'to the one of today, newest first; ‹ the year before with its 12 '
      'periods; "Ngày" then shows that year', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pumpView(
      tester,
      view: 'month',
      // The year before has one expense, in March.
      ledger: _ledger([_expenseOn('tx-2025', CalendarDay(2025, 3, 15), 50000)]),
    );

    expect(_months, findsOneWidget);
    expect(_range(tester), '05/01/2026 – 04/01/2027');
    expect(_caption(tester), 'Năm 2026');
    // Not a period of today: "Còn lại", no "Ngày x/y".
    expect(
      find.descendant(
        of: find.byType(PeriodCard),
        matching: find.text(vi.bookRemaining),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(PeriodCard),
        matching: find.textContaining('Ngày '),
      ),
      findsNothing,
    );
    expect(
      tester
          .widget<IconButton>(
            find.byKey(const ValueKey('book-period-previous')),
          )
          .tooltip,
      'Năm trước',
    );
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('book-period-next')))
          .tooltip,
      'Năm sau',
    );
    final rows = await _rowsInOrder(tester);
    expect(rows.first, '2026-11-05');
    expect(rows.last, '2026-01-05');
    expect(rows, hasLength(11));
    expect(_row(12, 5), findsNothing);
    expect(_inRow(_row(11, 5), find.text('05/11/2026 – 04/12/2026')), findsOne);

    await tester.tap(find.byKey(const ValueKey('book-period-previous')));
    await tester.pumpAndSettle();

    expect(_range(tester), '05/01/2025 – 04/01/2026');
    expect(_caption(tester), 'Năm 2025');
    final before = await _rowsInOrder(tester);
    expect(before, hasLength(12));
    expect(before.first, '2025-12-05');
    expect(before.last, '2025-01-05');
    expect(
      _inRow(_row(12, 5, year: 2025), find.text('0$_nbsp₫')),
      findsNWidgets(3),
    );
    expect(_container(tester).read(bookSelectionProvider).year, 2025);

    // "Ngày": the period of the same day a year before.
    await _switchTo(tester, 'day');
    expect(_range(tester), '05/11/2025 – 04/12/2025');
    expect(_container(tester).read(bookSelectionProvider).year, isNull);

    // Back on "Tháng": still 2025; › goes to 2026.
    await _switchTo(tester, 'month');
    expect(_range(tester), '05/01/2025 – 04/01/2026');
    await tester.tap(find.byKey(const ValueKey('book-period-next')));
    await tester.pumpAndSettle();
    expect(_range(tester), '05/01/2026 – 04/01/2027');
    semantics.dispose();
  });

  testWidgets('on "Tháng" the range is not a button: read "Năm, …", a tap '
      'opens no sheet', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pumpView(tester, view: 'month');

    expect(
      tester.getSemantics(_label),
      isSemantics(
        label: 'Năm, 05/01/2026 – 04/01/2027',
        isButton: false,
        hasTapAction: false,
      ),
    );
    await tester.tap(_label);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('book-range-year')), findsNothing);
    expect(find.byType(BookRangeSheet), findsNothing);

    // On "Tuần" it is the button again.
    await _switchTo(tester, 'week');
    expect(
      tester.getSemantics(_label),
      isSemantics(
        label: 'Tháng (Kỳ), 05/11/2026 – 04/12/2026. Đổi khoảng',
        isButton: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('a whole week opens "Ngày" on that week', (tester) async {
    await _pumpView(tester);

    await _tapInView(tester, _row(11, 16));

    expect(_weeks, findsNothing);
    expect(find.byKey(const ValueKey('book-list')), findsOneWidget);
    expect(_range(tester), '16/11/2026 – 22/11/2026');
    expect(_caption(tester), vi.bookRangeWeek);
    final choice = _container(tester).read(bookSelectionProvider);
    expect(choice.mode, BookViewMode.day);
    expect(choice.kind, ReportRangeKind.week);
    expect(bookRow('tx-nov18'), findsOneWidget);
    expect(bookRow('tx-chi'), findsNothing);
    // ‹ then goes on by week.
    await tester.tap(find.byKey(const ValueKey('book-period-previous')));
    await tester.pumpAndSettle();
    expect(_range(tester), '09/11/2026 – 15/11/2026');
  });

  testWidgets('a week cut at the period opens "Ngày" on exactly its days, '
      '"Tuỳ chọn"', (tester) async {
    await _pumpView(
      tester,
      ledger: _ledger([bookExpenseAt('tx-nov6', CalendarDay(2026, 11, 6), 9)]),
    );

    await _tapInView(tester, _row(11, 5));

    expect(_range(tester), '05/11/2026 – 08/11/2026');
    expect(_caption(tester), vi.bookRangeCustom);
    final choice = _container(tester).read(bookSelectionProvider);
    expect(choice.mode, BookViewMode.day);
    expect(choice.kind, ReportRangeKind.custom);
    expect(bookRow('tx-nov6'), findsOneWidget);
  });

  testWidgets('a period of "Tháng" opens "Ngày" on that period', (
    tester,
  ) async {
    await _pumpView(tester, view: 'month');

    await _tapInView(tester, _row(10, 5));

    expect(_range(tester), '05/10/2026 – 04/11/2026');
    expect(_caption(tester), 'Kỳ bắt đầu ngày 5');
    final choice = _container(tester).read(bookSelectionProvider);
    expect(choice.mode, BookViewMode.day);
    expect(choice.kind, ReportRangeKind.period);
    expect(choice.year, isNull);
  });

  testWidgets('a period without transactions on "Tuần": the card at 0 and '
      '"Kỳ này chưa có Giao dịch"', (tester) async {
    await _pumpView(tester, ledger: TestLedger(bookLedger(const [])));

    expect(_weeks, findsNothing);
    expect(find.byKey(const ValueKey('book-empty-period')), findsOneWidget);
    expect(find.text(vi.bookEmptyPeriodTitle), findsOneWidget);
    final card = tester.widget<PeriodCard>(find.byType(PeriodCard));
    expect(card.income, 0);
    expect(card.expense, 0);
  });

  testWidgets('each row is one item for screen readers, with what a tap '
      'does', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pumpView(
      tester,
      ledger: _ledger([_expenseOn('tx-dec2', CalendarDay(2026, 12, 2), 1000)]),
    );

    await tester.scrollUntilVisible(
      _row(11, 16),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.getSemantics(_row(11, 16)),
      isSemantics(
        label:
            'Tuần 16 đến 22 tháng 11: Thu 5.000.000 đồng, Chi 392.000 đồng, '
            'Còn lại 4.608.000 đồng',
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(_row(11, 16)).hintOverrides?.onTapHint,
      'Xem Giao dịch của khoảng này',
    );
    // A future week with a transaction stays; over two months.
    await tester.scrollUntilVisible(
      _row(11, 30),
      -150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.getSemantics(_row(11, 30)).label,
      'Tuần 30 tháng 11 đến 4 tháng 12: Thu 0 đồng, Chi 1.000 đồng, '
      'Còn lại âm 1.000 đồng',
    );

    // A period of "Tháng".
    await _switchTo(tester, 'month');
    expect(
      tester.getSemantics(_row(11, 5)).label,
      startsWith('Kỳ 5 tháng 11 đến 4 tháng 12: Thu 10.000.000 đồng, '),
    );
    semantics.dispose();
  });

  testWidgets('in English: "Week November 16 to 22: Income …"', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pumpView(
      tester,
      locale: const Locale('en'),
      ledger: _ledger([_expenseOn('tx-dec2', CalendarDay(2026, 12, 2), 1000)]),
    );

    await tester.scrollUntilVisible(
      _row(11, 16),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.getSemantics(_row(11, 16)).label,
      'Week November 16 to 22: Income 5,000,000 dong, Expense 392,000 dong, '
      'Remaining 4,608,000 dong',
    );
    expect(
      tester.getSemantics(_row(11, 16)).hintOverrides?.onTapHint,
      'Show the transactions of this range',
    );
    await tester.scrollUntilVisible(
      _row(11, 30),
      -150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.getSemantics(_row(11, 30)).label,
      startsWith('Week November 30 to December 4: '),
    );
    await _switchTo(tester, 'month');
    expect(
      tester.getSemantics(_row(11, 5)).label,
      startsWith('Period November 5 to December 4: Income 10,000,000 dong, '),
    );
    expect(
      tester.getSemantics(_label).label,
      'Year, Jan 5, 2026 – Jan 4, 2027',
    );
    semantics.dispose();
  });

  for (final scale in [1.5, 2.0]) {
    testWidgets('${(scale * 100).round()}% text at 360 px: the three columns '
        'stack, nothing overflows', (tester) async {
      await _pumpView(tester, textScale: scale);

      final week = _row(11, 23);
      await tester.scrollUntilVisible(
        week,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
      // One line each: "Thu +5.000.000 ₫" above "Chi −405.300 ₫".
      final income = _inRow(week, find.textContaining('+5.000.000$_nbsp₫'));
      final expense = _inRow(week, find.textContaining('−405.300$_nbsp₫'));
      expect(income, findsOneWidget);
      expect(expense, findsOneWidget);
      expect(
        tester.getTopLeft(income).dy,
        lessThan(tester.getTopLeft(expense).dy),
      );
      expect(_inRow(week, find.byType(FittedBox)), findsNothing);
      await _rowsInOrder(tester);
      expect(tester.takeException(), isNull);

      await _switchTo(tester, 'month');
      expect(_months, findsOneWidget);
      await _rowsInOrder(tester);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('at 130% the columns stay side by side', (tester) async {
    await _pumpView(tester, textScale: 1.3);

    final week = _row(11, 23);
    final income = _inRow(week, find.text('+5.000.000$_nbsp₫'));
    final expense = _inRow(week, find.text('−405.300$_nbsp₫'));
    expect(
      tester.getTopLeft(income).dx,
      lessThan(tester.getTopLeft(expense).dx),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('expanded on "Tháng": the table of the year, the selector by '
      'year, no switcher', (tester) async {
    await pumpBook(
      tester,
      ledger: _ledger(),
      households: FakeHouseholdRepository.owner(
        testHousehold(periodStartDay: 5),
      ),
      size: expandedSize,
    );
    _container(tester)
        .read(bookSelectionProvider.notifier)
        .selectMode(BookViewMode.month);
    await tester.pumpAndSettle();

    expect(find.byType(BookTable), findsOneWidget);
    expect(find.byType(BookPeriodRows), findsNothing);
    expect(find.byType(BookViewSwitcher), findsNothing);
    expect(_range(tester), '05/01/2026 – 04/01/2027');
    expect(_caption(tester), 'Năm 2026');
    await tester.tap(find.byKey(const ValueKey('book-period-previous')));
    await tester.pumpAndSettle();
    expect(_range(tester), '05/01/2025 – 04/01/2026');

    // No switcher here: the range stays a button, and the sheet's choice
    // goes back to "Ngày" (the period of the first day of that year).
    await tester.tap(_label);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('book-range-period')));
    await tester.pumpAndSettle();
    expect(_range(tester), '05/01/2025 – 04/02/2025');
    expect(
      _container(tester).read(bookSelectionProvider).mode,
      BookViewMode.day,
    );
  });

  testWidgets('"Tháng" ‹ moves a custom range by a year, both ends, 29 '
      'February to the 28th', (tester) async {
    await _pumpView(tester, view: 'day');
    final selection = _container(tester).read(bookSelectionProvider.notifier)
      ..selectCustom(DayRange(_nov10, CalendarDay(2026, 11, 12)));
    await tester.pumpAndSettle();
    await _switchTo(tester, 'month');
    expect(_range(tester), '05/01/2026 – 04/01/2027');
    await tester.tap(find.byKey(const ValueKey('book-period-previous')));
    await tester.pumpAndSettle();
    expect(_range(tester), '05/01/2025 – 04/01/2026');
    await _switchTo(tester, 'day');
    expect(_range(tester), '10/11/2025 – 12/11/2025');
    expect(_caption(tester), vi.bookRangeCustom);

    selection.selectCustom(
      DayRange(CalendarDay(2028, 2, 29), CalendarDay(2028, 3, 1)),
    );
    await tester.pumpAndSettle();
    await _switchTo(tester, 'month');
    expect(_range(tester), '05/01/2028 – 04/01/2029');
    await tester.tap(find.byKey(const ValueKey('book-period-previous')));
    await tester.pumpAndSettle();
    await _switchTo(tester, 'day');
    expect(_range(tester), '28/02/2027 – 01/03/2027');
  });

  testWidgets('a week of one day is read as that day: "Tuần 7 tháng 11: …"', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    // Periods from day 7 (a Saturday in November 2026), weeks from Sunday:
    // the first week of the period is 07/11 alone.
    await pumpBook(
      tester,
      ledger: _ledger(),
      households: FakeHouseholdRepository.owner(
        testHousehold(periodStartDay: 7, weekStartDay: DateTime.sunday),
      ),
    );
    await _switchTo(tester, 'week');

    await tester.scrollUntilVisible(
      _row(11, 7),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.getSemantics(_row(11, 7)).label,
      'Tuần 7 tháng 11: Thu 0 đồng, Chi 0 đồng, Còn lại 0 đồng',
    );
    semantics.dispose();
  });
}
