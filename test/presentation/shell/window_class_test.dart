import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/shell/window_class.dart';

void main() {
  group('WindowClass.fromWidth', () {
    test('uses the Material 3 breakpoints 600 and 840', () {
      expect(WindowClass.fromWidth(0), WindowClass.compact);
      expect(WindowClass.fromWidth(360), WindowClass.compact);
      expect(WindowClass.fromWidth(599), WindowClass.compact);
      expect(WindowClass.fromWidth(599.9), WindowClass.compact);
      expect(WindowClass.fromWidth(600), WindowClass.medium);
      expect(WindowClass.fromWidth(839), WindowClass.medium);
      expect(WindowClass.fromWidth(839.9), WindowClass.medium);
      expect(WindowClass.fromWidth(840), WindowClass.expanded);
      expect(WindowClass.fromWidth(1280), WindowClass.expanded);
    });

    test('margins follow DESIGN margin, margin-tablet, margin-desktop', () {
      expect(WindowClass.compact.margin, 16);
      expect(WindowClass.medium.margin, 24);
      expect(WindowClass.expanded.margin, 32);
      expect(mediumMaxContentWidth, 680);
      expect(expandedMaxContentWidth, 1200);
    });
  });

  testWidgets('windowClassOf reads the current window width', (tester) async {
    final seen = <WindowClass>[];
    Widget probe(double width) => MediaQuery(
      data: MediaQueryData(size: Size(width, 800)),
      child: Builder(
        builder: (context) {
          seen.add(windowClassOf(context));
          return const SizedBox.shrink();
        },
      ),
    );

    await tester.pumpWidget(probe(360));
    await tester.pumpWidget(probe(700));
    await tester.pumpWidget(probe(1280));

    expect(seen, [
      WindowClass.compact,
      WindowClass.medium,
      WindowClass.expanded,
    ]);
  });
}
