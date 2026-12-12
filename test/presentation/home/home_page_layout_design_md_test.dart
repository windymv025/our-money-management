import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';

/// Compares the `page-layout` constants with the DESIGN.md frontmatter.
void main() {
  final frontmatter = readDesignFrontmatter();
  final components = frontmatter['components'] as YamlMap;
  final spacing = frontmatter['spacing'] as YamlMap;
  final layout = components['page-layout'] as YamlMap;

  test('page-layout widths', () {
    expect(parsePx(layout['expandedMaxWidth']), expandedMaxContentWidth);
    expect(parsePx(layout['readingMaxWidth']), mediumMaxContentWidth);
    expect(parsePx(layout['homeTwoColumnsFrom']), homeTwoColumnsFromWidth);
  });

  test('page-layout Home columns 7fr 5fr', () {
    expect(
      layout['homeColumns'],
      '$homeLeftColumnFlex'
      'fr $homeRightColumnFlex'
      'fr',
    );
  });

  test('page-layout gaps and section headings', () {
    expect(layout['columnGap'], '{spacing.space-lg}');
    expect(parsePx(spacing['space-lg']), AppSpacing.spaceLg);
    expect(layout['sectionGap'], '{spacing.space-lg}');
    expect(parsePx(spacing['space-md']), AppSpacing.spaceMd);
    expect(layout['sectionHeadingTypography'], '{typography.group-title}');
    expect(layout['sectionHeadingColor'], '{colors.group-title}');
  });
}
