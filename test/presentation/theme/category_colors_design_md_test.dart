import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/presentation/categories/category_icons.dart';
import 'package:our_money/presentation/common/category_icon.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';

/// OKLCH lightness of an sRGB colour (Björn Ottosson).
double _oklchLightness(Color color) {
  double linear(double c) =>
      c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  final r = linear(color.r);
  final g = linear(color.g);
  final b = linear(color.b);
  double root(double x) => math.pow(x, 1 / 3).toDouble();
  final l = root(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  final m = root(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  final s = root(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  return 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s;
}

/// Compares the `category-colors` group and the `category-icon` component of
/// DESIGN.md with the code (Story 4.21).
void main() {
  final frontmatter = readDesignFrontmatter();
  final palette = frontmatter['category-colors'] as YamlMap;

  test('the nine families, light and dark, are the hex codes of the '
      '`category-colors` group (not of `colors`)', () {
    expect(palette.length, 18);
    expect(
      (frontmatter['colors'] as YamlMap).keys,
      isNot(contains('amber')),
      reason: 'the group is outside `colors`',
    );
    for (final family in CategoryIconFamily.values) {
      expect(
        lightCategoryColorTokens[family.name],
        parseHexColor(palette[family.name] as String),
        reason: family.name,
      );
      expect(
        darkCategoryColorTokens['${family.name}$darkTokenSuffix'],
        parseHexColor(palette['${family.name}-dark'] as String),
        reason: '${family.name}-dark',
      );
      expect(
        categoryFamilyColor(family, dark: false),
        lightCategoryColorTokens[family.name],
      );
    }
    expect(lightCategoryColorTokens, hasLength(9));
    expect(darkCategoryColorTokens, hasLength(9));
  });

  test('the families have about the same OKLCH lightness in each mode', () {
    for (final (name, tokens) in [
      ('light', lightCategoryColorTokens.values),
      ('dark', darkCategoryColorTokens.values),
    ]) {
      final lightness = tokens.map(_oklchLightness).toList();
      final spread = lightness.reduce(math.max) - lightness.reduce(math.min);
      expect(spread, lessThanOrEqualTo(0.06), reason: name);
    }
  });

  test('category-icon constants match the frontmatter', () {
    final icon =
        (frontmatter['components'] as YamlMap)['category-icon'] as YamlMap;
    expect(parsePx(icon['glyphSize']), CategoryIconTokens.glyphSize);
    expect(icon['glyphSize'], '22px');
    expect(icon['fillOpacity'], CategoryIconTokens.fillOpacity);
    expect(icon['fillOpacityDark'], CategoryIconTokens.fillOpacityDark);
    expect(icon['duotoneLayerOpacity'], CategoryIconTokens.duotoneLayerOpacity);
    expect(icon['noIconFamily'], noIconFamily.name);
    expect(icon['transferFamily'], transferIconFamily.name);
    expect(icon['expenseOnGreen'], expenseOnGreenFamily.name);
    expect(icon['byKindExpenseGlyph'], '{colors.expense-text}');
    expect(icon['byKindExpenseFill'], '{colors.expense}');
    expect(icon['byKindIncomeGlyph'], '{colors.income-text}');
    expect(icon['byKindIncomeFill'], '{colors.income}');
    expect(icon['byKindTransferGlyph'], '{colors.primary}');
    expect(icon['byKindTransferFill'], '{colors.primary}');
    // Mono: a solid neutral circle, an on-surface glyph.
    expect(icon['monoGlyph'], '{colors.on-surface}');
    expect(icon['monoFill'], '{colors.surface-container-highest}');
    expect(icon['transferGlyph'], 'swap_horiz');
    expect(icon['transferGlyphWeight'], 400);
    expect(icon['minGlyphContrast'], 3.0);
  });

  test('the old neutral icon keys are gone from transaction-row', () {
    final row =
        (frontmatter['components'] as YamlMap)['transaction-row'] as YamlMap;
    expect(row.containsKey('leadingIconBackground'), isFalse);
    expect(row.containsKey('leadingIconColor'), isFalse);
    expect(row['leadingIcon'], '{components.category-icon}');
  });
}
