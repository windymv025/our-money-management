import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/presentation/announcements/announcement_banner.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';

/// Compares the announcement banner's constants with the DESIGN.md
/// frontmatter (`announcement-banner`, Story 12.9).
void main() {
  final frontmatter = readDesignFrontmatter();
  final components = frontmatter['components'] as YamlMap;
  final spacing = frontmatter['spacing'] as YamlMap;
  final banner = components['announcement-banner'] as YamlMap;

  test('announcement-banner uses the existing tokens only', () {
    expect(banner['background'], '{colors.surface-container-lowest}');
    expect(banner['border'], '{colors.outline-variant}');
    expect(parsePx(banner['borderWidth']), 1);
    expect(banner['radius'], '{rounded.lg}');
    expect(banner['shadow'], '{elevation.level-0}');
    expect(banner['titleTypography'], '{typography.label-lg}');
    expect(banner['titleColor'], '{colors.on-surface}');
    expect(banner['bodyTypography'], '{typography.body-md}');
    expect(banner['bodyColor'], '{colors.on-surface-variant}');
    expect(banner['iconColor'], '{colors.primary}');
    expect(banner['closeIconColor'], '{colors.on-surface-variant}');
    expect(banner['action'], '{components.button-text}');
  });

  test('announcement-banner sizes match the widget', () {
    expect(parsePx(banner['minHeight']), announcementBannerMinHeight);
    expect(parsePx(banner['iconSize']), announcementBannerIconSize);
    expect(parsePx(banner['closeIconSize']), announcementBannerIconSize);
    expect(banner['icon'], 'campaign');
    expect(banner['closeIcon'], 'close');
    expect(banner['padding'], '{spacing.space-sm-md} {spacing.space-md}');
    expect(parsePx(spacing['space-sm-md']), AppSpacing.spaceSmMd);
    expect(parsePx(spacing['space-md']), AppSpacing.spaceMd);
    expect(banner['gap'], '{spacing.space-sm}');
    expect(parsePx(spacing['space-sm']), AppSpacing.spaceSm);
    expect(banner['minTouchTarget'], '{spacing.min-touch-target}');
    expect(parsePx(spacing['min-touch-target']), AppSpacing.minTouchTarget);
    expect(AppRadius.md, 14);
  });

  test('announcement-banner adds no colour or typography token', () {
    for (final value in banner.values.whereType<String>()) {
      for (final reference in RegExp(
        r'\{(colors|typography)\.([a-z0-9-]+)\}',
      ).allMatches(value)) {
        final group = frontmatter[reference.group(1)] as YamlMap;
        expect(
          group.containsKey(reference.group(2)),
          isTrue,
          reason: reference.group(0),
        );
      }
    }
  });
}
