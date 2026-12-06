import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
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
}
