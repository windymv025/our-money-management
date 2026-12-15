import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_elevation.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/theme_harness.dart';

Widget _row(String key) => SizedBox(
  key: ValueKey(key),
  height: 60,
  child: Align(
    alignment: Alignment.centerLeft,
    child: Semantics(
      button: true,
      label: key,
      excludeSemantics: true,
      child: Text(key),
    ),
  ),
);

Widget _group({bool header = true, int rows = 3}) => Scaffold(
  body: Padding(
    padding: const EdgeInsets.all(16),
    child: DayGroup(
      header: header
          ? DayGroupHeader(
              day: CalendarDay(2026, 11, 24),
              today: CalendarDay(2026, 11, 24),
              income: 5000000,
              expense: 392000,
              currency: 'VND',
              language: AppLanguage.vi,
            )
          : null,
      rows: [for (var i = 0; i < rows; i++) _row('row-$i')],
    ),
  ),
);

Finder get _dividers => find.byKey(const ValueKey('day-group-divider'));

/// The block of one day of Story 4.13: surface, corners, shadow, hairlines.
void main() {
  testWidgets('the block: surface-container-lowest, rounded.lg, a hairline and '
      'the level-1 shadow (light)', (tester) async {
    setUpTestView(tester);
    await tester.pumpWidget(themedApp(home: _group()));

    final box = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(DayGroup),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final decoration = box.decoration as BoxDecoration;
    expect(decoration.color, AppColors.defaultLight.surfaceContainerLowest);
    expect(decoration.borderRadius, BorderRadius.circular(AppRadius.lg));
    expect(
      decoration.border,
      Border.all(color: AppColors.defaultLight.outlineVariant),
    );
    expect(decoration.boxShadow, AppElevation.light.level1);
    // The rows are clipped to the corners.
    expect(
      find.descendant(
        of: find.byType(DayGroup),
        matching: find.byType(ClipRRect),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'dark: the same card layer as light (Calm Layers) and no shadow',
    (tester) async {
      setUpTestView(tester, brightness: Brightness.dark);
      await tester.pumpWidget(themedApp(home: _group()));

      final box = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(DayGroup),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      final decoration = box.decoration as BoxDecoration;
      expect(decoration.color, AppColors.defaultDark.surfaceContainerLowest);
      expect(decoration.boxShadow, isEmpty);
    },
  );

  testWidgets('a hairline between two rows only: none under the heading, none '
      'after the last row', (tester) async {
    setUpTestView(tester);
    await tester.pumpWidget(themedApp(home: _group()));

    expect(_dividers, findsNWidgets(2));
    final first = tester.getRect(find.byKey(const ValueKey('row-0')));
    final second = tester.getRect(find.byKey(const ValueKey('row-1')));
    final third = tester.getRect(find.byKey(const ValueKey('row-2')));
    final lines = [
      for (final line in _dividers.evaluate())
        tester.getRect(find.byElementPredicate((e) => e == line)),
    ]..sort((a, b) => a.top.compareTo(b.top));
    expect(lines.first.top, moreOrLessEquals(first.bottom, epsilon: 0.5));
    expect(lines.last.top, moreOrLessEquals(second.bottom, epsilon: 0.5));
    expect(lines.last.bottom, lessThanOrEqualTo(third.top + 0.5));
    // 1px, starting 64 from the start edge of the block, to its end.
    final block = tester.getRect(find.byType(DayGroup));
    for (final line in lines) {
      expect(line.height, DayGroupTokens.dividerHeight);
      expect(line.left, moreOrLessEquals(block.left + 64, epsilon: 0.5));
      expect(line.right, moreOrLessEquals(block.right, epsilon: 0.5));
    }
    // The heading is above the first row, with no line between them.
    expect(
      tester.getRect(find.byType(DayGroupHeader)).bottom,
      moreOrLessEquals(first.top, epsilon: 0.5),
    );
    // The line is outline-variant.
    final color = tester.widget<ColoredBox>(_dividers.first).color;
    expect(color, AppColors.defaultLight.outlineVariant);
  });

  testWidgets('without a heading (Home): only the rows and their hairlines', (
    tester,
  ) async {
    setUpTestView(tester);
    await tester.pumpWidget(themedApp(home: _group(header: false, rows: 2)));

    expect(find.byType(DayGroupHeader), findsNothing);
    expect(_dividers, findsOneWidget);
    await tester.pumpWidget(themedApp(home: _group(header: false, rows: 1)));
    expect(_dividers, findsNothing);
  });

  testWidgets('the hairlines are decoration: not read, no focus', (
    tester,
  ) async {
    setUpTestView(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(themedApp(home: _group()));

    for (final divider in _dividers.evaluate()) {
      expect(
        find.ancestor(
          of: find.byElementPredicate((e) => e == divider),
          matching: find.byType(ExcludeSemantics),
        ),
        findsWidgets,
      );
    }
    // Only the heading and the three rows are items.
    expect(find.bySemanticsLabel('row-0'), findsOneWidget);
    expect(find.bySemanticsLabel('row-2'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(DayGroup), matching: find.byType(Focus)),
      findsNothing,
    );
    semantics.dispose();
  });
}
