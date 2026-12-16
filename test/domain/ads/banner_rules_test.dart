import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/ads/ad_placement.dart';
import 'package:our_money/domain/ads/ads_config.dart';
import 'package:our_money/domain/ads/banner_rules.dart';

bool _visible({
  AdBannerScreen? screen = AdBannerScreen.reports,
  Set<AdBannerScreen> screens = const {
    AdBannerScreen.reports,
    AdBannerScreen.accounts,
    AdBannerScreen.bookPeriods,
  },
  bool enabled = true,
  bool allowed = true,
  bool keyboard = false,
  bool selecting = false,
}) => bannerVisible(
  screen: screen,
  bannerScreens: screens,
  bannerEnabled: enabled,
  adsAllowed: allowed,
  keyboardOpen: keyboard,
  selecting: selecting,
);

void main() {
  group('bannerVisible', () {
    test('shows on each listed screen when nothing blocks', () {
      for (final screen in AdBannerScreen.values) {
        expect(_visible(screen: screen), isTrue, reason: screen.key);
      }
    });

    test('a screen outside the settings has no banner', () {
      expect(_visible(screens: const {AdBannerScreen.accounts}), isFalse);
      expect(_visible(screens: const {}), isFalse);
    });

    test('no screen, banners off, the gate, the keyboard, multi-select', () {
      expect(_visible(screen: null), isFalse);
      expect(_visible(enabled: false), isFalse);
      expect(_visible(allowed: false), isFalse);
      expect(_visible(keyboard: true), isFalse);
      expect(_visible(selecting: true), isFalse);
    });
  });

  test('each screen has its own placement', () {
    expect(
      bannerPlacementOf(AdBannerScreen.reports),
      AdPlacement.bannerReports,
    );
    expect(
      bannerPlacementOf(AdBannerScreen.accounts),
      AdPlacement.bannerAccounts,
    );
    expect(
      bannerPlacementOf(AdBannerScreen.bookPeriods),
      AdPlacement.bannerBookPeriods,
    );
  });
}
