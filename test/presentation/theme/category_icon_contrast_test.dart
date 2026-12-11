import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/presentation/categories/category_icons.dart';
import 'package:our_money/presentation/common/category_icon.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/contrast.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The non-text threshold of the glyph on its circle (DESIGN `category-icon`
/// `minGlyphContrast`).
const double _threshold = 3;

/// Glyph over its circle, the circle drawn over [background] (Story 4.21,
/// UX-DR452).
double _ratio(CategoryIconPaint paint, Color background) {
  final circle = Color.alphaBlend(paint.fill, background);
  return contrastRatio(paint.glyph, circle);
}

/// 9 families × 3 styles × the five free themes × light and dark, on every
/// background that has an icon: the `day-group` block (light
/// `surface-container-lowest`, dark `surface-container`), the sheet
/// (`surface-container-lowest`) and the screen (`surface`).
void main() {
  final freeThemes = colorThemes.where((theme) => !theme.paid).toList();
  var lowest = double.infinity;
  var lowestLabel = '';

  void check(String label, CategoryIconPaint paint, Color background) {
    final ratio = _ratio(paint, background);
    if (ratio < lowest) {
      lowest = ratio;
      lowestLabel = label;
    }
    expect(ratio, greaterThanOrEqualTo(_threshold), reason: label);
  }

  test('the free themes are the five of the spec', () {
    expect(freeThemes, hasLength(5));
  });

  test('glyph over its circle is at least 3:1 in every style, theme and '
      'mode, on every background with an icon', () {
    for (final theme in freeThemes) {
      for (final brightness in Brightness.values) {
        final dark = brightness == Brightness.dark;
        final colors = (dark ? AppColors.dark : AppColors.light)
            .withColorScheme(colorSchemeFor(theme.scheme, brightness));
        final dayGroup = dark
            ? colors['surface-container']
            : colors['surface-container-lowest'];
        final backgrounds = {
          'day-group': dayGroup,
          'sheet': colors['surface-container-lowest'],
          'screen': colors['surface'],
        };
        for (final MapEntry(key: place, value: background)
            in backgrounds.entries) {
          final where = '${theme.name} ${brightness.name} $place';
          for (final family in CategoryIconFamily.values) {
            // An expense category is never drawn in green (it is slate), so
            // pairing every family with `income` covers all nine.
            check(
              '$where by_category ${family.name}',
              categoryIconPaint(
                style: CategoryIconStyle.byCategory,
                kind: TransactionKind.income,
                family: family,
                colors: colors,
                dark: dark,
              ),
              background,
            );
          }
          for (final kind in TransactionKind.values) {
            check(
              '$where by_kind ${kind.name}',
              categoryIconPaint(
                style: CategoryIconStyle.byKind,
                kind: kind,
                family: null,
                colors: colors,
                dark: dark,
              ),
              background,
            );
          }
          check(
            '$where mono',
            categoryIconPaint(
              style: CategoryIconStyle.mono,
              kind: TransactionKind.expense,
              family: null,
              colors: colors,
              dark: dark,
            ),
            background,
          );
        }
      }
    }
    // The ratio is only a report for the reviewer, not an assertion.
    // ignore: avoid_print
    print(
      'lowest glyph / circle ratio: ${lowest.toStringAsFixed(2)} '
      '($lowestLabel)',
    );
  });

  test('by kind, the glyph passes on the circle of every Income and Expense '
      'pair, light and dark', () {
    for (final pair in incomeExpensePairs) {
      for (final (tones, base, dark) in [
        (pair.light, AppColors.defaultLight, false),
        (pair.dark, AppColors.defaultDark, true),
      ]) {
        final opacity = dark
            ? CategoryIconTokens.fillOpacityDark
            : CategoryIconTokens.fillOpacity;
        for (final (glyph, fill) in [
          (tones.incomeText, tones.income),
          (tones.expenseText, tones.expense),
        ]) {
          final circle = Color.alphaBlend(
            fill.withValues(alpha: opacity),
            base.surfaceContainerLowest,
          );
          expect(
            contrastRatio(glyph, circle),
            greaterThanOrEqualTo(_threshold),
            reason: '${pair.id} dark=$dark',
          );
        }
      }
    }
  });
}
