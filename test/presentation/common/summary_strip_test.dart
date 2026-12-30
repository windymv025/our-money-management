import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/theme_harness.dart';

Widget _strip({
  int income = 12500000,
  int expense = 8240000,
  int? carryOver,
  int? matchCount,
  bool inPeriod = true,
  AppLanguage language = AppLanguage.vi,
}) => Scaffold(
  body: Padding(
    padding: const EdgeInsets.all(16),
    child: SummaryStrip(
      income: income,
      expense: expense,
      currency: 'VND',
      language: language,
      carryOver: carryOver,
      matchCount: matchCount,
      inPeriod: inPeriod,
    ),
  ),
);

/// The text of [text] with a plain space for the non-breaking one.
String _d(Text text) => text.data!.replaceAll(' ', ' ');

/// The figure of the cell [key]: the last text in it.
Text _text(WidgetTester tester, String key) => tester
    .widgetList<Text>(
      find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(Text),
      ),
    )
    .last;

/// The totals strip of Story 4.13: three cells, one group for screen readers,
/// stacked from 130% of text size.
void main() {
  testWidgets('Thu, Chi and Còn lại in one row with their signs and colours', (
    tester,
  ) async {
    setUpTestView(tester);
    await tester.pumpWidget(themedApp(home: _strip()));

    expect(find.text('Thu'), findsOneWidget);
    expect(find.text('Chi'), findsOneWidget);
    expect(find.text('Còn lại'), findsOneWidget);
    // No dates: the period selector above the strip has them.
    expect(find.textContaining('2026'), findsNothing);
    final colors = AppColors.defaultLight;
    final income = _text(tester, 'summary-strip-income');
    final expense = _text(tester, 'summary-strip-expense');
    final remaining = _text(tester, 'summary-strip-remaining');
    expect(_d(income), '+12.500.000 ₫');
    expect(income.style!.color, colors.incomeText);
    expect(_d(expense), '−8.240.000 ₫');
    expect(expense.style!.color, colors.expenseText);
    expect(_d(remaining), '4.260.000 ₫');
    expect(remaining.style!.color, colors.onSurface);
    // One row: the three cells at the same height.
    final tops = [
      for (final key in const [
        'summary-strip-income',
        'summary-strip-expense',
        'summary-strip-remaining',
      ])
        tester.getTopLeft(find.byKey(ValueKey(key))).dy,
    ];
    expect(tops.toSet(), hasLength(1));
    final box = tester.getRect(
      find
          .descendant(
            of: find.byType(SummaryStrip),
            matching: find.byType(ConstrainedBox),
          )
          .first,
    );
    expect(box.height, greaterThanOrEqualTo(SummaryStripTokens.minHeight));
  });

  testWidgets('a negative remaining carries − in expense-text', (tester) async {
    setUpTestView(tester);
    await tester.pumpWidget(themedApp(home: _strip(income: 0, expense: 5000)));

    final remaining = _text(tester, 'summary-strip-remaining');
    expect(_d(remaining), '−5.000 ₫');
    expect(remaining.style!.color, AppColors.defaultLight.expenseText);
  });

  testWidgets('the carry-over is in Còn lại, never in Thu or Chi', (
    tester,
  ) async {
    setUpTestView(tester);
    await tester.pumpWidget(themedApp(home: _strip(carryOver: 600000)));

    expect(_d(_text(tester, 'summary-strip-income')), '+12.500.000 ₫');
    expect(_d(_text(tester, 'summary-strip-expense')), '−8.240.000 ₫');
    expect(_d(_text(tester, 'summary-strip-remaining')), '4.860.000 ₫');
  });

  testWidgets('the results: the title, "N Giao dịch khớp" and no carry-over', (
    tester,
  ) async {
    setUpTestView(tester);
    await tester.pumpWidget(themedApp(home: _strip(matchCount: 3)));

    expect(find.text('Tổng của kết quả'), findsOneWidget);
    expect(find.text('3 Giao dịch khớp'), findsOneWidget);
    expect(find.byKey(const ValueKey('scope-note')), findsOneWidget);

    await tester.pumpWidget(themedApp(home: _strip(matchCount: 0, income: 0)));
    expect(find.text('0 Giao dịch khớp'), findsOneWidget);
  });

  testWidgets('screen readers get one sentence, then the full scope', (
    tester,
  ) async {
    setUpTestView(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(themedApp(home: _strip()));

    expect(
      find.bySemanticsLabel(
        'Thu kỳ này 12.500.000 đồng, Chi kỳ này 8.240.000 đồng, '
        'Còn lại 4.260.000 đồng',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Không gồm Chuyển khoản nội bộ, trừ Chuyển khoản tính như Chi. '
        'Không gồm Tài khoản riêng của người khác.',
      ),
      findsOneWidget,
    );
    // The cells and the labels are not read apart.
    expect(find.bySemanticsLabel('Thu'), findsNothing);

    await tester.pumpWidget(themedApp(home: _strip(inPeriod: false)));
    expect(
      find.bySemanticsLabel(
        'Thu 12.500.000 đồng, Chi 8.240.000 đồng, Còn lại 4.260.000 đồng',
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(themedApp(home: _strip(matchCount: 2)));
    expect(
      find.bySemanticsLabel(
        'Tổng của kết quả, 2 Giao dịch khớp. Thu 12.500.000 đồng, '
        'Chi 8.240.000 đồng, Còn lại 4.260.000 đồng',
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  group('selectable Chi and Thu cells (Story 4.16)', () {
    Widget selectable(CategoryKind kind, ValueChanged<CategoryKind> onSelect) =>
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: SummaryStrip(
              income: 12500000,
              expense: 8240000,
              currency: 'VND',
              language: AppLanguage.vi,
              inPeriod: true,
              selectedKind: kind,
              onSelectKind: onSelect,
              kindKeyPrefix: 'reports-kind',
            ),
          ),
        );

    final income = find.byKey(const ValueKey('reports-kind-income'));
    final expense = find.byKey(const ValueKey('reports-kind-expense'));

    testWidgets('the chosen cell has a 3px primary bar and is read "đã '
        'chọn"; a tap chooses the other; Còn lại is not a button', (
      tester,
    ) async {
      setUpTestView(tester);
      final semantics = tester.ensureSemantics();
      final chosen = <CategoryKind>[];
      await tester.pumpWidget(
        themedApp(home: selectable(CategoryKind.expense, chosen.add)),
      );

      Color? bar(String key) =>
          (tester
                      .widget<DecoratedBox>(
                        find.byKey(ValueKey('$key-indicator')),
                      )
                      .decoration
                  as BoxDecoration)
              .color;
      final colors = AppColors.defaultLight;
      expect(bar('reports-kind-expense'), colors.primary);
      expect(bar('reports-kind-income'), Colors.transparent);
      expect(
        tester
            .getSize(
              find.byKey(const ValueKey('reports-kind-expense-indicator')),
            )
            .height,
        SummaryStripTokens.selectableIndicatorHeight,
      );
      expect(tester.getSize(expense).height, greaterThanOrEqualTo(48));
      expect(tester.getSemantics(expense).label, 'Chi, đã chọn 8.240.000 đồng');
      expect(tester.getSemantics(income).label, 'Thu 12.500.000 đồng');
      expect(find.bySemanticsLabel('Còn lại 4.260.000 đồng'), findsOneWidget);

      await tester.tap(income);
      await tester.tap(expense);
      expect(chosen, [CategoryKind.income, CategoryKind.expense]);
      semantics.dispose();
    });

    testWidgets('stacked at 130%, both cells can still be chosen', (
      tester,
    ) async {
      setUpTestView(tester, size: const Size(360, 800), textScale: 1.3);
      final chosen = <CategoryKind>[];
      await tester.pumpWidget(
        themedApp(home: selectable(CategoryKind.expense, chosen.add)),
      );

      await tester.tap(income);
      expect(chosen, [CategoryKind.income]);
      expect(
        tester.getTopLeft(income).dy,
        lessThan(tester.getTopLeft(expense).dy),
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('English reads the same way', (tester) async {
    setUpTestView(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      themedApp(
        home: _strip(language: AppLanguage.en),
        locale: const Locale('en'),
      ),
    );

    expect(find.text('Income'), findsOneWidget);
    expect(find.text('Expense'), findsOneWidget);
    expect(find.text('Remaining'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('^Income this period 12,500,000')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  for (final width in [320.0, 360.0, 600.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('${width.toInt()} wide at ${(scale * 100).round()}% text: '
          'stacked from 130%, no figure cut', (tester) async {
        setUpTestView(tester, size: Size(width, 800), textScale: scale);
        await tester.pumpWidget(
          themedApp(
            home: _strip(
              income: 123456789000,
              expense: 98765432100,
              matchCount: 5,
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        final rects = [
          for (final key in const [
            'summary-strip-income',
            'summary-strip-expense',
            'summary-strip-remaining',
          ])
            tester.getRect(find.byKey(ValueKey(key))),
        ];
        for (final rect in rects) {
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(width));
        }
        if (scale >= SummaryStripTokens.stackAtScale) {
          // Three lines, one under the other.
          expect(rects[1].top, greaterThan(rects[0].top));
          expect(rects[2].top, greaterThan(rects[1].top));
        } else {
          expect(rects[1].top, rects[0].top);
          expect(rects[2].top, rects[0].top);
        }
      });
    }
  }
}
