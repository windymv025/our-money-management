import 'package:our_money/services/ads_service.dart';

/// The AdMob ad unit of each kind of ad (not secret; build-time constants,
/// never Remote Config).
///
/// The `dev` flavor always uses [test], the units Google publishes for
/// testing, so a development build never earns or costs anything. `prod`
/// uses [production]: the real units, passed with `--dart-define` at build
/// time (an unset one is empty, and the adapter then loads nothing for it).
final class AdUnitIds {
  /// Creates the set.
  const new({
    required this.homeNative,
    required this.bookNative,
    required this.banner,
    required this.interstitial,
    required this.rewarded,
  });

  /// Google's test units for Android.
  static const AdUnitIds test = AdUnitIds(
    homeNative: 'ca-app-pub-3940256099942544/2247696110',
    bookNative: 'ca-app-pub-3940256099942544/2247696110',
    banner: 'ca-app-pub-3940256099942544/9214589741',
    interstitial: 'ca-app-pub-3940256099942544/1033173712',
    rewarded: 'ca-app-pub-3940256099942544/5224354917',
  );

  /// The real units, from `--dart-define=ADMOB_*`. Empty until the AdMob
  /// account has them (docs/ads.md).
  static const AdUnitIds production = AdUnitIds(
    homeNative: String.fromEnvironment('ADMOB_NATIVE_HOME'),
    bookNative: String.fromEnvironment('ADMOB_NATIVE_BOOK'),
    banner: String.fromEnvironment('ADMOB_BANNER'),
    interstitial: String.fromEnvironment('ADMOB_INTERSTITIAL'),
    rewarded: String.fromEnvironment('ADMOB_REWARDED'),
  );

  /// Unit of the Home native card.
  final String homeNative;

  /// Unit of the Book native cards.
  final String bookNative;

  /// Unit of every banner.
  final String banner;

  /// Unit of the interstitial.
  final String interstitial;

  /// Unit of the rewarded video.
  final String rewarded;

  /// The unit for [placement]; empty when there is none.
  String forPlacement(AdPlacement placement) => switch (placement) {
    AdPlacement.homeNative => homeNative,
    AdPlacement.bookNative => bookNative,
    AdPlacement.bannerReports ||
    AdPlacement.bannerAccounts ||
    AdPlacement.bannerBookPeriods => banner,
    AdPlacement.interstitialAfterSave => interstitial,
    AdPlacement.rewardedAiUses => rewarded,
  };
}
