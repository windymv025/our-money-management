import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/presentation/shell/fab_record.dart';

import '../../support/theme_harness.dart';

void main() {
  late List<int> tabs;
  late int records;
  late int bodyTaps;

  Future<void> pumpBar(WidgetTester tester, {int currentIndex = 0}) async {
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
            onRecord: () => records++,
          ),
        ),
      ),
    );
  }

  testWidgets('each tab reports its index, also when selected', (tester) async {
    await pumpBar(tester, currentIndex: 1);

    for (final label in ['Trang chủ', 'Sổ', 'Báo cáo', 'Hộ']) {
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
}
