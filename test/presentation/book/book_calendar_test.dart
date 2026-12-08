import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/report_range.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_calendar.dart';
import 'package:our_money/presentation/book/book_period_selector.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/book/book_table.dart';
import 'package:our_money/presentation/book/book_view_switcher.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';

final CalendarDay _nov10 = CalendarDay(2026, 11, 10);

/// The matrix day, an expense yesterday and one on 10/11.
TestLedger _ledger() => TestLedger(
  bookLedger([
    bookExpense,
    bookIncome,
    bookTransfer,
    bookFee,
    bookExpenseAt('tx-yesterday', bookYesterday, 12),
    bookExpenseAt('tx-old', _nov10, 9),
  ]),
);

Finder _cell(CalendarDay day) =>
    find.byKey(ValueKey('book-calendar-${day.iso}'));

Finder _inCell(CalendarDay day, Finder matching) =>
    find.descendant(of: _cell(day), matching: matching);

/// The book of a household with periods from day 5 and weeks from
/// [weekStartDay], on "Lịch".
Future<void> _pumpCalendar(
  WidgetTester tester, {
  int weekStartDay = DateTime.monday,
  Locale locale = const Locale('vi'),
  double textScale = 1,
  Size size = compactSize,
}) async {
  await pumpBook(
    tester,
    ledger: _ledger(),
    households: FakeHouseholdRepository.owner(
      testHousehold(periodStartDay: 5, weekStartDay: weekStartDay),
    ),
    locale: locale,
    textScale: textScale,
    size: size,
  );
  await tester.tap(find.byKey(const ValueKey('book-view-calendar')));
  await tester.pumpAndSettle();
}

/// Taps [finder] once it is in view.
Future<void> _tapInView(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    100,
    scrollable: find.byType(Scrollable).first,
  );
  // In the middle of the view, never under the top bar.
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// The top of [finder] on screen.
double _top(WidgetTester tester, Finder finder) => tester.getTopLeft(finder).dy;

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  testWidgets('the period 05/11 – 04/12 from Monday: 5 weeks from 02/11, '
      'the days outside dimmed, signed income and expense, today ringed', (
    tester,
  ) async {
    await _pumpCalendar(tester);

    expect(find.byKey(const ValueKey('book-calendar')), findsOneWidget);
    expect(find.byType(SummaryStrip), findsOneWidget);
    expect(find.byType(BookPeriodSelector), findsOneWidget);
    // Every day of the period has its cell; 02–04/11 and 05–06/12 none.
    for (
      var day = CalendarDay(2026, 11, 5);
      !day.isAfter(CalendarDay(2026, 12, 4));
      day = day.addDays(1)
    ) {
      await tester.scrollUntilVisible(
        _cell(day),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(_cell(day), findsOneWidget, reason: day.iso);
    }
    for (final day in [
      CalendarDay(2026, 11, 2),
      CalendarDay(2026, 11, 4),
      CalendarDay(2026, 12, 5),
      CalendarDay(2026, 12, 6),
    ]) {
      expect(_cell(day), findsNothing, reason: day.iso);
    }
    // 6/12, the last day of the last week, still shows its number, dimmed.
    final six = find.text('6').last;
    expect(
      find.ancestor(of: six, matching: find.byType(ExcludeSemantics)),
      findsWidgets,
    );
    expect(
      tester.widget<Text>(six).style!.color,
      tester.element(six).appColors.onSurfaceVariant,
    );
    // Today: "+5.000.000" then "−395.300" (the fee counts), no symbol.
    final today = bookToday;
    await tester.scrollUntilVisible(
      _cell(today),
      -100,
      scrollable: find.byType(Scrollable).first,
    );
    final income = _inCell(today, find.text('+5.000.000'));
    final expense = _inCell(today, find.text('−395.300'));
    expect(income, findsOneWidget);
    expect(expense, findsOneWidget);
    expect(_top(tester, income), lessThan(_top(tester, expense)));
    final colors = tester.element(income).appColors;
    expect(tester.widget<Text>(income).style!.color, colors.incomeText);
    expect(tester.widget<Text>(expense).style!.color, colors.expenseText);
    final ring = tester
        .widgetList<Container>(_inCell(today, find.byType(Container)))
        .map((container) => container.decoration)
        .whereType<BoxDecoration>()
        .single;
    expect((ring.border! as Border).top.color, colors.primary);
    expect((ring.border! as Border).top.width, 2);
    // Yesterday: expense only, no "+0".
    expect(_inCell(bookYesterday, find.text('−10.000')), findsOneWidget);
    final hiddenIncome = tester.widget<Visibility>(
      _inCell(bookYesterday, find.byType(Visibility)).first,
    );
    expect(hiddenIncome.visible, isFalse);
    expect(
      _inCell(CalendarDay(2026, 11, 25), find.textContaining('+')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the short day names start on the first day of the week', (
    tester,
  ) async {
    await _pumpCalendar(tester, weekStartDay: DateTime.sunday);

    final names = [
      for (var day = 1; day <= 7; day++) vi.bookWeekdayShort('$day'),
    ];
    expect(names, ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN']);
    final sunday = find.text('CN');
    final monday = find.text('T2');
    expect(
      tester.getTopLeft(sunday).dx,
      lessThan(tester.getTopLeft(monday).dx),
    );
    // The first week starts on Sunday 01/11, outside the period.
    final first = find.text('1').first;
    expect(
      tester.getTopLeft(first).dx,
      lessThan(tester.getTopLeft(_cell(CalendarDay(2026, 11, 5))).dx),
    );
  });

  testWidgets('each cell of the period is one item for screen readers, '
      'empty or not, with "hôm nay" for today; the days outside are not '
      'read', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pumpCalendar(tester);

    await tester.scrollUntilVisible(
      _cell(bookToday),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.getSemantics(_cell(bookToday)),
      isSemantics(
        label:
            'Thứ Ba, 24 tháng 11: Thu 5.000.000 đồng, Chi 395.300 đồng, '
            'hôm nay',
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(_cell(bookToday)).hintOverrides?.onTapHint,
      'Mở ngày 24 tháng 11',
    );
    expect(
      tester.getSemantics(_cell(bookYesterday)).label,
      'Thứ Hai, 23 tháng 11: Thu 0 đồng, Chi 10.000 đồng',
    );
    expect(
      tester.getSemantics(_cell(CalendarDay(2026, 11, 25))),
      isSemantics(
        label: 'Thứ Tư, 25 tháng 11, không có Giao dịch',
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(find.bySemanticsLabel(RegExp('^Thứ Năm, 3 tháng 11')), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^Thứ Tư, 4 tháng 11')), findsNothing);
    semantics.dispose();
  });

  testWidgets('in English: "Tuesday, November 24: …"', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pumpCalendar(tester, locale: const Locale('en'));

    await tester.scrollUntilVisible(
      _cell(bookToday),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.getSemantics(_cell(bookToday)).label,
      'Tuesday, November 24: Income 5,000,000 dong, expense 395,300 dong, '
      'today',
    );
    expect(
      tester.getSemantics(_cell(CalendarDay(2026, 11, 25))).label,
      'Wednesday, November 25, no transactions',
    );
    expect(find.text('Mon'), findsOneWidget);
    expect(_inCell(bookToday, find.text('+5,000,000')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('an empty cell takes the keyboard focus', (tester) async {
    await _pumpCalendar(tester);
    final empty = _cell(CalendarDay(2026, 11, 25));
    await tester.scrollUntilVisible(
      empty,
      100,
      scrollable: find.byType(Scrollable).first,
    );

    Focus.of(
      tester.element(find.descendant(of: empty, matching: find.byType(Column))),
    ).requestFocus();
    await tester.pumpAndSettle();

    expect(hasFocusIn(empty), isTrue);
  });

  testWidgets('a tap on a day opens "Ngày" at that day: its group at the '
      'top, the newer days and the card above it', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pumpCalendar(tester);

    await _tapInView(tester, _cell(bookYesterday));

    expect(find.byKey(const ValueKey('book-calendar')), findsNothing);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(BookBody)),
    );
    expect(container.read(bookSelectionProvider).mode, BookViewMode.day);
    final yesterday = find.byKey(ValueKey('book-day-${bookYesterday.iso}'));
    final barBottom = tester.getBottomLeft(find.byType(AppTopBar)).dy;
    expect(yesterday, findsOneWidget);
    // At the top of the list, just below the top bar, not under it.
    expect(_top(tester, yesterday), greaterThanOrEqualTo(barBottom));
    expect(_top(tester, yesterday), lessThan(barBottom + 100));
    expect(bookRow('tx-yesterday'), findsOneWidget);

    // Scrolling up shows today, the Period card and the switcher on
    // "Ngày", in the same range.
    await tester.drag(
      find.byKey(const ValueKey('book-list')),
      const Offset(0, 2000),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.byKey(const ValueKey('book-view-day'))),
      isSemantics(isSelected: true, isButton: true),
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('book-period-range'))).data,
      '05/11/2026 – 04/12/2026',
    );
    expect(find.byType(SummaryStrip), findsOneWidget);
    expect(find.byKey(ValueKey('book-day-${bookToday.iso}')), findsOneWidget);
    expect(
      _top(tester, find.byType(SummaryStrip)),
      lessThan(_top(tester, find.byKey(ValueKey('book-day-${bookToday.iso}')))),
    );
    semantics.dispose();
  });

  testWidgets('an empty day opens at the older day nearest to it; a day '
      'before every group, at the end of the list', (tester) async {
    // A short window: the lean rows leave nothing to scroll in a tall one.
    await _pumpCalendar(tester, size: const Size(360, 520));

    await _tapInView(tester, _cell(CalendarDay(2026, 11, 15)));

    final old = find.byKey(ValueKey('book-day-${_nov10.iso}'));
    final listTop = tester
        .getTopLeft(find.byKey(const ValueKey('book-list')))
        .dy;
    expect(old, findsOneWidget);
    expect(_top(tester, old), lessThan(listTop + 150));
    expect(find.byType(DayGroupHeader), findsWidgets);

    // Back to the calendar, then 06/11, before every group.
    await tester.drag(
      find.byKey(const ValueKey('book-list')),
      const Offset(0, 2000),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('book-view-calendar')));
    await tester.pumpAndSettle();
    await _tapInView(tester, _cell(CalendarDay(2026, 11, 6)));

    final lastRow = bookRow('tx-old');
    expect(lastRow, findsOneWidget);
    final bottom = tester.getBottomLeft(lastRow).dy;
    expect(bottom, lessThanOrEqualTo(800));
    // Scrolled down: the Period card is out of view.
    expect(find.byType(SummaryStrip).hitTestable(), findsNothing);
  });

  testWidgets('a new view from the switcher, "Ngày" again or a new range '
      'drops the day', (tester) async {
    await _pumpCalendar(tester);
    await _tapInView(tester, _cell(bookYesterday));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(BookBody)),
    );
    expect(container.read(bookSelectionProvider).focusDay, bookYesterday);
    Future<void> toTop() async {
      await tester.drag(
        find.byKey(const ValueKey('book-list')),
        const Offset(0, 2000),
      );
      await tester.pumpAndSettle();
    }

    // The switcher: "Lịch", then "Ngày" opens at the top of the list.
    await toTop();
    await tester.tap(find.byKey(const ValueKey('book-view-calendar')));
    await tester.pumpAndSettle();
    expect(container.read(bookSelectionProvider).focusDay, isNull);
    await tester.tap(find.byKey(const ValueKey('book-view-day')));
    await tester.pumpAndSettle();
    expect(find.byType(SummaryStrip).hitTestable(), findsOneWidget);

    // "Ngày" again, on the day list opened at a day.
    await tester.tap(find.byKey(const ValueKey('book-view-calendar')));
    await tester.pumpAndSettle();
    await _tapInView(tester, _cell(bookYesterday));
    expect(container.read(bookSelectionProvider).focusDay, bookYesterday);
    await toTop();
    await tester.tap(find.byKey(const ValueKey('book-view-day')));
    await tester.pumpAndSettle();
    expect(container.read(bookSelectionProvider).focusDay, isNull);

    // A new range.
    await tester.tap(find.byKey(const ValueKey('book-view-calendar')));
    await tester.pumpAndSettle();
    await _tapInView(tester, _cell(bookYesterday));
    expect(container.read(bookSelectionProvider).focusDay, bookYesterday);
    await toTop();
    await tester.tap(find.byKey(const ValueKey('book-period-next')));
    await tester.pumpAndSettle();
    expect(container.read(bookSelectionProvider).focusDay, isNull);
  });

  testWidgets('Tổng kết: the card and the expense by account; Tuần and '
      'Tháng have their rows', (tester) async {
    await _pumpCalendar(tester);

    for (final (name, summary) in [
      ('week', false),
      ('month', false),
      ('summary', true),
    ]) {
      final segment = find.byKey(ValueKey('book-view-$name'));
      await tester.ensureVisible(segment);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 5000));
      await tester.pumpAndSettle();
      await tester.tap(segment);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('book-summary-accounts')),
        summary ? findsOneWidget : findsNothing,
        reason: name,
      );
      expect(find.byType(SummaryStrip), findsOneWidget);
      expect(find.byType(BookPeriodSelector), findsOneWidget);
    }
  });

  testWidgets('150% text: the cells show the expense only', (tester) async {
    await _pumpCalendar(tester, textScale: 1.5);

    expect(find.byKey(const ValueKey('book-calendar')), findsOneWidget);
    await tester.scrollUntilVisible(
      _cell(bookToday),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(_inCell(bookToday, find.text('−395.300')), findsOneWidget);
    expect(_inCell(bookToday, find.text('+5.000.000')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('200% text at 360 px: a list of days by week, Thu / Chi / Còn '
      'lại, read and tapped as the cells, nothing overflows', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pumpCalendar(tester, textScale: 2);

    expect(find.byKey(const ValueKey('book-calendar-list')), findsOneWidget);
    expect(find.byKey(const ValueKey('book-calendar')), findsNothing);
    // The first week, cut at the period: 05/11 – 08/11.
    await tester.scrollUntilVisible(
      find.text('Tuần 05/11/2026 – 08/11/2026'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.scrollUntilVisible(
      _cell(bookToday),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    for (final text in [
      vi.homePeriodIncome,
      vi.homePeriodExpense,
      vi.bookRemaining,
    ]) {
      expect(
        _inCell(bookToday, find.textContaining(text)),
        findsOneWidget,
        reason: text,
      );
    }
    expect(
      tester.getSemantics(_cell(bookToday)).label,
      'Thứ Ba, 24 tháng 11: Thu 5.000.000 đồng, Chi 395.300 đồng, hôm nay',
    );
    expect(tester.takeException(), isNull);

    await _tapInView(tester, _cell(bookYesterday));
    expect(find.byKey(ValueKey('book-day-${bookYesterday.iso}')), findsOne);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('a year: about 53 weeks, built lazily', (tester) async {
    await _pumpCalendar(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(BookBody)),
    );
    container
        .read(bookSelectionProvider.notifier)
        .selectKind(ReportRangeKind.year);
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const ValueKey('book-period-range'))).data,
      '05/01/2026 – 04/01/2027',
    );
    // Far fewer cells built than 371 days.
    final built = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('book-calendar-2'),
    );
    expect(built.evaluate().length, lessThan(120));
  });

  testWidgets('expanded with "Lịch" chosen: the table of the range, the '
      'selector, no switcher', (tester) async {
    await pumpBook(
      tester,
      households: FakeHouseholdRepository.owner(
        testHousehold(periodStartDay: 5),
      ),
      size: expandedSize,
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(BookBody)),
    );
    container
        .read(bookSelectionProvider.notifier)
        .selectMode(BookViewMode.calendar);
    await tester.pumpAndSettle();

    expect(find.byType(BookTable), findsOneWidget);
    expect(find.byType(BookCalendar), findsNothing);
    expect(find.byType(BookViewSwitcher), findsNothing);
    expect(find.byType(BookPeriodSelector), findsOneWidget);
  });
  testWidgets('S13 "Lịch" compact light golden: the strip over the grid', (
    tester,
  ) async {
    await _pumpCalendar(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/book_calendar_compact.png',
      ),
    );
  }, skip: !{'linux', 'windows'}.contains(Platform.operatingSystem));
}
