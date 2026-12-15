import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/reports/reports_screen.dart';
import 'package:our_money/presentation/reports/trend_providers.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/reports_menu.dart';
import '../../support/shell_harness.dart';

final Finder _body = find.byType(ReportsBody);
final Finder _tab = find.byKey(const ValueKey('trend-tab'));
final Finder _summary = find.byKey(const ValueKey('trend-summary'));
final Finder _toggle = find.byKey(const ValueKey('trend-toggle'));
final Finder _chip = find.byKey(const ValueKey('trend-category-chip'));
final Finder _previous = find.byKey(const ValueKey('trend-period-previous'));
final Finder _next = find.byKey(const ValueKey('trend-period-next'));

Finder _legend(String name) => find.byKey(ValueKey('trend-legend-$name'));

Finder _primary(String name) => find.byKey(ValueKey('reports-tab-$name'));

String _money(int minor, {AppLanguage language = AppLanguage.vi}) =>
    formatMoney(vnd(minor), language);

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  TestLedger? ledger,
  Locale locale = const Locale('vi'),
  double textScale = 1,
  Size size = tallCompactSize,
}) async {
  await pumpBook(
    tester,
    location: '/reports',
    ledger: ledger,
    locale: locale,
    textScale: textScale,
    size: size,
    households: FakeHouseholdRepository.owner(testHousehold(periodStartDay: 5)),
  );
  return ProviderScope.containerOf(tester.element(_body));
}

Future<void> _show(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _show(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openTrend(WidgetTester tester) => _tap(tester, _primary('trend'));

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  testWidgets('the tab opens on the 6 periods ending at the current one: '
      'title, summary, legend with the values of the period, months', (
    tester,
  ) async {
    await _pump(tester);
    await _openTrend(tester);

    expect(_tab, findsOneWidget);
    expect(
      tester.getSemantics(_primary('trend')).label,
      'Xu hướng, tab 2 trên 3, đã chọn',
    );
    expect(_text(tester, 'trend-period'), 'Kỳ 11/2026');
    expect(_text(tester, 'trend-period-range'), '05/06/2026 – 04/12/2026');
    expect(_text(tester, 'trend-title'), vi.trendTitle);
    expect(
      tester.widget<Text>(_summary).data,
      vi.trendSummaryHighestExpense('05/11', '04/12', _money(395300)),
    );
    expect(find.byKey(const ValueKey('trend-bars')), findsOneWidget);
    for (final month in ['06', '07', '08', '09', '10', '11']) {
      expect(find.text(month), findsOneWidget);
    }
    // Thu, Chi and Còn lại of the period chosen, as text.
    expect(
      find.descendant(
        of: _legend('income'),
        matching: find.text(_money(5000000)),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _legend('expense'),
        matching: find.text(_money(395300)),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _legend('remaining'),
        matching: find.text(_money(4604700)),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('trend-category-chip')), findsNothing);
    expect(find.text(vi.reportsAdjustmentsExcluded), findsNothing);
  });

  testWidgets('‹ › move the window one period; switching tabs keeps it', (
    tester,
  ) async {
    await _pump(tester);
    await _openTrend(tester);

    await _tap(tester, _previous);
    expect(_text(tester, 'trend-period'), 'Kỳ 10/2026');
    expect(_text(tester, 'trend-period-range'), '05/05/2026 – 04/11/2026');
    // No expense in the 6 periods before the transactions.
    expect(tester.widget<Text>(_summary).data, vi.trendSummaryNoExpense);
    expect(
      find.descendant(of: _legend('income'), matching: find.text(_money(0))),
      findsOneWidget,
    );

    await _tap(tester, _primary('report'));
    expect(_tab, findsNothing);
    await _openTrend(tester);
    expect(_text(tester, 'trend-period'), 'Kỳ 10/2026');

    await _tap(tester, _next);
    expect(_text(tester, 'trend-period'), 'Kỳ 11/2026');
    await _tap(tester, _next);
    expect(_text(tester, 'trend-period'), 'Kỳ 12/2026');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the table: a row per period, newest first, and back to the '
      'chart', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    await _openTrend(tester);

    expect(find.text(vi.reportsShowTable), findsOneWidget);
    await _tap(tester, _toggle);
    expect(find.byKey(const ValueKey('trend-table')), findsOneWidget);
    expect(find.byKey(const ValueKey('trend-bars')), findsNothing);
    expect(find.text(vi.reportsShowChart), findsOneWidget);
    for (final label in [
      '2026-06',
      '2026-07',
      '2026-08',
      '2026-09',
      '2026-10',
      '2026-11',
    ]) {
      expect(find.byKey(ValueKey('trend-row-$label')), findsOneWidget);
    }
    final row = find.byKey(const ValueKey('trend-row-2026-11'));
    expect(
      find.descendant(of: row, matching: find.text(_money(5000000))),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.text(_money(395300))),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.text(_money(4604700))),
      findsOneWidget,
    );
    expect(tester.getSemantics(row).label, startsWith('05/11 – 04/12: Thu '));
    // Newest first.
    expect(
      tester.getTopLeft(row).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('trend-row-2026-10'))).dy,
      ),
    );

    await _tap(tester, _toggle);
    expect(find.byKey(const ValueKey('trend-bars')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the adjustments switch applies to the tab and shows its '
      'note', (tester) async {
    await _pump(tester);
    await _openTrend(tester);

    await toggleReportsAdjustments(tester);
    expect(find.byKey(const ValueKey('period-card-note')), findsOneWidget);
    expect(find.text(vi.reportsAdjustmentsExcluded), findsOneWidget);
    expect(
      ProviderScope.containerOf(tester.element(_tab))
          .read(trendViewProvider)!
          .excludeAdjustments,
      isTrue,
    );

    await toggleReportsAdjustments(tester);
    expect(find.byKey(const ValueKey('trend-adjustments-note')), findsNothing);
  });

  testWidgets('"Xem xu hướng" under a category row opens its trend with a '
      'chip; the cross removes the filter', (tester) async {
    await _pump(tester);
    final trend = find.byKey(const ValueKey('reports-trend-$bookFoodId'));
    // A row with subcategories shows the button once it is open.
    expect(trend, findsNothing);
    await _tap(
      tester,
      find.byKey(const ValueKey('reports-category-$bookFoodId')),
    );
    expect(trend, findsOneWidget);

    await _tap(tester, trend);
    expect(_tab, findsOneWidget);
    expect(
      find.descendant(of: _chip, matching: find.text('Ăn uống')),
      findsOneWidget,
    );
    expect(_text(tester, 'trend-title'), vi.trendTitleCategory('Ăn uống'));
    // An expense category: only Chi, no Thu, no Còn lại.
    expect(_legend('expense'), findsOneWidget);
    expect(_legend('income'), findsNothing);
    expect(_legend('remaining'), findsNothing);
    expect(
      tester.widget<Text>(_summary).data,
      vi.trendSummaryHighestExpense('05/11', '04/12', _money(392000)),
    );

    // The filter stays while the tab is switched.
    await _tap(tester, _primary('report'));
    await _openTrend(tester);
    expect(_chip, findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('trend-category-clear')));
    expect(_chip, findsNothing);
    expect(_legend('income'), findsOneWidget);
    expect(_legend('remaining'), findsOneWidget);
    expect(
      ProviderScope.containerOf(tester.element(_tab))
          .read(reportsTrendCategoryProvider),
      isNull,
    );
  });

  testWidgets('a row without subcategories has the button at once; an income '
      'category shows only Thu', (tester) async {
    await _pump(tester);
    await _tap(tester, find.byKey(const ValueKey('reports-kind-income')));
    final trend = find.byKey(const ValueKey('reports-trend-$bookSalaryId'));
    expect(trend, findsOneWidget);

    await _tap(tester, trend);
    expect(_legend('income'), findsOneWidget);
    expect(_legend('expense'), findsNothing);
    expect(_legend('remaining'), findsNothing);
    expect(
      tester.widget<Text>(_summary).data,
      vi.trendSummaryHighestIncome('05/11', '04/12', _money(5000000)),
    );
    await _tap(tester, _toggle);
    final row = find.byKey(const ValueKey('trend-row-2026-11'));
    expect(
      find.descendant(of: row, matching: find.text(_money(5000000))),
      findsOneWidget,
    );
    // Only one amount column: the period and Thu.
    expect(
      find.descendant(of: row, matching: find.text(_money(0))),
      findsNothing,
    );
  });

  testWidgets('the session choices set the window and the filter of the view', (
    tester,
  ) async {
    final container = await _pump(tester);
    container.read(trendPeriodChoiceProvider.notifier).step(-2);
    container.read(reportsTrendCategoryProvider.notifier).select(bookFoodId);
    expect(container.read(trendPeriodChoiceProvider), isNotNull);
    expect(container.read(reportsTrendCategoryProvider), bookFoodId);
    expect(container.read(trendViewProvider)!.selected.label, '2026-09');
    expect(
      container.read(trendViewProvider)!.points.first.period.start,
      DateTime.utc(2026, 4, 5),
    );
  });

  for (final locale in const [Locale('vi'), Locale('en')]) {
    testWidgets('200% text at 360 px ($locale): nothing overflows, chart and '
        'table, with a long category name', (tester) async {
      await _pump(
        tester,
        textScale: 2,
        size: compactSize,
        locale: locale,
        ledger: TestLedger(
          LedgerSnapshot(
            accounts: bookAccounts,
            categories: [
              ...bookCategories,
              category(
                'cat-long',
                name: 'Chi phí sinh hoạt hằng ngày của cả gia đình',
                sortOrder: 5,
              ),
            ],
            transactions: [
              bookExpense,
              bookIncome,
              expense(
                'tx-long',
                amount: vnd(123456789000),
                categoryId: 'cat-long',
                account: owned(bookWalletId),
                occurredOn: bookToday,
              ),
            ],
          ),
        ),
      );
      await _openTrend(tester);
      expect(tester.takeException(), isNull);
      await _tap(tester, _toggle);
      expect(tester.takeException(), isNull);
      await _tap(tester, _toggle);

      final container = ProviderScope.containerOf(tester.element(_tab));
      container.read(reportsTrendCategoryProvider.notifier).select('cat-long');
      await tester.pumpAndSettle();
      expect(_chip, findsOneWidget);
      expect(tester.takeException(), isNull);
      await _tap(tester, _toggle);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('S17 compact light golden (Story 19.5)', (tester) async {
    await _pump(tester, size: compactSize);
    await _openTrend(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/reports_trend_compact.png',
      ),
    );
  }, skip: !{'linux', 'windows'}.contains(Platform.operatingSystem));
}
