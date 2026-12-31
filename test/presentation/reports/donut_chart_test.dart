import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/presentation/reports/category_chart.dart';
import 'package:our_money/presentation/reports/donut_chart.dart';

import '../../support/theme_harness.dart';
import '../theme/theme_golden_test.dart' show goldenPlatforms;

CategoryShare _row(String id, int amount) => CategoryShare(
  categoryId: id,
  amount: amount,
  slot: const ChartSlot(0),
  percent: amount > 0 ? amount : null,
);

List<String> _ids(List<CategoryShare> rows) => [
  for (final group in donutGroups(rows)) group.map((r) => r.id).join('+'),
];

void main() {
  test('rows under 3% go together, last, when there are two or more', () {
    expect(_ids([_row('a', 60), _row('b', 36), _row('c', 2), _row('d', 2)]), [
      'a',
      'b',
      'c+d',
    ]);
    // One small row stays as it is, and 3% is not small.
    expect(_ids([_row('a', 95), _row('b', 3), _row('c', 2)]), ['a', 'b', 'c']);
  });

  test('a row of 0 or less has no slice', () {
    expect(_ids([_row('a', 5), _row('b', 0), _row('c', -9)]), ['a']);
    expect(donutGroups([_row('c', -9)]), isEmpty);
  });

  test('the slice at a point: clockwise from the top, none in the hole or '
      'outside', () {
    const size = Size.square(200);
    int? at(double x, double y) =>
        donutSliceAt(Offset(x, y), size, 30, [25, 25, 50]);
    expect(at(150, 25), 0);
    expect(at(150, 175), 1);
    expect(at(10, 100), 2);
    expect(at(99, 10), 2);
    expect(at(101, 10), 0);
    expect(at(100, 100), isNull);
    expect(at(2, 2), isNull);
    expect(donutSliceAt(const Offset(10, 100), size, 30, []), isNull);
  });

  for (final brightness in Brightness.values) {
    testWidgets('donut with a chosen slice, ${brightness.name} golden', (
      tester,
    ) async {
      setUpTestView(tester, size: const Size(360, 440), brightness: brightness);
      const amounts = [40, 22, 14, 10, 7, 3, 2, 1, 1];
      await tester.pumpWidget(
        themedApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: CategoryChart(
                breakdown: CategoryBreakdown(
                  kind: CategoryKind.expense,
                  rows: [
                    for (final (place, amount) in amounts.indexed)
                      CategoryShare(
                        categoryId: 'Danh mục $place',
                        amount: amount * 100000,
                        percent: amount,
                        slot: chartSlotAt(place),
                      ),
                  ],
                ),
                tabLabel: 'Danh mục',
                currency: 'VND',
                language: AppLanguage.vi,
                nameOf: (id) => id,
                onRowTap: (_) {},
              ),
            ),
          ),
        ),
      );
      final donut = find.byKey(const ValueKey('reports-chart-donut'));
      // The small ones, last before the top.
      await tester.tapAt(tester.getTopLeft(donut) + const Offset(98, 20));
      await tester.pumpAndSettle();
      expect(find.text('Các mục nhỏ (3)'), findsOneWidget);
      expect(find.text('4%'), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/'
          'reports_donut_${brightness.name}.png',
        ),
      );
    }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
  }
}
