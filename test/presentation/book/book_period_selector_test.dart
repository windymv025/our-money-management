import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_period_selector.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/book/book_view_switcher.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/home/period_card.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';

final Finder _previous = find.byKey(const ValueKey('book-period-previous'));
final Finder _next = find.byKey(const ValueKey('book-period-next'));
final Finder _label = find.byKey(const ValueKey('book-period-label'));

/// The range the selector shows.
String _range(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('book-period-range'))).data!;

/// What of [matching] is inside the strip of totals.
Finder _inSummaryStrip(Finder matching) =>
    find.descendant(of: find.byType(SummaryStrip), matching: matching);

/// The book of a household with periods from day 5 and weeks from Monday.
Future<FakeHouseholdRepository> _pump(
  WidgetTester tester, {
  Locale locale = const Locale('vi'),
  String location = '/book',
}) async {
  final households = FakeHouseholdRepository.owner(
    testHousehold(periodStartDay: 5),
  );
  await pumpBook(
    tester,
    households: households,
    locale: locale,
    location: location,
  );
  return households;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Opens "Khoảng báo cáo" and taps the row of [kind].
Future<void> _choose(WidgetTester tester, String kind) async {
  await _tap(tester, _label);
  await _tap(tester, find.byKey(ValueKey('book-range-$kind')));
}

/// Since Story 4.13 there is no line under the range of the selector.
final Finder _noCaption = find.byKey(const ValueKey('book-period-caption'));

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  testWidgets('by default: the day list of the period of today, "Kỳ bắt đầu '
      'ngày 5", the switcher on "Ngày" (UX-DR187)', (tester) async {
    await _pump(tester);

    expect(find.byType(BookViewSwitcher), findsOneWidget);
    expect(find.byType(BookPeriodSelector), findsOneWidget);
    expect(_range(tester), '05/11/2026 – 04/12/2026');
    expect(_noCaption, findsNothing);
    for (final (name, text) in [
      ('day', vi.bookViewDay),
      ('calendar', vi.bookViewCalendar),
      ('week', vi.bookViewWeek),
      ('month', vi.bookViewMonth),
      ('summary', vi.bookViewSummary),
    ]) {
      final segment = find.byKey(ValueKey('book-view-$name'));
      expect(
        find.descendant(of: segment, matching: find.text(text)),
        findsOneWidget,
      );
      expect(tester.getSize(segment).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(segment).width, greaterThanOrEqualTo(48));
    }
    expect(
      _inSummaryStrip(find.text(vi.accountDetailClosingBalance)),
      findsOneWidget,
    );
    expect(bookRow('tx-chi'), findsOneWidget);
  });

  testWidgets('the view switcher is a segmented control: the selected view '
      'is bold and read "selected", i of n', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);

    final day = find.byKey(const ValueKey('book-view-day'));
    final calendar = find.byKey(const ValueKey('book-view-calendar'));
    final count = BookViewMode.values.length;
    expect(
      tester.getSemantics(day),
      isSemantics(
        label: vi.segmentedControlSelectedSpoken(vi.bookViewDay, 1, count),
        isButton: true,
        isSelected: true,
      ),
    );
    expect(
      tester.getSemantics(calendar),
      isSemantics(
        label: vi.segmentedControlItemSpoken(vi.bookViewCalendar, 2, count),
        isButton: true,
      ),
    );
    Text textOf(Finder segment) => tester.widget<Text>(
      find.descendant(of: segment, matching: find.byType(Text)),
    );
    expect(
      textOf(day).style!.fontWeight,
      SegmentedControlTokens.selectedWeight,
    );
    expect(
      textOf(calendar).style!.fontWeight,
      SegmentedControlTokens.unselectedWeight,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('book-view-switcher')),
        matching: find.byType(SegmentedControl<BookViewMode>),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('‹ goes to the period before: the card and the list follow, '
      'without "Ngày x/y"; › comes back', (tester) async {
    await _pump(tester);

    await _tap(tester, _previous);

    expect(_range(tester), '05/10/2026 – 04/11/2026');
    expect(
      _inSummaryStrip(find.text(vi.accountDetailClosingBalance)),
      findsOneWidget,
    );
    expect(bookRow('tx-chi'), findsNothing);
    expect(find.text(vi.bookEmptyPeriodTitle), findsOneWidget);

    await _tap(tester, _next);

    expect(_range(tester), '05/11/2026 – 04/12/2026');
    expect(
      _inSummaryStrip(find.text(vi.accountDetailClosingBalance)),
      findsOneWidget,
    );
    expect(bookRow('tx-chi'), findsOneWidget);
  });

  testWidgets('a new range gives the pinned header new semantics nodes and '
      'keeps its focus: the web engine leaves nodes behind when they move', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    final before = tester.getSemantics(_label).id;
    final header = tester.element(_previous);
    bool focused() {
      final context = FocusManager.instance.primaryFocus?.context;
      return context != null &&
          context.findAncestorWidgetOfExactType<IconButton>()?.key ==
              const ValueKey('book-period-previous');
    }

    for (var i = 0; i < 20 && !focused(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(focused(), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(_range(tester), '05/10/2026 – 04/11/2026');
    expect(tester.getSemantics(_label).id, isNot(before));
    expect(tester.element(_previous), same(header));
    expect(focused(), isTrue);
    semantics.dispose();
  });

  testWidgets('no "Kỳ bắt đầu ngày N" under the range: it is the second '
      'line of "Tháng (Kỳ)" in the sheet, also when another kind is '
      'chosen (Story 4.13)', (tester) async {
    await _pump(tester);

    expect(_noCaption, findsNothing);
    expect(find.text(vi.bookRangeCaptionPeriod(5)), findsNothing);
    await _choose(tester, 'week');
    expect(_noCaption, findsNothing);

    await _tap(tester, _label);
    final period = find.byKey(const ValueKey('book-range-period'));
    expect(
      find.descendant(of: period, matching: find.text('Kỳ bắt đầu ngày 5')),
      findsOneWidget,
    );
    // The checked week has its range, not the period caption.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('book-range-week')),
        matching: find.text('23/11/2026 – 29/11/2026'),
      ),
      findsOneWidget,
    );
    expect(find.text('Năm 2026'), findsNothing);
  });

  testWidgets('"Khoảng báo cáo": the four kinds, the period checked with its '
      'range under it; the same kind again only closes it', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);

    await _tap(tester, _label);

    expect(find.text(vi.bookRangeSheetTitle), findsOneWidget);
    final period = find.byKey(const ValueKey('book-range-period'));
    for (final (kind, label) in [
      ('week', vi.bookRangeWeek),
      ('period', vi.bookRangePeriod),
      ('year', vi.bookRangeYear),
      ('custom', vi.bookRangeCustom),
    ]) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey('book-range-$kind')),
          matching: find.text(label),
        ),
        findsOneWidget,
      );
    }
    expect(
      find.descendant(of: period, matching: find.byIcon(Symbols.check_rounded)),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: period,
        matching: find.text('05/11/2026 – 04/12/2026 · Kỳ bắt đầu ngày 5'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('book-range-week')),
        matching: find.byIcon(Symbols.check_rounded),
      ),
      findsNothing,
    );
    expect(
      tester.getSemantics(
        find.descendant(of: period, matching: find.byType(InkWell)),
      ),
      isSemantics(isChecked: true, hasCheckedState: true),
    );

    await _tap(tester, period);

    expect(find.text(vi.bookRangeSheetTitle), findsNothing);
    expect(_range(tester), '05/11/2026 – 04/12/2026');
    semantics.dispose();
  });

  testWidgets('Tuần: the week of today from Monday, then › the next week', (
    tester,
  ) async {
    await _pump(tester);

    await _choose(tester, 'week');

    expect(_range(tester), '23/11/2026 – 29/11/2026');
    expect(_noCaption, findsNothing);
    expect(
      _inSummaryStrip(find.text(vi.accountDetailClosingBalance)),
      findsOneWidget,
    );
    expect(bookRow('tx-chi'), findsOneWidget);
    expect(
      tester.widget<IconButton>(_previous).tooltip,
      vi.bookRangePrevious('week'),
    );
    expect(vi.bookRangePrevious('week'), 'Tuần trước');

    await _tap(tester, _next);

    expect(_range(tester), '30/11/2026 – 06/12/2026');
    expect(find.text(vi.bookEmptyRangeTitle), findsOneWidget);
  });

  testWidgets('Năm: 12 periods from 05/01; Tháng (Kỳ) from a year without '
      'today: the first period of the year', (tester) async {
    await _pump(tester);

    await _choose(tester, 'year');

    expect(_range(tester), '05/01/2026 – 04/01/2027');
    expect(_noCaption, findsNothing);
    expect(tester.widget<IconButton>(_next).tooltip, 'Năm sau');
    expect(bookRow('tx-chi'), findsOneWidget);

    await _tap(tester, _previous);
    expect(_range(tester), '05/01/2025 – 04/01/2026');

    await _choose(tester, 'period');
    expect(_range(tester), '05/01/2025 – 04/02/2025');
    expect(_noCaption, findsNothing);
  });

  testWidgets('Tuỳ chọn: the days chosen, then › moves by their number; a '
      'cancelled picker keeps the range', (tester) async {
    await _pump(tester);

    await _choose(tester, 'custom');
    final picker = find.byType(DateRangePickerDialog);
    expect(picker, findsOneWidget);
    final material = MaterialLocalizations.of(tester.element(picker));
    // The input mode: two text fields.
    await _tap(
      tester,
      find.descendant(of: picker, matching: find.byIcon(Icons.edit_outlined)),
    );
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
      material.formatCompactDate(DateTime(2026, 11, 12)),
    );
    await _tap(tester, find.text(material.okButtonLabel));

    expect(_range(tester), '10/11/2026 – 12/11/2026');
    expect(_noCaption, findsNothing);
    expect(tester.widget<IconButton>(_next).tooltip, 'Khoảng sau');

    await _tap(tester, _next);
    expect(_range(tester), '13/11/2026 – 15/11/2026');

    // Tuỳ chọn again, cancelled: the same range.
    await _choose(tester, 'custom');
    expect(picker, findsOneWidget);
    await _tap(
      tester,
      find.descendant(of: picker, matching: find.byIcon(Symbols.close_rounded)),
    );
    expect(picker, findsNothing);
    expect(_range(tester), '13/11/2026 – 15/11/2026');
  });

  testWidgets('a new period start day of the household moves the range at '
      'once (Story 4.1)', (tester) async {
    final households = await _pump(tester);

    households.emit([testHousehold(periodStartDay: 25)]);
    await tester.pumpAndSettle();

    expect(_range(tester), '25/10/2026 – 24/11/2026');
    expect(_noCaption, findsNothing);
  });

  testWidgets('Năm, then ›: a new period start day keeps the same year', (
    tester,
  ) async {
    final households = await _pump(tester);
    await _choose(tester, 'year');
    await _tap(tester, _next);
    expect(_range(tester), '05/01/2027 – 04/01/2028');

    households.emit([testHousehold(periodStartDay: 25)]);
    await tester.pumpAndSettle();

    expect(_noCaption, findsNothing);
    expect(_range(tester), '25/01/2027 – 24/01/2028');
  });

  testWidgets('a new first day of the week moves the week at once', (
    tester,
  ) async {
    final households = await _pump(tester);
    await _choose(tester, 'week');

    households.emit([
      testHousehold(periodStartDay: 5, weekStartDay: DateTime.sunday),
    ]);
    await tester.pumpAndSettle();

    expect(_range(tester), '22/11/2026 – 28/11/2026');
  });

  testWidgets('a swipe to the left shows the next range, one to the right '
      'the range before (Story 24.14)', (tester) async {
    await _pump(tester);

    await tester.fling(find.byType(BookBody), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(_range(tester), '05/12/2026 – 04/01/2027');
    for (var i = 0; i < 2; i++) {
      await tester.fling(find.byType(BookBody), const Offset(300, 0), 1000);
      await tester.pumpAndSettle();
    }
    expect(_range(tester), '05/10/2026 – 04/11/2026');
  });

  testWidgets('a short slow drag, one from the edge of the window (the way '
      'back of the phone) and a scroll keep the range', (tester) async {
    await _pump(tester);
    const range = '05/11/2026 – 04/12/2026';

    await tester.timedDragFrom(
      const Offset(200, 500),
      const Offset(-50, 0),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(_range(tester), range);
    await tester.flingFrom(const Offset(10, 500), const Offset(250, 0), 1000);
    await tester.pumpAndSettle();
    expect(_range(tester), range);
    await tester.flingFrom(const Offset(350, 500), const Offset(-250, 0), 1000);
    await tester.pumpAndSettle();
    expect(_range(tester), range);
    await tester.flingFrom(const Offset(180, 600), const Offset(20, -200), 800);
    await tester.pumpAndSettle();
    expect(_range(tester), range);
  });

  testWidgets('Home has no selector and no switcher', (tester) async {
    await _pump(tester, location: '/home');

    expect(find.byType(PeriodCard), findsOneWidget);
    expect(find.byType(SummaryStrip), findsNothing);
    expect(find.byType(BookPeriodSelector), findsNothing);
    expect(find.byType(BookViewSwitcher), findsNothing);
  });

  testWidgets('the range is a button read "{kind}, {range}. Đổi khoảng"; ‹ '
      'and › say what they do', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);

    expect(
      tester.getSemantics(_label),
      isSemantics(
        label: 'Tháng (Kỳ), 05/11/2026 – 04/12/2026. Đổi khoảng',
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(tester.widget<IconButton>(_previous).tooltip, 'Kỳ trước');
    expect(tester.widget<IconButton>(_next).tooltip, 'Kỳ sau');
    semantics.dispose();
  });

  testWidgets('in English', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, locale: const Locale('en'));

    expect(_range(tester), 'Nov 5, 2026 – Dec 4, 2026');
    expect(_noCaption, findsNothing);
    expect(
      tester.getSemantics(_label),
      isSemantics(
        label: 'Month (Period), Nov 5, 2026 – Dec 4, 2026. Change range',
      ),
    );
    expect(tester.widget<IconButton>(_previous).tooltip, 'Previous period');
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('book-view-calendar')),
        matching: find.text(en.bookViewCalendar),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('another household: the default choice again', (tester) async {
    final households = await _pump(tester);
    await _tap(tester, find.byKey(const ValueKey('book-view-calendar')));
    await _tap(tester, _previous);
    expect(_range(tester), '05/10/2026 – 04/11/2026');

    final container = ProviderScope.containerOf(
      tester.element(find.byType(BookBody)),
    );
    households.emit([
      testHousehold(id: testInviteHouseholdId, periodStartDay: 5),
    ]);
    await tester.pumpAndSettle();

    expect(container.read(bookSelectionProvider), const BookChoice());
    expect(_range(tester), '05/11/2026 – 04/12/2026');
  });

  testWidgets('expanded: the selector above the table, no switcher', (
    tester,
  ) async {
    final households = FakeHouseholdRepository.owner(
      testHousehold(periodStartDay: 5),
    );
    await pumpBook(tester, households: households, size: expandedSize);

    expect(find.byType(BookPeriodSelector), findsOneWidget);
    expect(find.byType(BookViewSwitcher), findsNothing);
    await _tap(tester, _previous);
    expect(_range(tester), '05/10/2026 – 04/11/2026');
    expect(find.byType(SummaryStrip), findsOneWidget);
  });
}
