import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/shell/fab_record.dart';
import 'package:our_money/presentation/sync/offline_banner.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';

/// Compares the frame's component constants with the DESIGN.md frontmatter.
void main() {
  final frontmatter = readDesignFrontmatter();
  final components = frontmatter['components'] as YamlMap;
  final spacing = frontmatter['spacing'] as YamlMap;
  final rounded = frontmatter['rounded'] as YamlMap;

  YamlMap component(String name) => components[name] as YamlMap;

  /// Resolves `{group.key}` to its px value in [group], or parses `Npx`.
  double length(Object? value) {
    final text = '$value'.trim();
    final reference = RegExp(r'^\{(spacing|rounded)\.([\w-]+)\}$');
    final match = reference.firstMatch(text);
    if (match == null) return parsePx(text);
    final group = match.group(1) == 'spacing' ? spacing : rounded;
    return parsePx(group[match.group(2)]);
  }

  /// A CSS padding `vertical horizontal` of token references.
  EdgeInsets padding(Object? value) {
    final parts = '$value'.trim().split(RegExp(r'\s+'));
    expect(parts, hasLength(2), reason: 'expected "vertical horizontal"');
    return EdgeInsets.symmetric(
      vertical: length(parts[0]),
      horizontal: length(parts[1]),
    );
  }

  test('top-app-bar', () {
    final bar = component('top-app-bar');
    expect(bar['background'], '{colors.surface}');
    expect(bar['backgroundOpacity'], topAppBarOpacity);
    expect(parsePx(bar['backdropBlur']), barBackdropBlur);
    expect(parsePx(bar['minHeight']), topAppBarMinHeight);
    expect(bar['shadow'], '{elevation.bar-top}');
  });

  test('bottom-nav', () {
    final nav = component('bottom-nav');
    expect(nav['background'], '{colors.surface}');
    expect(nav['backgroundOpacity'], bottomNavOpacity);
    expect(parsePx(nav['backdropBlur']), barBackdropBlur);
    expect(parsePx(nav['minHeight']), bottomNavMinHeight);
    expect(parsePx(nav['itemMinWidth']), bottomNavItemMinWidth);
    expect(parsePx(nav['iconSize']), bottomNavIconSize);
    expect(nav['labelTypography'], '{typography.label-md}');
    expect(nav['labelMaxScale'], bottomNavLabelMaxScale);
    expect(nav['activeIndicator'], '{colors.primary}');
    final indicator = '${nav['activeIndicatorSize']}'.split(' x ');
    expect(
      Size(parsePx(indicator[0]), parsePx(indicator[1])),
      bottomNavIndicatorSize,
    );
    expect(length(nav['activeIndicatorRadius']), AppRadius.full);
    expect(nav['activeIconColor'], '{colors.on-primary}');
    expect(nav['activeIconStyle'], 'filled');
    expect(nav['activeLabelColor'], '{colors.on-surface}');
    expect(nav['activeLabelWeight'], '700');
    expect(nav['inactiveColor'], '{colors.on-surface-variant}');
    expect(nav['shadow'], '{elevation.bar-bottom}');
  });

  test('fab-record', () {
    final fab = component('fab-record');
    expect(fab['background'], '{colors.primary}');
    expect(fab['foreground'], '{colors.on-primary}');
    expect(parsePx(fab['size']), fabRecordSize);
    expect(parsePx(fab['iconSize']), fabRecordIconSize);
    expect(length(fab['radius']), AppRadius.full);
    expect(parsePx(fab['offsetY']), fabRecordOffsetY);
    expect(fab['shadow'], '{elevation.level-2}');
  });

  test('sidebar-nav', () {
    final sidebar = component('sidebar-nav');
    expect(parsePx(sidebar['width']), sidebarNavWidth);
    expect(sidebar['background'], '{colors.surface-container-lowest}');
    expect(sidebar['shadow'], '{elevation.bar-top}');
    expect(sidebar['itemTypography'], '{typography.label-lg}');
    expect(sidebar['itemColor'], '{colors.on-surface-variant}');
    expect(parsePx(sidebar['itemMinHeight']), sidebarItemMinHeight);
    expect(padding(sidebar['itemPadding']), sidebarItemPadding);
    expect(length(sidebar['itemRadius']), sidebarItemRadius);
    expect(sidebar['itemHoverBackground'], '{colors.surface-container-low}');
    expect(sidebar['activeBackground'], '{colors.primary-container}');
    expect(sidebar['activeForeground'], '{colors.on-primary-container}');
    expect(sidebar['activeIconStyle'], 'filled');
  });

  test('pending-pill icon size', () {
    expect(parsePx(component('pending-pill')['iconSize']), pendingPillIconSize);
  });

  test('offline-banner min height', () {
    expect(
      parsePx(component('offline-banner')['minHeight']),
      offlineBannerMinHeight,
    );
  });

  test('empty-state', () {
    final empty = component('empty-state');
    expect(parsePx(empty['iconSize']), emptyStateIconSize);
    expect(empty['iconColor'], '{colors.on-surface-variant}');
    expect(empty['titleTypography'], '{typography.headline-sm}');
    expect(empty['titleColor'], '{colors.on-surface}');
    expect(empty['bodyTypography'], '{typography.body-md}');
    expect(empty['bodyColor'], '{colors.on-surface-variant}');
    expect(padding(empty['padding']), emptyStatePadding);
  });
}
