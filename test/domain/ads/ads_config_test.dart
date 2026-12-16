import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/ads/ads_config.dart';
import 'package:our_money/services/feature_flags.dart';

Map<String, String> _rawDefaults() => {
  for (final key in AdsKeys.all) key: '${featureFlagDefaults[key]}',
};

void main() {
  group('parseAdsConfig', () {
    test('has the bundled defaults, which equal featureFlagDefaults', () {
      final config = parseAdsConfig(const {});

      expect(config, AdsConfig.defaults);
      expect(parseAdsConfig(_rawDefaults()), AdsConfig.defaults);
      expect(config.invalidKeys, isEmpty);
      expect(config.enabled, isFalse);
      expect(config.rewardedEnabled, isFalse);
      expect(
        AdsKeys.all.toSet().difference(featureFlagDefaults.keys.toSet()),
        isEmpty,
      );
    });

    test('reads every key', () {
      final config = parseAdsConfig({
        'ads_enabled': 'true',
        'ads_rewarded_enabled': 'TRUE',
        'ads_home_native_enabled': 'false',
        'ads_book_native_enabled': 'false',
        'ads_banner_enabled': 'false',
        'ads_interstitial_enabled': 'false',
        'ads_book_native_every_days': '5',
        'ads_book_native_max_per_period': '0',
        'ads_native_dismiss_hours': '720',
        'ads_banner_screens': 'reports, accounts',
        'ads_interstitial_min_saves': '50',
        'ads_interstitial_min_interval_minutes': '1440',
        'ads_interstitial_max_per_day': '20',
        'ads_interstitial_grace_days': '0',
        'ads_interstitial_snackbar_ms': '3000',
        'ads_rewarded_ai_uses': '50',
        'ads_rewarded_max_per_day': '10',
      });

      expect(config.invalidKeys, isEmpty);
      expect(config.enabled, isTrue);
      expect(config.rewardedEnabled, isTrue);
      expect(config.homeNativeEnabled, isFalse);
      expect(config.bookNativeEnabled, isFalse);
      expect(config.bannerEnabled, isFalse);
      expect(config.interstitialEnabled, isFalse);
      expect(config.bookNativeEveryDays, 5);
      expect(config.bookNativeMaxPerPeriod, 0);
      expect(config.nativeDismissHours, 720);
      expect(config.bannerScreens, {
        AdBannerScreen.reports,
        AdBannerScreen.accounts,
      });
      expect(config.interstitialMinSaves, 50);
      expect(config.interstitialMinIntervalMinutes, 1440);
      expect(config.interstitialMaxPerDay, 20);
      expect(config.interstitialGraceDays, 0);
      expect(config.interstitialSnackbarMs, 3000);
      expect(config.rewardedAiUses, 50);
      expect(config.rewardedMaxPerDay, 10);
    });

    test('a wrong type or an out-of-range value gives the default and the '
        'key is listed', () {
      final config = parseAdsConfig(const {
        'ads_enabled': 'yes',
        'ads_rewarded_enabled': '1',
        'ads_book_native_every_days': '0',
        'ads_book_native_max_per_period': '11',
        'ads_native_dismiss_hours': '721',
        'ads_interstitial_min_saves': 'x',
        'ads_interstitial_min_interval_minutes': '1.5',
        'ads_interstitial_max_per_day': '-1',
        'ads_interstitial_grace_days': '31',
        'ads_interstitial_snackbar_ms': '299',
        'ads_rewarded_ai_uses': '',
        'ads_rewarded_max_per_day': '11',
        'ads_home_native_enabled': 'false',
      });

      expect(config.invalidKeys, {
        'ads_enabled',
        'ads_rewarded_enabled',
        'ads_book_native_every_days',
        'ads_book_native_max_per_period',
        'ads_native_dismiss_hours',
        'ads_interstitial_min_saves',
        'ads_interstitial_min_interval_minutes',
        'ads_interstitial_max_per_day',
        'ads_interstitial_grace_days',
        'ads_interstitial_snackbar_ms',
        'ads_rewarded_ai_uses',
        'ads_rewarded_max_per_day',
      });
      expect(config.enabled, isFalse);
      expect(config.rewardedEnabled, isFalse);
      expect(config.bookNativeEveryDays, 8);
      expect(config.interstitialMinSaves, 4);
      expect(config.interstitialSnackbarMs, 800);
      // The valid key next to the wrong ones is kept.
      expect(config.homeNativeEnabled, isFalse);
    });

    test('the lowest value of each range is accepted', () {
      expect(
        parseAdsConfig(const {
          'ads_book_native_every_days': '1',
          'ads_native_dismiss_hours': '1',
          'ads_interstitial_snackbar_ms': '300',
        }).invalidKeys,
        isEmpty,
      );
    });

    test('ads_banner_screens keeps the known screens only', () {
      final config = parseAdsConfig(const {
        'ads_banner_screens': 'reports,foo',
      });

      expect(config.bannerScreens, {AdBannerScreen.reports});
      expect(config.invalidKeys, {'ads_banner_screens'});
    });

    test('ads_banner_screens with only unknown or no screens is the '
        'default', () {
      final unknown = parseAdsConfig(const {'ads_banner_screens': 'foo,bar'});
      final empty = parseAdsConfig(const {'ads_banner_screens': ''});
      final commas = parseAdsConfig(const {'ads_banner_screens': ' , '});

      expect(unknown.bannerScreens, AdsConfig.defaults.bannerScreens);
      expect(unknown.invalidKeys, {'ads_banner_screens'});
      expect(empty.bannerScreens, AdsConfig.defaults.bannerScreens);
      expect(empty.invalidKeys, isEmpty);
      expect(commas.bannerScreens, AdsConfig.defaults.bannerScreens);
      expect(commas.invalidKeys, isEmpty);
    });

    test('never throws, whatever the values', () {
      final raw = {for (final key in AdsKeys.all) key: '\u0000{[ ~'};

      expect(() => parseAdsConfig(raw), returnsNormally);
      expect(parseAdsConfig(raw).invalidKeys, isNotEmpty);
    });
  });
}
