import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/contrast.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/design_md.dart';

/// Light-mode pairs below their threshold on purpose (DESIGN.md › Colors ›
/// "Giới hạn đã chấp nhận"); colour is never the only signal there.
const Set<(String, String)> acceptedLightLimits = {
  ('income', 'surface-container-lowest'),
  ('income', 'surface-container-high'),
  ('expense', 'surface-container-high'),
  ('pending', 'pending-container'),
};

/// Light rows of DESIGN.md with `primary` whose written ratio is still the one
/// of the tone 40 of the key colours (6.46 on white). Since DESIGN O-13 the
/// default theme keeps its seed `#223A5E` (11.44 on white), so the measured
/// ratio is higher than the one written; the row's threshold still has to
/// hold. DESIGN.md should rewrite these three rows.
const Set<(String, String)> staleKeepPrimaryRows = {
  ('primary', 'surface'),
  ('on-primary', 'primary'),
  ('surface', 'primary'),
};

Color _resolve(AppColors colors, String token, {required bool dark}) {
  if (!dark) return colors[token];
  expect(token, endsWith(darkTokenSuffix), reason: 'dark table uses -dark');
  return colors[token.substring(0, token.length - darkTokenSuffix.length)];
}

void main() {
  group('contrastRatio', () {
    test('follows the WCAG 2.x formula', () {
      const black = Color(0xFF000000);
      const white = Color(0xFFFFFFFF);
      expect(contrastRatio(black, white), closeTo(21, 1e-9));
      expect(contrastRatio(white, white), closeTo(1, 1e-9));
      expect(contrastRatio(white, black), contrastRatio(black, white));
      expect(relativeLuminance(white), closeTo(1, 1e-9));
      expect(relativeLuminance(black), 0);
      // #777777 is the classic 4.48:1 grey on white.
      expect(
        contrastRatio(const Color(0xFF777777), white),
        closeTo(4.48, 0.005),
      );
    });
  });

  final tables = readContrastTables();

  test('DESIGN.md has 38 light rows and 39 dark rows', () {
    expect(tables.light, hasLength(38));
    expect(tables.dark, hasLength(39));
  });

  for (final (name, rows, colors, dark) in [
    ('light', tables.light, AppColors.light, false),
    ('dark', tables.dark, AppColors.dark, true),
  ]) {
    group('$name contrast table', () {
      for (final row in rows) {
        test('${row.foreground} on ${row.background}', () {
          final ratio = contrastRatio(
            _resolve(colors, row.foreground, dark: dark),
            _resolve(colors, row.background, dark: dark),
          );

          if (!dark &&
              staleKeepPrimaryRows.contains((row.foreground, row.background))) {
            expect(ratio, greaterThanOrEqualTo(row.ratio), reason: row.source);
          } else {
            expect(ratio, closeTo(row.ratio, 0.01), reason: row.source);
          }
          if (row.passes) {
            expect(ratio, greaterThanOrEqualTo(row.threshold));
          } else {
            expect(dark, isFalse, reason: 'every dark pair passes');
            expect(ratio, lessThan(row.threshold));
            expect(
              acceptedLightLimits,
              contains((row.foreground, row.background)),
              reason: 'a failing pair must be an accepted limit',
            );
          }
        });
      }
    });
  }

  test('exactly the four accepted light limits fail', () {
    final failing = {
      for (final row in tables.light)
        if (!row.passes) (row.foreground, row.background),
    };
    expect(failing, acceptedLightLimits);
    expect(tables.dark.where((row) => !row.passes), isEmpty);
  });

  // Story 1.11: every pair DESIGN marks "pass" must pass in every theme the
  // user can choose, light and dark. The pairs DESIGN accepts as limits (the
  // Income and Expense icons, Pending) hold semantic colours only on the
  // theme's surfaces, so they are left out, as in the table above.
  for (final theme in colorThemes) {
    for (final (name, rows, base, dark, brightness) in [
      ('light', tables.light, AppColors.light, false, Brightness.light),
      ('dark', tables.dark, AppColors.dark, true, Brightness.dark),
    ]) {
      group('${theme.name} $name contrast', () {
        final colors = base.withColorScheme(
          colorSchemeFor(theme.scheme, brightness),
        );
        for (final row in rows.where((row) => row.passes)) {
          test('${row.foreground} on ${row.background}', () {
            final ratio = contrastRatio(
              _resolve(colors, row.foreground, dark: dark),
              _resolve(colors, row.background, dark: dark),
            );
            expect(
              ratio,
              greaterThanOrEqualTo(row.threshold),
              reason: row.source,
            );
          });
        }
      });
    }
  }

  // Story 4.13: the pairs of the totals strip, the scope note and the hairline
  // of the day block, in every theme, light and dark.
  for (final theme in colorThemes) {
    for (final brightness in Brightness.values) {
      test('${theme.name} ${brightness.name}: strip, scope note and day '
          'block contrast', () {
        final base = brightness == Brightness.light
            ? AppColors.light
            : AppColors.dark;
        final colors = base.withColorScheme(
          colorSchemeFor(theme.scheme, brightness),
        );
        for (final (name, foreground, background, minimum) in [
          (
            'strip label',
            colors.onSurfaceVariant,
            colors.surfaceContainerLow,
            4.5,
          ),
          ('strip Thu', colors.incomeText, colors.surfaceContainerLow, 4.5),
          (
            'strip Chi and a negative Còn lại',
            colors.expenseText,
            colors.surfaceContainerLow,
            4.5,
          ),
          ('strip Còn lại', colors.onSurface, colors.surfaceContainerLow, 4.5),
          // Story 4.16: the bar under the chosen Chi or Thu cell.
          (
            'selected cell bar of the strip',
            colors.primary,
            colors.surfaceContainerLow,
            3.0,
          ),
          ('scope note text', colors.onSurfaceVariant, colors.surface, 4.5),
          (
            'scope note text on a card',
            colors.onSurfaceVariant,
            colors.surfaceContainerLowest,
            4.5,
          ),
          ('info icon', colors.onSurfaceVariant, colors.surface, 3.0),
          (
            'row meta on the day block',
            colors.onSurfaceVariant,
            colors.surfaceContainerLowest,
            4.5,
          ),
          (
            'row amount on the day block',
            colors.expenseText,
            colors.surfaceContainerLowest,
            4.5,
          ),
          (
            'the hairline is seen on the day block',
            colors.outlineVariant,
            colors.surfaceContainerLowest,
            1.1,
          ),
        ]) {
          expect(
            contrastRatio(foreground, background),
            greaterThanOrEqualTo(minimum),
            reason: '$name in ${theme.name} ${brightness.name}',
          );
        }
      });
    }
  }

  test('the meaning tokens do not change with the theme', () {
    for (final theme in colorThemes) {
      final colors = AppColors.light.withColorScheme(
        colorSchemeFor(theme.scheme, Brightness.light),
      );
      for (final key in const [
        'income',
        'income-text',
        'expense',
        'expense-text',
        'transfer',
        'pending',
        'error',
        'chart-1',
        'scrim',
        'secondary',
      ]) {
        expect(
          colors[key],
          AppColors.light[key],
          reason: '$key in ${theme.name}',
        );
      }
    }
  });

  // Story 4.14: the count badge of the filter button, `on-primary` on
  // `primary`, in every theme, light and dark.
  for (final theme in colorThemes) {
    for (final brightness in Brightness.values) {
      test('${theme.name} ${brightness.name}: the filter badge contrast', () {
        final base = brightness == Brightness.light
            ? AppColors.light
            : AppColors.dark;
        final colors = base.withColorScheme(
          colorSchemeFor(theme.scheme, brightness),
        );
        expect(
          contrastRatio(colors.onPrimary, colors.primary),
          greaterThanOrEqualTo(4.5),
        );
      });
    }
  }

  // The group headings of the settings lists (`settings-row`
  // `groupHeaderColor`) are `primary` on the screen background.
  group('settings group heading, primary on the screen', () {
    for (final theme in colorThemes.where((theme) => !theme.paid)) {
      for (final brightness in Brightness.values) {
        test('${theme.name}, ${brightness.name}', () {
          final built = buildAppTheme(brightness, colorTheme: theme.scheme);
          final colors = built.extension<AppColors>()!;
          expect(
            contrastRatio(colors.primary, built.scaffoldBackgroundColor),
            greaterThanOrEqualTo(4.5),
          );
        });
      }
    }
  });

  // The text of the announcement banner (`announcement-banner`, Story 12.9)
  // sits on `surface-container-low`: the title in `on-surface`, the body in
  // `on-surface-variant`, the button and the icon in `primary`.
  group('announcement-banner text, in every free colour theme', () {
    for (final theme in colorThemes.where((theme) => !theme.paid)) {
      for (final brightness in Brightness.values) {
        test('${theme.name}, ${brightness.name}', () {
          final built = buildAppTheme(brightness, colorTheme: theme.scheme);
          final colors = built.extension<AppColors>()!;
          for (final foreground in [
            colors.onSurface,
            colors.onSurfaceVariant,
            colors.primary,
          ]) {
            expect(
              contrastRatio(foreground, colors.surfaceContainerLow),
              greaterThanOrEqualTo(4.5),
            );
          }
          // The border only frames the card: 3:1 for a boundary is not
          // asked of a card with its own fill; the ✕ in on-surface-variant
          // is covered above.
        });
      }
    }
  });

  // Story 19.1 (UX-DR483): the pairs of the accent roles and of the Calm
  // Layers components, which DESIGN lists apart from the two tables because
  // their background is a mix. Measured for every theme, light and dark.
  group('Calm Layers accent pairs, in every theme', () {
    const white = Color(0xFFFFFFFF);
    const darkCard = Color(0xFF1C1D21);
    for (final theme in colorThemes) {
      final light = AppColors.light.withColorScheme(
        colorSchemeFor(theme.scheme, Brightness.light),
      );
      final dark = AppColors.dark.withColorScheme(
        colorSchemeFor(theme.scheme, Brightness.dark),
      );

      test('${theme.name}: primary on the white card is at least 4.5', () {
        expect(contrastRatio(light.primary, white), greaterThanOrEqualTo(4.5));
        expect(light.surfaceContainerLowest, white);
      });

      test('${theme.name}: primary-dark on the dark card is at least 4.5', () {
        expect(dark.surfaceContainerLowest, darkCard);
        expect(
          contrastRatio(dark.primary, darkCard),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('${theme.name}: tonal button label is at least 5.5', () {
        final fill = Color.alphaBlend(
          light.primary.withValues(alpha: 0.10),
          white,
        );
        expect(contrastRatio(light.primary, fill), greaterThanOrEqualTo(5.5));
        expect(
          contrastRatio(dark.onPrimaryContainer, dark.primaryContainer),
          greaterThanOrEqualTo(5.5),
        );
      });

      test(
        '${theme.name}: white text on the hero gradient is at least 5.5',
        () {
          final base = light.onPrimaryFixedVariant;
          expect(contrastRatio(white, base), greaterThanOrEqualTo(5.5));
          final eyebrow = Color.alphaBlend(white.withValues(alpha: 0.8), base);
          expect(contrastRatio(eyebrow, base), greaterThanOrEqualTo(5.5));
          final chip = Color.alphaBlend(white.withValues(alpha: 0.1), base);
          expect(contrastRatio(white, chip), greaterThanOrEqualTo(5.5));
          final start = Color.lerp(base, white, heroStartWhiteShare)!;
          expect(contrastRatio(white, start), greaterThanOrEqualTo(5.5));
        },
      );
    }

    test('deepBlue keeps its seed as primary in light mode (DESIGN O-13)', () {
      final light = AppColors.light.withColorScheme(
        colorSchemeFor(defaultColorScheme, Brightness.light),
      );
      expect(light.primary, lightColorTokens['primary']);
      final dark = AppColors.dark.withColorScheme(
        colorSchemeFor(defaultColorScheme, Brightness.dark),
      );
      expect(dark.primary, darkColorTokens['primary-dark']);
    });
  });

  test('the dark card is lighter than the screen by at least 1.10', () {
    final ratio =
        (relativeLuminance(AppColors.dark.surfaceContainerLowest) + 0.05) /
        (relativeLuminance(AppColors.dark.surface) + 0.05);
    expect(ratio, greaterThanOrEqualTo(1.10));
  });
}
