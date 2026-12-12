import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';

/// Compares the record buttons' constants with the DESIGN.md frontmatter.
void main() {
  final frontmatter = readDesignFrontmatter();
  final components = frontmatter['components'] as YamlMap;
  final spacing = frontmatter['spacing'] as YamlMap;

  YamlMap component(String name) => components[name] as YamlMap;

  test('quick-record-button', () {
    final button = component('quick-record-button');
    expect(button['order'], 'expense, income, transfer');
    expect(button['alignment'], 'start');
    expect(button['gap'], '{spacing.space-sm}');
    expect(parsePx(spacing['space-sm']), AppSpacing.spaceSm);
    expect(button['typography'], '{typography.label-lg}');
    expect(button['radius'], '{rounded.lg}');
    expect(parsePx(button['minHeight']), RecordButtonTokens.minHeight);
    expect(parsePx(button['iconSize']), RecordButtonTokens.iconSize);
    expect(button['padding'], '0 {spacing.space-md}');
    expect(button['expenseIcon'], 'add');
    expect(button['incomeIcon'], 'add');
    expect(button['transferIcon'], 'swap_horiz');
    expect(button['primaryBackground'], '{colors.primary}');
    expect(button['primaryForeground'], '{colors.on-primary}');
    expect(button['secondaryStyle'], '{components.button-tonal}');
    expect(button['focus'], '{components.focus-ring}');
    expect(button['focusBackground'], 'none');
  });

  test('button-tonal replaces the outlined button-secondary', () {
    expect(components.containsKey('button-secondary'), isFalse);
    final button = component('button-tonal');
    expect(button['background'], '{colors.primary}');
    expect(button['backgroundOpacity'], 0.10);
    expect(button['foreground'], '{colors.primary}');
    expect(button['border'], 'none');
    expect(button['radius'], '{rounded.md}');
    expect(parsePx(button['minHeight']), RecordButtonTokens.minHeight);
  });

  test('sidebar-record-button', () {
    final button = component('sidebar-record-button');
    expect(button['background'], '{colors.primary}');
    expect(button['foreground'], '{colors.on-primary}');
    expect(button['radius'], '{rounded.lg}');
    expect(parsePx(button['minHeight']), RecordButtonTokens.sidebarHeight);
    expect(button['padding'], '0 {spacing.space-lg}');
    expect(parsePx(spacing['space-lg']), AppSpacing.spaceLg);
    expect(button['icon'], 'add');
    expect(parsePx(button['iconSize']), RecordButtonTokens.sidebarIconSize);
    expect(button['shadow'], '{elevation.level-0}');
  });

  test('book-header-actions', () {
    final actions = component('book-header-actions');
    expect(actions['transferStyle'], '{components.button-tonal}');
    expect(actions['transferIcon'], 'swap_horiz');
    expect(actions['newTransactionBackground'], '{colors.primary}');
    expect(actions['newTransactionForeground'], '{colors.on-primary}');
    expect(actions['newTransactionIcon'], 'add');
    expect(actions['radius'], '{rounded.lg}');
    expect(parsePx(actions['minHeight']), RecordButtonTokens.minHeight);
    expect(actions['gap'], '{spacing.space-sm}');
  });
}
