import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/presentation/shell/fab_record.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/theme_harness.dart';

void main() {
  late List<int> tabs;
  late int records;
  late int bodyTaps;

  Future<void> pumpBar(
    WidgetTester tester, {
    int currentIndex = 0,
    bool withRecord = true,
  }) async {
    tabs = [];
    records = 0;
    bodyTaps = 0;
    setUpTestView(tester, size: const Size(360, 800));
    await tester.pumpWidget(
      themedApp(
        home: Scaffold(
          extendBody: true,
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => bodyTaps++,
            child: const SizedBox.expand(),
          ),
          bottomNavigationBar: AppBottomNav(
            currentIndex: currentIndex,
            onTabSelected: tabs.add,
            onRecord: withRecord ? () => records++ : null,
          ),
        ),
      ),
    );
  }

  testWidgets('each tab reports its index, also when selected', (tester) async {
    await pumpBar(tester, currentIndex: 1);

    for (final label in ['Trang chủ', 'Sổ', 'Báo cáo', 'Tài khoản']) {
      await tester.tap(find.text(label));
    }

    expect(tabs, [0, 1, 2, 3]);
    expect(records, 0);
  });

  testWidgets('the raised part of [+] above the bar can be tapped', (
    tester,
  ) async {
    await pumpBar(tester);
    final fab = find.descendant(
      of: find.byType(FabRecord),
      matching: find.byType(InkWell),
    );
    final barTop = tester.getTopLeft(find.byType(AppBottomNav)).dy;
    final fabTopCenter = tester.getRect(fab).topCenter;
    expect(fabTopCenter.dy, moreOrLessEquals(barTop));

    await tester.tapAt(fabTopCenter + const Offset(0, 3));
    await tester.tapAt(tester.getCenter(fab));

    expect(records, 2);
    expect(bodyTaps, 0);
  });

  testWidgets('taps beside the raised [+] reach the content behind', (
    tester,
  ) async {
    await pumpBar(tester);
    final barTop = tester.getTopLeft(find.byType(AppBottomNav)).dy;

    // The transparent strip the raised button needs, left of the button.
    await tester.tapAt(Offset(20, barTop + 2));

    expect(bodyTaps, 1);
    expect(records, 0);
    expect(tabs, isEmpty);
  });

  group('without onRecord', () {
    testWidgets('four equal items and no [+]', (tester) async {
      await pumpBar(tester, withRecord: false);

      expect(find.byType(FabRecord), findsNothing);
      final labels = ['Trang chủ', 'Sổ', 'Báo cáo', 'Tài khoản'];
      final items = [
        for (final label in labels)
          find
              .ancestor(of: find.text(label), matching: find.byType(InkWell))
              .first,
      ];
      final widths = [for (final item in items) tester.getSize(item).width];
      for (final width in widths) {
        expect(width, moreOrLessEquals(widths.first));
      }
      final xs = [for (final item in items) tester.getCenter(item).dx];
      expect(xs, orderedEquals([...xs]..sort()));
      // Each item takes a quarter of the bar's inner width.
      expect(
        xs[1] - xs[0],
        moreOrLessEquals((360 - 2 * AppSpacing.spaceSm) / 4),
      );
    });

    testWidgets('each tab still reports its index', (tester) async {
      await pumpBar(tester, currentIndex: 2, withRecord: false);

      for (final label in ['Trang chủ', 'Sổ', 'Báo cáo', 'Tài khoản']) {
        await tester.tap(find.text(label));
      }

      expect(tabs, [0, 1, 2, 3]);
    });

    testWidgets('screen readers go Trang chủ, Sổ, Báo cáo, Tài khoản', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpBar(tester, withRecord: false);

      const bar = [
        'Trang chủ, tab 1 trên 4',
        'Sổ, tab 2 trên 4',
        'Báo cáo, tab 3 trên 4',
        'Tài khoản, tab 4 trên 4',
      ];
      final order = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          if (bar.contains(node.label) &&
              node.getSemanticsData().hasAction(SemanticsAction.tap))
            node.label,
      ];
      expect(order, bar);
      expect(find.bySemanticsLabel('Ghi Giao dịch'), findsNothing);
      semantics.dispose();
    });

    testWidgets('keeps no strip above the bar: taps there reach the content', (
      tester,
    ) async {
      await pumpBar(tester);
      final withRecordHeight = tester.getSize(find.byType(AppBottomNav)).height;

      await pumpBar(tester, withRecord: false);
      final bar = find.byType(AppBottomNav);
      expect(tester.getSize(bar).height, lessThan(withRecordHeight));
      // Just above the bar, in the middle where [+] would be.
      final barTop = tester.getTopLeft(bar).dy;
      await tester.tapAt(Offset(180, barTop - 4));

      expect(bodyTaps, 1);
      expect(tabs, isEmpty);
    });
  });
}
