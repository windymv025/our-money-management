import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/contrast.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';
import '../../support/theme_harness.dart';

/// The block of one day in dark mode (Story 4.20): `surface-container`, one
/// step above the page, and readable text on it in every free colour theme.
void main() {
  final frontmatter = readDesignFrontmatter();
  final components = frontmatter['components'] as YamlMap;

  AppColors colorsOf(ColorTheme theme, Brightness brightness) {
    final base = brightness == Brightness.dark
        ? AppColors.dark
        : AppColors.light;
    return base.withColorScheme(colorSchemeFor(theme.scheme, brightness));
  }

  test('the dark surfaces match the frontmatter', () {
    final group = components['day-group'] as YamlMap;
    final row = components['transaction-row'] as YamlMap;
    final header = components['day-group-header'] as YamlMap;
    expect(group['background'], '{colors.surface-container-lowest}');
    expect(group['backgroundDark'], '{colors.surface-container}');
    expect(group['pageSeparationMinDark'], 1.12);
    expect(row['selectedBackground'], '{colors.surface-container}');
    expect(row['selectedBackgroundDark'], '{colors.surface-container-high}');
    expect(header['hoverBackground'], '{colors.surface-container-low}');
    expect(header['pressedBackground'], '{colors.surface-container-low}');
    expect(header['hoverBackgroundDark'], '{colors.surface-container-high}');
    expect(header['pressedBackgroundDark'], '{colors.surface-container-high}');
    expect(group['headerDivider'], 'none');
  });

  group('luminance ratio block / page in dark mode', () {
    for (final theme in colorThemes.where((theme) => !theme.paid)) {
      test(theme.name, () {
        final colors = colorsOf(theme, Brightness.dark);
        final ratio = contrastRatio(colors.surfaceContainer, colors.surface);
        expect(ratio, greaterThanOrEqualTo(1.12));
      });
    }
  });

  group('text on the dark block', () {
    for (final theme in colorThemes.where((theme) => !theme.paid)) {
      test(theme.name, () {
        final colors = colorsOf(theme, Brightness.dark);
        final block = colors.surfaceContainer;
        for (final (name, text) in [
          ('on-surface', colors.onSurface),
          ('on-surface-variant', colors.onSurfaceVariant),
          ('income-text', colors.incomeText),
          ('expense-text', colors.expenseText),
        ]) {
          expect(
            contrastRatio(text, block),
            greaterThanOrEqualTo(4.5),
            reason: name,
          );
        }
        // The weekday chip of a day heading.
        expect(
          contrastRatio(
            colors.onSurfaceVariant,
            colors.surfaceContainerHighest,
          ),
          greaterThanOrEqualTo(4.5),
          reason: 'weekday chip',
        );
        // A selected row and a hovered heading are one step up.
        expect(
          contrastRatio(colors.onSurface, colors.surfaceContainerHigh),
          greaterThanOrEqualTo(4.5),
          reason: 'selected row',
        );
      });
    }
  });

  Widget block() => Scaffold(
    body: DayGroup(
      header: DayGroupHeader(
        day: CalendarDay(2026, 11, 24),
        today: CalendarDay(2026, 11, 24),
        income: 5000000,
        expense: 392000,
        currency: 'VND',
        language: AppLanguage.vi,
      ),
      rows: const [SizedBox(height: 60)],
    ),
  );

  Color? blockColor(WidgetTester tester) =>
      (tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: find.byType(DayGroup),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration)
          .color;

  testWidgets('dark: the block is surface-container, light is unchanged', (
    tester,
  ) async {
    setUpTestView(tester, brightness: Brightness.dark);
    await tester.pumpWidget(themedApp(home: block()));
    expect(blockColor(tester), AppColors.defaultDark.surfaceContainer);
    expect(
      blockColor(tester),
      isNot(AppColors.defaultDark.surfaceContainerLowest),
    );

    setUpTestView(tester);
    await tester.pumpWidget(themedApp(home: block()));
    await tester.pumpAndSettle();
    expect(blockColor(tester), AppColors.defaultLight.surfaceContainerLowest);
  });

  testWidgets('the selected row and the heading hover step up from the block '
      'in dark mode only', (tester) async {
    Future<(Color, Color, Color)> read(Brightness brightness) async {
      setUpTestView(tester, brightness: brightness);
      late Color selected;
      late Color state;
      late Color background;
      await tester.pumpWidget(
        themedApp(
          home: Builder(
            builder: (context) {
              selected = dayGroupSelectedBackground(context);
              state = dayGroupHeaderStateBackground(context);
              background = dayGroupBackground(context);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      return (background, selected, state);
    }

    final dark = AppColors.defaultDark;
    expect(await read(Brightness.dark), (
      dark.surfaceContainer,
      dark.surfaceContainerHigh,
      dark.surfaceContainerHigh,
    ));
    final light = AppColors.defaultLight;
    expect(await read(Brightness.light), (
      light.surfaceContainerLowest,
      light.surfaceContainer,
      light.surfaceContainerLow,
    ));
  });
}
