import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/presentation/ads/ad_banner_slot.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';

/// Compares the banner frame's constants with DESIGN.md `ad-banner-slot`.
void main() {
  final components = readDesignFrontmatter()['components'] as YamlMap;
  final slot = components['ad-banner-slot'] as YamlMap;

  test('the strip is at most as tall as DESIGN says', () {
    expect(adBannerMaxHeight, parsePx(slot['maxHeight']));
  });

  test('the tokens of the frame are the ones the widget uses', () {
    expect(slot['background'], '{colors.surface-container-low}');
    expect(slot['borderTop'], '{colors.outline-variant}');
    expect(parsePx(slot['borderTopWidth']), 1);
  });

  test('it hides while the keyboard is open, S6 shows or a load failed', () {
    expect(
      slot['hiddenWhen'],
      containsAll(['keyboard-open', 'app-lock', 'load-failed']),
    );
  });
}
