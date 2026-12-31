import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';

/// Compares the constants of `book-toolbar` with the DESIGN.md frontmatter
/// (Story 4.14).
void main() {
  final components = readDesignFrontmatter()['components'] as YamlMap;
  final toolbar = components['book-toolbar'] as YamlMap;

  test('book-toolbar constants match the frontmatter', () {
    expect(toolbar['background'], '{colors.surface-container-lowest}');
    expect(toolbar['pinned'], true);
    expect(toolbar['rowGap'], '{spacing.space-sm}');
    expect(toolbar['padding'], '{spacing.space-sm} {spacing.margin}');
    expect(
      parsePx(toolbar['iconButtonSize']),
      BookToolbarTokens.iconButtonSize,
    );
    expect(toolbar['iconButtonSize'], '48px');
    expect(toolbar['searchIcon'], 'search');
    expect(toolbar['filterIcon'], 'filter_list');
    expect(toolbar['filterBadgeBackground'], '{colors.primary}');
    expect(toolbar['filterBadgeForeground'], '{colors.on-primary}');
    expect(toolbar['filterBadgeTypography'], '{typography.label-sm}');
    expect(toolbar['filterBadgeRadius'], '{rounded.full}');
    expect(
      parsePx(toolbar['searchFieldWidthExpanded']),
      BookToolbarTokens.searchFieldWidthExpanded,
    );
    expect(toolbar['searchFieldWidthExpanded'], '320px');
    expect(
      parsePx(toolbar['searchFieldWidthTitle']),
      BookToolbarTokens.searchFieldWidthTitle,
    );
    expect(toolbar['filterButtonExpanded'], '{components.button-tonal}');
    expect(toolbar['divider'], '{colors.outline-variant}');
  });

  test('the header is not pinned above 40% of the window height', () {
    expect(BookToolbarTokens.maxPinnedShare, 0.4);
  });
}
