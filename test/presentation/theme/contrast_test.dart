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

  test('DESIGN.md has 30 light rows and 29 dark rows', () {
    expect(tables.light, hasLength(30));
    expect(tables.dark, hasLength(29));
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

          expect(ratio, closeTo(row.ratio, 0.01), reason: row.source);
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
}
