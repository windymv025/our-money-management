import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/ads/ads_config.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';

/// Compares the interstitial's order and timing with DESIGN.md
/// `ad-interstitial`.
void main() {
  final components = readDesignFrontmatter()['components'] as YamlMap;
  final interstitial = components['ad-interstitial'] as YamlMap;

  test('the snackbar comes first, for the default time of the setting', () {
    expect(interstitial['before'], '{components.snackbar}');
    expect(
      interstitial['beforeDurationMs'],
      AdsConfig.defaults.interstitialSnackbarMs,
    );
  });

  test('the app draws no colour or typography of its own', () {
    expect(interstitial.containsKey('background'), isFalse);
    expect(interstitial.containsKey('typography'), isFalse);
    expect(interstitial['skipAfterSeconds'], 5);
  });
}
