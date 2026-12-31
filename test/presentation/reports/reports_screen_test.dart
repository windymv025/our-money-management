import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/home/period_card.dart';
import 'package:our_money/presentation/import_export/export_sheet.dart';
import 'package:our_money/presentation/reports/reports_providers.dart';
import 'package:our_money/presentation/reports/reports_screen.dart';
import 'package:our_money/presentation/shell/window_class.dart';

import '../../support/book_harness.dart';
import '../../support/fake_file_sharer.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/reports_menu.dart';
import '../../support/shell_harness.dart';

/// The space between an amount and its symbol.
const String _nbsp = ' ';

/// The expense category "Đi lại", not in [bookCategories].
const String _travelId = 'cat-travel';

final Finder _body = find.byType(ReportsBody);
final Finder _summary = find.byKey(const ValueKey('reports-summary'));
final Finder _chart = find.byKey(const ValueKey('reports-chart'));
final Finder _donut = find.byKey(const ValueKey('reports-chart-donut'));
final Finder _middle = find.byKey(const ValueKey('reports-chart-middle'));
final Finder _table = find.byKey(const ValueKey('reports-chart-table'));
final Finder _toggle = find.byKey(const ValueKey('reports-chart-toggle'));
final Finder _chartSummary = find.byKey(
  const ValueKey('reports-chart-summary'),
);
final Finder _breakdownTabs = find.byKey(const ValueKey('reports-breakdown'));
final Finder _kindSwitch = find.byKey(const ValueKey('reports-kind'));
final Finder _empty = find.byKey(const ValueKey('reports-empty'));
final Finder _kindEmpty = find.byKey(const ValueKey('reports-kind-empty'));
final Finder _previous = find.byKey(const ValueKey('reports-period-previous'));
final Finder _label = find.byKey(const ValueKey('reports-period-label'));
final Finder _income = find.byKey(const ValueKey('reports-kind-income'));
final Finder _expense = find.byKey(const ValueKey('reports-kind-expense'));

/// The row of category [id].
Finder _row(String id) => find.byKey(ValueKey('reports-category-$id'));

/// The line [id] under the row of [parentId].
Finder _line(String parentId, String id) =>
    find.byKey(ValueKey('reports-subcategory-$parentId-$id'));

Finder _inside(Finder parent, Finder matching) =>
    find.descendant(of: parent, matching: matching);

/// The range the selector shows.
String _range(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey('reports-period-range')))
    .data!;

/// The line under the range.
/// The reports of a household with periods from day 5 (the matrix period
/// 05/11–04/12/2026) and [ledger] (by default the matrix day).
Future<
  ({
    FakeHouseholdRepository households,
    ProviderContainer container,
    GoRouter router,
  })
>
_pump(
  WidgetTester tester, {
  TestLedger? ledger,
  Locale locale = const Locale('vi'),
  Size size = tallCompactSize,
  double textScale = 1,
  bool subcategoriesEnabled = true,
  HouseholdRole role = HouseholdRole.owner,
  FakeFileSharer? fileSharer,
  Brightness brightness = Brightness.light,
}) async {
  final households = FakeHouseholdRepository.owner(
    testHousehold(
      periodStartDay: 5,
      subcategoriesEnabled: subcategoriesEnabled,
      role: role,
    ),
  );
  final router = await pumpBook(
    tester,
    location: '/reports',
    ledger: ledger,
    households: households,
    locale: locale,
    size: size,
    textScale: textScale,
    fileSharer: fileSharer,
    brightness: brightness,
  );
  return (
    households: households,
    container: ProviderScope.containerOf(tester.element(_body)),
    router: router,
  );
}

/// Scrolls [finder] into the middle of the view (never under a bar), taps
/// it and lets the app settle.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _show(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Scrolls [finder] into the middle of the view.
Future<void> _show(WidgetTester tester, Finder finder) async {
  // The rows of the lists are built lazily: scroll until the row exists.
  if (finder.evaluate().isEmpty) {
    final scrollable = find
        .descendant(
          of: find.byKey(const ValueKey('reports-body')),
          matching: find.byType(Scrollable),
        )
        .first;
    // From the top: a widget above the window is not built either.
    tester.state<ScrollableState>(scrollable).position.jumpTo(0);
    await tester.pump();
    await tester.scrollUntilVisible(finder, 300, scrollable: scrollable);
  }
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
}

/// The ledger of [bookAccounts], [bookCategories] and "Đi lại" with
/// [transactions].
LedgerSnapshot _ledger(List<Transaction> transactions) => LedgerSnapshot(
  accounts: bookAccounts,
  categories: [
    ...bookCategories,
    category(_travelId, name: 'Đi lại', sortOrder: 2),
  ],
  transactions: transactions,
);

/// An expense of [amount] ₫ on [categoryId] today.
Transaction _expenseOf(String id, int amount, String categoryId) => expense(
  id,
  amount: vnd(amount),
  categoryId: categoryId,
  account: owned(bookWalletId),
  occurredOn: bookToday,
  occurredAt: localAt(bookToday, 8),
  createdBy: 'test-uid',
);

/// Since Story 4.13 there is no line under the range of the selector.
final Finder _noCaption = find.byKey(const ValueKey('reports-period-caption'));

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  testWidgets('first open: "Báo cáo" selected, the other two tappable, the '
      'current period, "Tóm tắt" with the card and its two '
      'scope lines, the adjustments switch off, then the four breakdown tabs '
      'and Danh mục · Chi with the chart and the rows', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);

    expect(
      tester.getSemantics(find.byKey(const ValueKey('reports-tab-report'))),
      isSemantics(label: 'Báo cáo, tab 1 trên 3, đã chọn', isSelected: true),
    );
    // Stories 10.1 and 10.3: "Xu hướng" and "Ngân sách" can be tapped.
    expect(
      tester.getSemantics(find.byKey(const ValueKey('reports-tab-trend'))),
      isSemantics(
        label: 'Xu hướng, tab 2 trên 3',
        isSelected: false,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.byKey(const ValueKey('reports-tab-budget'))),
      isSemantics(
        label: 'Ngân sách, tab 3 trên 3',
        isSelected: false,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('reports-tab-report'))).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester
          .getSize(find.byKey(const ValueKey('reports-tab-indicator')))
          .height,
      primaryTabIndicatorHeight,
    );

    expect(_range(tester), '05/11/2026 – 04/12/2026');
    expect(_noCaption, findsNothing);
    final card = tester.widget<SummaryStrip>(_summary);
    expect(card.income, 5000000);
    expect(card.expense, 395300);
    expect(card.inPeriod, isTrue);
    expect(find.text(vi.scopeNoteLine), findsOneWidget);

    // "Tóm tắt" is only a screen reader heading since Story 4.16.
    expect(find.text(vi.reportsSummaryHeading), findsNothing);
    expect(
      tester.getSemantics(find.bySemanticsLabel(vi.reportsSummaryHeading)),
      isSemantics(label: vi.reportsSummaryHeading, isHeader: true),
    );
    // "Biểu đồ" is a screen reader heading only too.
    expect(find.text(vi.reportsChartHeading), findsNothing);
    expect(
      tester.getSemantics(find.bySemanticsLabel(vi.reportsChartHeading)),
      isSemantics(label: vi.reportsChartHeading, isHeader: true),
    );
    for (final heading in const ['Chi tiết theo Danh mục']) {
      expect(
        tester.getSemantics(find.text(heading)),
        isSemantics(isHeader: true),
        reason: heading,
      );
    }
    // Top to bottom: tabs, summary, breakdown tabs, Chi · Thu, chart, rows.
    final ys = [
      tester.getTopLeft(find.byKey(const ValueKey('reports-tab-report'))).dy,
      tester.getTopLeft(_label).dy,
      tester.getTopLeft(_summary).dy,
      tester.getTopLeft(_breakdownTabs).dy,
      tester.getTopLeft(_chart).dy,
      tester.getTopLeft(_row(bookFoodId)).dy,
    ];
    expect(ys, orderedEquals([...ys]..sort()));

    // The ⋮ menu of the top bar has the adjustments item, unchecked.
    expect(find.byKey(const ValueKey('reports-adjustments')), findsNothing);
    expect(await reportsAdjustmentsChecked(tester), isFalse);
    expect(find.byKey(const ValueKey('period-card-note')), findsNothing);

    // Danh mục · Tài khoản tiền · Quỹ · Người tạo, every one usable.
    final tabs = [
      for (final tab in ReportsTab.values)
        find.byKey(ValueKey('reports-breakdown-${tab.name}')),
    ];
    final xs = [for (final tab in tabs) tester.getTopLeft(tab).dx];
    expect(xs, orderedEquals([...xs]..sort()));
    expect(
      tester.getSemantics(tabs.first),
      isSemantics(
        label: vi.segmentedControlSelectedSpoken(
          vi.reportsBreakdownCategory,
          1,
          tabs.length,
        ),
        isSelected: true,
      ),
    );
    for (final (index, label) in [
      vi.reportsBreakdownAccount,
      vi.reportsBreakdownFund,
      vi.reportsBreakdownCreator,
    ].indexed) {
      expect(
        tester.getSemantics(tabs[index + 1]),
        isSemantics(
          label: vi.segmentedControlItemSpoken(label, index + 2, tabs.length),
          isButton: true,
          isSelected: false,
          hasTapAction: true,
        ),
      );
    }
    // Chi · Thu are the two cells of the strip, Chi chosen (Story 4.16).
    expect(
      tester.getSemantics(_expense),
      isSemantics(
        label:
            '${vi.summaryStripKindSelected(vi.categoryKindExpense)} '
            '395.300 đồng',
        isButton: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(_income),
      isSemantics(
        label: '${vi.categoryKindIncome} 5.000.000 đồng',
        isButton: true,
        isSelected: false,
        hasTapAction: true,
      ),
    );
    expect(_kindSwitch, findsNothing);

    // The expense rows, largest first.
    expect(
      tester.getTopLeft(_row(bookFoodId)).dy,
      lessThan(tester.getTopLeft(_row(bookFeeCategoryId)).dy),
    );
    expect(_inside(_row(bookFoodId), find.text('Ăn uống')), findsOneWidget);
    expect(
      _inside(_row(bookFoodId), find.text('−392.000$_nbsp₫')),
      findsOneWidget,
    );
    expect(_inside(_row(bookFoodId), find.text('99%')), findsOneWidget);
    expect(
      _inside(_row(bookFoodId), find.text('1 Danh mục con')),
      findsOneWidget,
    );
    expect(
      _inside(_row(bookFeeCategoryId), find.text('−3.300$_nbsp₫')),
      findsOneWidget,
    );
    expect(_inside(_row(bookFeeCategoryId), find.text('1%')), findsOneWidget);
    expect(_row(bookSalaryId), findsNothing);
    expect(tester.getSize(_row(bookFoodId)).height, greaterThanOrEqualTo(64));

    expect(_inside(_chart, find.text('Chi theo Danh mục')), findsOneWidget);
    expect(_inside(_chart, find.text('−395.300$_nbsp₫')), findsOneWidget);
    expect(
      tester.widget<Text>(_chartSummary).data,
      'Chi lớn nhất: Ăn uống 392.000$_nbsp₫, 99%',
    );
    expect(
      tester.getSemantics(_chartSummary).label,
      'Chi lớn nhất: Ăn uống 392.000 đồng, 99%',
    );
    expect(tester.getSize(_donut).height, greaterThanOrEqualTo(16));
    expect(_empty, findsNothing);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('360 × 800 at 100% text: the figures come first and the chart '
      'starts in the upper half (Story 4.16)', (tester) async {
    await _pump(tester, size: compactSize);

    // Tabs → selector → strip with its scope note → segmented tabs → chart.
    final ys = [
      tester.getTopLeft(find.byKey(const ValueKey('reports-tab-report'))).dy,
      tester.getTopLeft(_label).dy,
      tester.getTopLeft(_summary).dy,
      tester.getTopLeft(find.byKey(const ValueKey('scope-note'))).dy,
      tester.getTopLeft(_breakdownTabs).dy,
      tester.getTopLeft(_chart).dy,
    ];
    expect(ys, orderedEquals([...ys]..sort()));
    // The chart starts in the upper half of the phone: under the app bar
    // (76), the tabs, selector, strip with its note and the segments, which
    // at their minimum sizes already end at y = 383, so y = 320 is out of
    // reach; the largest height here is the spec's residual risk.
    expect(ys.last, lessThanOrEqualTo(400));
    // No card, no switch, no separate Chi · Thu switch.
    expect(find.byType(PeriodCard), findsNothing);
    expect(find.byType(SwitchListTile), findsNothing);
    expect(_kindSwitch, findsNothing);
  });

  testWidgets('Thu: the income rows, its summary line; Chi again', (
    tester,
  ) async {
    await _pump(tester);

    await _tap(tester, _income);

    expect(_row(bookFoodId), findsNothing);
    expect(
      _inside(_row(bookSalaryId), find.text('+5.000.000$_nbsp₫')),
      findsOneWidget,
    );
    expect(_inside(_row(bookSalaryId), find.text('100%')), findsOneWidget);
    expect(_inside(_chart, find.text('Thu theo Danh mục')), findsOneWidget);
    expect(
      tester.widget<Text>(_chartSummary).data,
      'Thu lớn nhất: Lương 5.000.000$_nbsp₫, 100%',
    );
    // The card does not change.
    expect(tester.widget<SummaryStrip>(_summary).expense, 395300);

    await _tap(tester, _expense);
    expect(_row(bookFoodId), findsOneWidget);
    expect(_row(bookSalaryId), findsNothing);
  });

  testWidgets('"Xem dạng bảng" puts a table of the rows in place of the '
      'bar, each row one item; "Xem dạng biểu đồ" brings the bar back', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    expect(_table, findsNothing);
    expect(_inside(_toggle, find.text(vi.reportsShowTable)), findsOneWidget);
    expect(
      _inside(_toggle, find.byIcon(Symbols.table_chart_rounded)),
      findsOneWidget,
    );

    await _tap(tester, _toggle);

    expect(_donut, findsNothing);
    expect(_table, findsOneWidget);
    expect(_inside(_toggle, find.text(vi.reportsShowChart)), findsOneWidget);
    for (final heading in [
      vi.reportsBreakdownCategory,
      vi.reportsTableAmount,
      vi.reportsTableShare,
    ]) {
      expect(_inside(_table, find.text(heading)), findsOneWidget);
    }
    final food = find.byKey(const ValueKey('reports-chart-row-$bookFoodId'));
    expect(tester.getSemantics(food).label, 'Ăn uống, Chi 392.000 đồng, 99%');
    expect(
      tester
          .getSemantics(
            find.byKey(const ValueKey('reports-chart-row-$bookFeeCategoryId')),
          )
          .label,
      'Phí, Chi 3.300 đồng, 1%',
    );

    await _tap(tester, _toggle);
    expect(_table, findsNothing);
    expect(_donut, findsOneWidget);
    semantics.dispose();
  });

  testWidgets('tapping a row with subcategories opens and closes them; '
      'screen readers hear "đã gập" / "đã mở"; a row without them is not a '
      'button', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    final food = _row(bookFoodId);

    expect(
      tester.getSemantics(food),
      isSemantics(
        label: 'Ăn uống, 1 Danh mục con, Chi 392.000 đồng, 99%, đã gập',
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(
      _inside(food, find.byIcon(Symbols.expand_more_rounded)),
      findsOneWidget,
    );
    expect(_line(bookFoodId, bookMarketId), findsNothing);

    await _tap(tester, food);

    expect(
      tester.getSemantics(food).label,
      'Ăn uống, 1 Danh mục con, Chi 392.000 đồng, 99%, đã mở',
    );
    expect(
      _inside(food, find.byIcon(Symbols.expand_less_rounded)),
      findsOneWidget,
    );
    final market = _line(bookFoodId, bookMarketId);
    expect(_inside(market, find.text('Đi chợ')), findsOneWidget);
    expect(_inside(market, find.text('−392.000$_nbsp₫')), findsOneWidget);
    expect(tester.getSemantics(market).label, 'Đi chợ: Chi 392.000 đồng');
    // Indented under its row.
    expect(
      tester.getTopLeft(_inside(market, find.text('Đi chợ'))).dx,
      greaterThan(
        tester.getTopLeft(_inside(food, find.text('Ăn uống'))).dx - 1,
      ),
    );

    await _tap(tester, food);
    expect(_line(bookFoodId, bookMarketId), findsNothing);

    final fee = _row(bookFeeCategoryId);
    expect(
      tester.getSemantics(fee),
      isSemantics(
        label: 'Phí, Chi 3.300 đồng, 1%',
        isButton: false,
        hasTapAction: false,
      ),
    );
    expect(
      _inside(fee, find.byIcon(Symbols.expand_more_rounded)),
      findsNothing,
    );
    semantics.dispose();
  });

  testWidgets('an open row closes again when the range or Chi · Thu '
      'changes', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    final food = _row(bookFoodId);
    final market = _line(bookFoodId, bookMarketId);

    await _tap(tester, food);
    expect(market, findsOneWidget);
    await _tap(tester, _previous);
    await _tap(tester, find.byKey(const ValueKey('reports-period-next')));
    expect(market, findsNothing);
    expect(tester.getSemantics(food).label, endsWith('đã gập'));

    await _tap(tester, food);
    expect(market, findsOneWidget);
    await _tap(tester, _income);
    await _tap(tester, _expense);
    expect(market, findsNothing);
    expect(tester.getSemantics(food).label, endsWith('đã gập'));
    semantics.dispose();
  });

  testWidgets('another kind from a range without today keeps to that '
      'range: Năm, ‹ to 2025, then Tháng (Kỳ) is the first period of 2025', (
    tester,
  ) async {
    await _pump(tester);

    await _tap(tester, _label);
    await _tap(tester, find.byKey(const ValueKey('reports-range-year')));
    await _tap(tester, _previous);
    expect(_range(tester), '05/01/2025 – 04/01/2026');

    await _tap(tester, _label);
    await _tap(tester, find.byKey(const ValueKey('reports-range-period')));
    expect(_range(tester), '05/01/2025 – 04/02/2025');
    expect(_noCaption, findsNothing);
  });

  testWidgets("Tuần follows the household's first day of the week, and "
      'moves at once when it changes', (tester) async {
    final households = FakeHouseholdRepository.owner(
      testHousehold(periodStartDay: 5, weekStartDay: DateTime.sunday),
    );
    await pumpBook(
      tester,
      location: '/reports',
      households: households,
      size: tallCompactSize,
    );

    await _tap(tester, _label);
    await _tap(tester, find.byKey(const ValueKey('reports-range-week')));
    // Today, 24/11/2026, is a Tuesday.
    expect(_range(tester), '22/11/2026 – 28/11/2026');

    households.emit([testHousehold(periodStartDay: 5)]);
    await tester.pumpAndSettle();
    expect(_range(tester), '23/11/2026 – 29/11/2026');
  });

  testWidgets('"Ngân sách" opens the budget tab, "Báo cáo" brings the reports '
      'back with the range the user chose; "Xu hướng" opens the trend', (
    tester,
  ) async {
    await _pump(tester);
    await _tap(tester, _previous);
    final range = _range(tester);

    await _tap(tester, find.byKey(const ValueKey('reports-tab-budget')));
    expect(find.byKey(const ValueKey('budget-tab')), findsOneWidget);
    expect(_summary, findsNothing);
    expect(_breakdownTabs, findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('reports-tab-budget')),
        matching: find.byKey(const ValueKey('reports-tab-indicator')),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('reports-tab-trend')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('budget-tab')), findsNothing);
    expect(find.byKey(const ValueKey('trend-tab')), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('reports-tab-report')));
    expect(find.byKey(const ValueKey('budget-tab')), findsNothing);
    expect(_range(tester), range);
    expect(_summary, findsOneWidget);
  });

  testWidgets('in English: "Ăn uống, 1 subcategory, Expense 392,000 dong, '
      '99%, collapsed"', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, locale: const Locale('en'));

    expect(
      tester
          .getSemantics(find.byKey(const ValueKey('reports-tab-trend')))
          .label,
      'Trends, tab 2 of 3',
    );
    expect(
      tester.getSemantics(_row(bookFoodId)).label,
      'Ăn uống, 1 subcategory, Expense 392,000 dong, 99%, collapsed',
    );
    await _tap(tester, _row(bookFoodId));
    expect(
      tester.getSemantics(_row(bookFoodId)).label,
      'Ăn uống, 1 subcategory, Expense 392,000 dong, 99%, expanded',
    );
    expect(
      tester.getSemantics(_line(bookFoodId, bookMarketId)).label,
      'Đi chợ: Expense 392,000 dong',
    );
    expect(find.text('Details by Category'), findsOneWidget);
    expect(
      tester.widget<Text>(_chartSummary).data,
      'Largest expense: Ăn uống ₫392,000, 99%',
    );
    semantics.dispose();
  });

  testWidgets(
    'tapping a slice says it in the middle; the middle opens its row',
    (tester) async {
      await _pump(tester, size: compactSize);
      expect(_line(bookFoodId, bookMarketId), findsNothing);

      await _show(tester, _donut);
      // The middle does nothing while no slice is chosen.
      await tester.tapAt(tester.getCenter(_donut));
      await tester.pumpAndSettle();
      expect(_line(bookFoodId, bookMarketId), findsNothing);

      // "Ăn uống" takes 99% of the ring, so its left side too.
      final slice =
          tester.getCenter(_donut) -
          Offset(tester.getSize(_donut).width / 2 - 20, 0);
      await tester.tapAt(slice);
      await tester.pumpAndSettle();
      for (final text in ['Ăn uống', '−392.000$_nbsp₫', '99%']) {
        expect(_inside(_middle, find.text(text)), findsOneWidget, reason: text);
      }
      expect(_line(bookFoodId, bookMarketId), findsNothing);

      // Again: back to the total.
      await tester.tapAt(slice);
      await tester.pumpAndSettle();
      expect(_inside(_middle, find.text('Chi')), findsOneWidget);
      expect(_inside(_middle, find.text('−395.300$_nbsp₫')), findsOneWidget);

      await tester.tapAt(slice);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(_donut));
      await tester.pumpAndSettle();

      expect(_line(bookFoodId, bookMarketId), findsOneWidget);
      final view = tester.getRect(find.byType(Scaffold).first);
      final row = tester.getRect(_row(bookFoodId));
      expect(row.top, greaterThanOrEqualTo(view.top));
      expect(row.bottom, lessThanOrEqualTo(view.bottom));
    },
  );

  testWidgets('a category that adds up to less than 0: signed "+", no '
      'percent; the others add up to 100%', (tester) async {
    await _pump(
      tester,
      ledger: TestLedger(
        _ledger([
          bookExpense,
          bookIncome,
          bookTransfer,
          bookFee,
          _expenseOf('tx-back', -20000, _travelId),
        ]),
      ),
    );

    final travel = _row(_travelId);
    expect(_inside(travel, find.text('+20.000$_nbsp₫')), findsOneWidget);
    expect(_inside(travel, find.textContaining('%')), findsNothing);
    expect(_inside(_row(bookFoodId), find.text('99%')), findsOneWidget);
    expect(_inside(_row(bookFeeCategoryId), find.text('1%')), findsOneWidget);
    // Last, under the others.
    expect(
      tester.getTopLeft(_row(bookFeeCategoryId)).dy,
      lessThan(tester.getTopLeft(travel).dy),
    );
    expect(tester.widget<SummaryStrip>(_summary).expense, 375300);
  });

  testWidgets('an expense on the parent itself: "Chỉ Ăn uống" under it', (
    tester,
  ) async {
    await _pump(
      tester,
      ledger: TestLedger(
        _ledger([bookExpense, _expenseOf('tx-own', 100000, bookFoodId)]),
      ),
    );
    expect(
      _inside(_row(bookFoodId), find.text('−492.000$_nbsp₫')),
      findsOneWidget,
    );
    expect(
      _inside(_row(bookFoodId), find.text('1 Danh mục con')),
      findsOneWidget,
    );

    await _tap(tester, _row(bookFoodId));
    final own = _line(bookFoodId, 'own');
    expect(_inside(own, find.text('Chỉ Ăn uống')), findsOneWidget);
    expect(_inside(own, find.text('−100.000$_nbsp₫')), findsOneWidget);
    expect(
      tester.getTopLeft(_line(bookFoodId, bookMarketId)).dy,
      lessThan(tester.getTopLeft(own).dy),
    );
  });

  testWidgets('subcategories off: "Ăn uống" whole, no chevron, no lines', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, subcategoriesEnabled: false);

    final food = _row(bookFoodId);
    expect(_inside(food, find.text('−392.000$_nbsp₫')), findsOneWidget);
    expect(
      _inside(food, find.byIcon(Symbols.expand_more_rounded)),
      findsNothing,
    );
    expect(_inside(food, find.text('1 Danh mục con')), findsNothing);
    expect(
      tester.getSemantics(food),
      isSemantics(
        label: 'Ăn uống, Chi 392.000 đồng, 99%',
        isButton: false,
        hasTapAction: false,
      ),
    );
    semantics.dispose();
  });

  testWidgets('a range with only a transfer: the card at 0 and "Không có '
      'Giao dịch trong khoảng này", no tabs, chart or rows; the range still '
      'changes', (tester) async {
    await _pump(tester, ledger: TestLedger(bookLedger([bookTransfer])));

    final card = tester.widget<SummaryStrip>(_summary);
    expect(card.income, 0);
    expect(card.expense, 0);
    expect(_empty, findsOneWidget);
    expect(find.text(vi.reportsEmptyTitle), findsOneWidget);
    expect(_breakdownTabs, findsNothing);
    expect(_kindSwitch, findsNothing);
    expect(_chart, findsNothing);
    expect(find.text(vi.reportsChartHeading), findsNothing);
    expect(find.text('Chi tiết theo Danh mục'), findsNothing);

    await _tap(tester, _previous);
    expect(_range(tester), '05/10/2026 – 04/11/2026');
    expect(_empty, findsOneWidget);
  });

  testWidgets('income only: Chi says "Không có khoản Chi trong khoảng này", '
      'no chart; Thu has its rows', (tester) async {
    await _pump(tester, ledger: TestLedger(bookLedger([bookIncome])));

    expect(_empty, findsNothing);
    expect(_chart, findsNothing);
    expect(find.text(vi.reportsChartHeading), findsNothing);
    expect(tester.widget<Text>(_kindEmpty).data, vi.bookSummaryNoExpense);
    expect(find.text('Chi tiết theo Danh mục'), findsOneWidget);

    await _tap(tester, _income);
    expect(_kindEmpty, findsNothing);
    expect(_row(bookSalaryId), findsOneWidget);
    expect(_chart, findsOneWidget);
  });

  testWidgets('expense only: Thu says "Không có khoản Thu trong khoảng '
      'này"', (tester) async {
    await _pump(tester, ledger: TestLedger(bookLedger([bookExpense])));

    await _tap(tester, _income);
    expect(tester.widget<Text>(_kindEmpty).data, vi.reportsNoIncome);
    expect(_chart, findsNothing);
  });

  testWidgets('a row of exactly 0: no chart (no row above 0), the row '
      'without a percent', (tester) async {
    await _pump(
      tester,
      ledger: TestLedger(
        _ledger([
          _expenseOf('a', 10000, _travelId),
          _expenseOf('b', -10000, _travelId),
        ]),
      ),
    );

    expect(_chart, findsNothing);
    expect(find.text(vi.reportsChartHeading), findsNothing);
    expect(_inside(_row(_travelId), find.text('0$_nbsp₫')), findsOneWidget);
    expect(_inside(_row(_travelId), find.textContaining('%')), findsNothing);
  });

  testWidgets('‹ and the sheet change only the range of the reports: the '
      'period before, then Năm, then a cancelled Tuỳ chọn; the book keeps '
      'its range', (tester) async {
    final (:container, households: _, router: _) = await _pump(tester);

    await _tap(tester, _previous);
    expect(_range(tester), '05/10/2026 – 04/11/2026');
    expect(tester.widget<SummaryStrip>(_summary).expense, 0);

    await _tap(tester, _label);
    expect(find.byKey(const ValueKey('reports-range-period')), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('reports-range-year')));
    expect(_range(tester), '05/01/2026 – 04/01/2027');
    expect(_noCaption, findsNothing);
    expect(tester.widget<SummaryStrip>(_summary).expense, 395300);
    expect(tester.widget<SummaryStrip>(_summary).inPeriod, isFalse);

    await _tap(tester, _label);
    await _tap(tester, find.byKey(const ValueKey('reports-range-custom')));
    final picker = find.byType(DateRangePickerDialog);
    expect(picker, findsOneWidget);
    await tester.tap(
      find.descendant(of: picker, matching: find.byIcon(Symbols.close_rounded)),
    );
    await tester.pumpAndSettle();
    expect(_range(tester), '05/01/2026 – 04/01/2027');

    expect(container.read(bookSelectionProvider), const BookChoice());
  });

  testWidgets('Tuỳ chọn: the days chosen, then › moves by their number; a '
      'sheet closed without a choice keeps the range', (tester) async {
    await _pump(tester);

    await _tap(tester, _label);
    await _tap(tester, find.byKey(const ValueKey('reports-range-custom')));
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
      material.formatCompactDate(DateTime(2026, 11, 24)),
    );
    await _tap(tester, find.text(material.okButtonLabel));

    expect(_range(tester), '10/11/2026 – 24/11/2026');
    expect(tester.widget<SummaryStrip>(_summary).expense, 395300);

    await _tap(tester, find.byKey(const ValueKey('reports-period-next')));
    expect(_range(tester), '25/11/2026 – 09/12/2026');
    expect(tester.widget<SummaryStrip>(_summary).expense, 0);

    // The sheet closed without a choice: the same range.
    await _tap(tester, _label);
    expect(find.byKey(const ValueKey('reports-range-week')), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reports-range-week')), findsNothing);
    expect(_range(tester), '25/11/2026 – 09/12/2026');
  });

  testWidgets('Thu and the range stay when the user goes to Home and back; '
      'another household: the default again', (tester) async {
    final semantics = tester.ensureSemantics();
    final (:households, :container, :router) = await _pump(tester);
    await _tap(tester, _income);
    await _tap(tester, _label);
    await _tap(tester, find.byKey(const ValueKey('reports-range-year')));

    router.go('/home');
    await tester.pumpAndSettle();
    router.go('/reports');
    await tester.pumpAndSettle();

    expect(_range(tester), '05/01/2026 – 04/01/2027');
    expect(
      container.read(reportsSelectionProvider).categoryKind,
      CategoryKind.income,
    );
    expect(tester.getSemantics(_income), isSemantics(isSelected: true));

    households.emit([
      testHousehold(id: testInviteHouseholdId, periodStartDay: 5),
    ]);
    await tester.pumpAndSettle();
    expect(container.read(reportsSelectionProvider), const ReportsChoice());
    expect(_range(tester), '05/11/2026 – 04/12/2026');
    semantics.dispose();
  });

  testWidgets('a viewer sees the same reports', (tester) async {
    await _pump(tester, role: HouseholdRole.viewer);

    expect(tester.widget<SummaryStrip>(_summary).expense, 395300);
    expect(_row(bookFoodId), findsOneWidget);
    expect(_chart, findsOneWidget);
  });

  testWidgets('expanded: the content at most 680 wide, centred', (
    tester,
  ) async {
    await _pump(tester, size: tallExpandedSize);

    final content = tester.getRect(_summary);
    final scroll = tester.getRect(find.byKey(const ValueKey('reports-body')));
    expect(content.width, mediumMaxContentWidth);
    expect(
      content.left - scroll.left,
      moreOrLessEquals(scroll.right - content.right),
    );
    expect(tester.takeException(), isNull);
  });

  for (final locale in const [Locale('vi'), Locale('en')]) {
    testWidgets('200% text at 360 px ($locale): nothing overflows, names and '
        'amounts stack, nothing shrinks', (tester) async {
      const longName = 'Chi phí sinh hoạt hằng ngày của cả gia đình';
      await _pump(
        tester,
        size: compactSize,
        textScale: 2,
        locale: locale,
        ledger: TestLedger(
          LedgerSnapshot(
            accounts: bookAccounts,
            categories: [
              ...bookCategories,
              category('cat-long', name: longName, sortOrder: 5),
            ],
            transactions: [
              bookExpense,
              bookIncome,
              bookTransfer,
              bookFee,
              _expenseOf('tx-long', 123456789000, 'cat-long'),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);

      await _tap(tester, _row(bookFoodId));
      await _tap(tester, _toggle);
      expect(_table, findsOneWidget);
      final row = _row('cat-long');
      await _show(tester, row);
      final name = _inside(row, find.text(longName));
      final amount = _inside(row, find.textContaining('123'));
      expect(
        tester.getBottomLeft(name).dy,
        lessThanOrEqualTo(tester.getTopLeft(amount).dy),
      );
      // Only the figures of the strip scale down.
      expect(
        _inside(_body, find.byType(FittedBox)).evaluate().length,
        _inside(_summary, find.byType(FittedBox)).evaluate().length,
      );
      final scrollable = find
          .descendant(
            of: find.byKey(const ValueKey('reports-body')),
            matching: find.byType(Scrollable),
          )
          .first;
      for (var i = 0; i < 12; i++) {
        await tester.drag(scrollable, const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('"Xuất" opens the export sheet on the range of the reports, '
      'not the book, and the file uses it (Story 5.1)', (tester) async {
    final sharer = FakeFileSharer();
    await _pump(tester, fileSharer: sharer);
    await _tap(tester, _previous);
    expect(_range(tester), '05/10/2026 – 04/11/2026');

    // In the ⋮ menu "Tuỳ chọn báo cáo" (Story 4.16).
    expect(
      tester
          .widget<PopupMenuButton<Object?>>(
            find.byKey(const ValueKey('reports-more')),
          )
          .tooltip,
      vi.reportsOptions,
    );
    await openReportsMenu(tester);
    final export = find.byKey(const ValueKey('reports-export'));
    expect(
      find.descendant(of: export, matching: find.text(vi.exportTitle)),
      findsOne,
    );
    await tester.tap(export);
    await tester.pumpAndSettle();

    expect(find.byType(ExportSheet), findsOneWidget);
    // JSON only from Settings (Story 5.2).
    expect(find.byKey(const ValueKey('export-format-json')), findsNothing);
    expect(find.text('Xuất Excel · 05/10 – 04/11/2026'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('export-run')));
    await tester.pumpAndSettle();

    expect(
      sharer.shares.single.single.name,
      'ourmoney-2026-10-05_2026-11-04.xlsx',
    );
  });

  testWidgets('a viewer has "Xuất" and the adjustments item too', (
    tester,
  ) async {
    await _pump(tester, role: HouseholdRole.viewer);
    await openReportsMenu(tester);

    expect(find.byKey(const ValueKey('reports-export')), findsOneWidget);
    expect(find.byKey(const ValueKey('reports-adjustments')), findsOneWidget);
  });

  testWidgets('no household: no "Xuất"', (tester) async {
    await pumpShell(
      tester,
      location: '/reports',
      households: FakeHouseholdRepository.none(),
    );

    expect(find.byKey(const ValueKey('reports-more')), findsNothing);
  });

  testWidgets('the ledger on its first load: the skeleton', (tester) async {
    await pumpBook(
      tester,
      location: '/reports',
      ledger: TestLedger(bookLedger(), loaded: false),
      settle: false,
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('book-skeleton')), findsOneWidget);
    expect(_summary, findsNothing);
  });

  for (final (name, brightness, scale) in [
    ('reports_category_compact', Brightness.light, 1.0),
    ('reports_category_compact_dark', Brightness.dark, 1.0),
    ('reports_category_compact_200', Brightness.light, 2.0),
  ]) {
    testWidgets('S16 compact golden $name (Story 4.16)', (tester) async {
      await _pump(
        tester,
        size: compactSize,
        brightness: brightness,
        textScale: scale,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
      );
    }, skip: !{'linux', 'windows'}.contains(Platform.operatingSystem));
  }
}
