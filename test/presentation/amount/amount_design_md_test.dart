import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/presentation/amount/amount_input.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';

/// Compares the amount field and keypad constants with the DESIGN.md
/// frontmatter, and checks the tokens the widgets use are still the ones
/// DESIGN names.
void main() {
  final frontmatter = readDesignFrontmatter();
  final components = frontmatter['components'] as YamlMap;
  final spacing = frontmatter['spacing'] as YamlMap;
  final rounded = frontmatter['rounded'] as YamlMap;

  YamlMap component(String name) => components[name] as YamlMap;

  /// Resolves `{spacing.x}` / `{rounded.x}` to px, or parses `Npx`.
  double length(Object? value) {
    final text = '$value'.trim();
    final match = RegExp(r'^\{(spacing|rounded)\.([\w-]+)\}$').firstMatch(text);
    if (match == null) return parsePx(text);
    final group = match.group(1) == 'spacing' ? spacing : rounded;
    return parsePx(group[match.group(2)]);
  }

  test('amount-input', () {
    final input = component('amount-input');
    expect(input['background'], '{colors.surface-container-lowest}');
    expect(input['border'], '{colors.outline-field}');
    expect(parsePx(input['borderWidth']), amountInputBorderWidth);
    expect(input['focusedBorder'], '{colors.primary}');
    expect(parsePx(input['focusedBorderWidth']), amountInputFocusedBorderWidth);
    expect(input['errorBorder'], '{colors.error}');
    expect(length(input['radius']), AppRadius.md);
    // The box padding follows in the amount field rework of a later story.
    expect(input['padding'], '{spacing.space-sm-md} {spacing.space-md}');
    expect(input['currencySymbolTypography'], '{typography.headline-lg}');
    expect(input['currencySymbolColor'], '{colors.on-surface-variant}');
    expect(input['expressionTypography'], '{typography.display-lg-mobile}');
    expect(input['expressionColor'], '{colors.on-surface}');
    expect(input['caretColor'], '{colors.primary}');
    expect(input['resultTypography'], '{typography.headline-md}');
    expect(input['resultIncome'], '{colors.income-text}');
    expect(input['resultExpense'], '{colors.expense-text}');
    expect(input['resultTransfer'], '{colors.transfer}');
    expect(input['resultNeutral'], '{colors.on-surface}');
    expect(input['numerals'], 'tabular-nums');
  });

  test('keypad-key', () {
    final key = component('keypad-key');
    expect(key['background'], '{colors.surface-container-lowest}');
    expect(key['backgroundPressed'], '{colors.surface-container}');
    expect(key['foreground'], '{colors.on-surface}');
    expect(key['typography'], '{typography.headline-sm}');
    expect(length(key['radius']), AppRadius.md);
    expect(parsePx(key['minHeight']), keypadKeyMinHeight);
    expect(key['glyphMaxScale'], keypadGlyphMaxScale);
    expect(key['columns'], keypadColumns);
    expect(length(key['gap']), keypadGap);
  });

  test('keypad-key-operator', () {
    final key = component('keypad-key-operator');
    // Tonal fill, primary glyph, no border, no shadow.
    expect(key['style'], '{components.button-tonal}');
    expect(key['typography'], '{typography.headline-md}');
    expect(length(key['radius']), AppRadius.md);
    expect(parsePx(key['minHeight']), keypadKeyMinHeight);
  });
}
