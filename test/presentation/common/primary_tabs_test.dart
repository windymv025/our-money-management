import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/common/primary_tabs.dart';

import '../../support/theme_harness.dart';

void main() {
  Widget tabs(String selected, ValueChanged<String> onSelect) =>
      PrimaryTabs<String>(
        keyPrefix: 'demo',
        tabs: const [
          PrimaryTabItem('a', 'Một', 'a'),
          PrimaryTabItem('b', 'Hai', 'b'),
          PrimaryTabItem('c', 'Ba', 'c'),
        ],
        selected: selected,
        onSelect: onSelect,
      );

  testWidgets('the selected tab has the indicator and is read as selected; '
      'another tab switches', (tester) async {
    final picked = <String>[];
    setUpTestView(tester);
    await tester.pumpWidget(
      themedApp(home: Scaffold(body: tabs('a', picked.add))),
    );
    expect(find.byKey(const ValueKey('demo-tab-indicator')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('demo-tab-indicator'))).height,
      primaryTabIndicatorHeight,
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('demo-tab-a'))).height,
      greaterThanOrEqualTo(48),
    );
    await tester.tap(find.byKey(const ValueKey('demo-tab-a')));
    await tester.tap(find.byKey(const ValueKey('demo-tab-c')));
    expect(picked, ['c']);
  });
}
