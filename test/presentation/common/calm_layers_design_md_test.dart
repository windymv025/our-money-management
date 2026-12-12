import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/hero_gradient.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';

/// Compares the shared Calm Layers component blocks of DESIGN.md with the
/// token classes in code (Story 19.2).
void main() {
  final components = readDesignFrontmatter()['components'] as YamlMap;
  YamlMap block(String name) => components[name] as YamlMap;
  double percent(Object? value) =>
      double.parse('$value'.replaceAll('%', '')) / 100;

  test('button-tonal and button-danger-tonal', () {
    final tonal = block('button-tonal');
    expect(ButtonTonalTokens.backgroundOpacity, tonal['backgroundOpacity']);
    expect(ButtonTonalTokens.disabledOpacity, tonal['disabledOpacity']);
    expect(ButtonTonalTokens.minHeight, parsePx(tonal['minHeight']));
    expect(tonal['border'], 'none');
    expect(tonal['radius'], '{rounded.md}');
    final danger = block('button-danger-tonal');
    expect(ButtonTonalTokens.minHeight, parsePx(danger['minHeight']));
    expect(danger['background'], '{colors.danger-tonal}');
    expect(danger['foreground'], '{colors.on-danger-tonal}');
  });

  test('grouped-list and danger-zone', () {
    final list = block('grouped-list');
    expect(GroupedListTokens.borderWidth, parsePx(list['borderWidth']));
    expect(list['radius'], '{rounded.lg}');
    expect(list['groupGap'], '{spacing.space-lg}');
    expect(GroupedListTokens.groupGap, AppSpacing.spaceLg);
    expect(list['titlePosition'], 'outside');
    final zone = block('danger-zone');
    expect(
      GroupedListTokens.dangerActionStackAtScale,
      percent(zone['actionStackAt']),
    );
    expect(zone['position'], contains('{spacing.space-xl}'));
    expect(GroupedListTokens.dangerZoneGap, AppSpacing.spaceXl);
  });

  test('segmented-control', () {
    final control = block('segmented-control');
    expect(
      SegmentedControlTokens.itemMinHeight,
      parsePx(control['itemMinHeight']),
    );
    expect(control['minTouchTarget'], '{spacing.min-touch-target}');
    expect(SegmentedControlTokens.minTouchTarget, AppSpacing.minTouchTarget);
    expect(
      SegmentedControlTokens.selectedWeight.value,
      int.parse('${control['selectedWeight']}'),
    );
    expect(control['trackPadding'], '{spacing.space-xs}');
    expect(SegmentedControlTokens.trackPadding, AppSpacing.spaceXs);
    expect(control['gap'], '{spacing.space-2xs}');
    expect(SegmentedControlTokens.gap, AppSpacing.space2xs);
    expect(control['trackRadius'], '{rounded.md}');
    expect(control['thumbRadius'], '{rounded.DEFAULT}');
    expect(control['thumbShadow'], '{elevation.level-1-row}');
    expect(control['motion'], contains('200ms'));
    expect(SegmentedControlTokens.slideDuration.inMilliseconds, 200);
  });

  test('hero-card', () {
    final hero = block('hero-card');
    expect(heroHairlineOpacity, hero['hairlineOpacity']);
    expect(HeroCardTokens.eyebrowOpacity, hero['eyebrowOpacity']);
    expect(HeroCardTokens.progressHeight, parsePx(hero['progressHeight']));
    expect(
      HeroCardTokens.progressTrackOpacity,
      percent('${hero['progressTrack']}'.replaceAll('white ', '')),
    );
    expect(
      HeroCardTokens.chipOpacity,
      percent('${hero['chipBackground']}'.split(' ')[1]),
    );
    expect(
      HeroCardTokens.iconTileOpacity,
      percent('${hero['iconTile']}'.split(' ')[1]),
    );
    // The 56 px size of the tile is written in the comment of `iconTile`.
    expect(HeroCardTokens.iconTileSize, 56);
    expect(hero['gradient'], contains('120%'));
    expect(HeroCardTokens.gradientRadius, 1.2);
    expect(hero['radius'], '{rounded.xl}');
    expect(hero['shadow'], '{elevation.level-hero}');
    expect(hero['gradientStart'], contains('12% white'));
    expect(heroStartWhiteShare, 0.12);
    expect(hero['gradientEnd'], contains('35% black'));
    expect(heroEndBlackShare, 0.35);
  });

  test('bottom-action-bar', () {
    final bar = block('bottom-action-bar');
    expect(BottomActionBarTokens.backgroundOpacity, bar['backgroundOpacity']);
    expect(BottomActionBarTokens.backdropBlur, parsePx(bar['backdropBlur']));
    expect(BottomActionBarTokens.stackAtScale, percent(bar['stackAt']));
    expect(bar['shadow'], '{elevation.bar-bottom}');
  });
}
