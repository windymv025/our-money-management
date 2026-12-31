import 'package:meta/meta.dart';

/// The screens that may carry a banner (`ads_banner_screens`).
enum AdBannerScreen {
  /// Reports.
  reports('reports'),

  /// Accounts.
  accounts('accounts'),

  /// The Book's Week and Month views.
  bookPeriods('book_periods');

  new(this.key);

  /// The name used in `ads_banner_screens`.
  final String key;
}

/// The Remote Config keys of the ads settings (`snake_case`).
abstract final class AdsKeys {
  /// Whether ads are shown at all.
  static const String enabled = 'ads_enabled';

  /// Whether ads are shown in the web app too (needs `ads_enabled`).
  static const String webEnabled = 'ads_web_enabled';

  /// Whether the rewarded video is offered.
  static const String rewardedEnabled = 'ads_rewarded_enabled';

  /// Whether the Home native card is on. Home is gone (Story 24.15): unused.
  static const String homeNativeEnabled = 'ads_home_native_enabled';

  /// Whether the Book native cards are on.
  static const String bookNativeEnabled = 'ads_book_native_enabled';

  /// Whether banners are on.
  static const String bannerEnabled = 'ads_banner_enabled';

  /// Whether the interstitial is on.
  static const String interstitialEnabled = 'ads_interstitial_enabled';

  /// Day blocks between two native cards in the Book.
  static const String bookNativeEveryDays = 'ads_book_native_every_days';

  /// Native cards in the Book, at most, per period.
  static const String bookNativeMaxPerPeriod = 'ads_book_native_max_per_period';

  /// Hours a dismissed native card stays hidden.
  static const String nativeDismissHours = 'ads_native_dismiss_hours';

  /// The screens with a banner, comma separated.
  static const String bannerScreens = 'ads_banner_screens';

  /// Valid saves before an interstitial, at least.
  static const String interstitialMinSaves = 'ads_interstitial_min_saves';

  /// Minutes between two interstitials, at least.
  static const String interstitialMinIntervalMinutes =
      'ads_interstitial_min_interval_minutes';

  /// Interstitials per day, at most.
  static const String interstitialMaxPerDay = 'ads_interstitial_max_per_day';

  /// Days after the household was created without an interstitial.
  static const String interstitialGraceDays = 'ads_interstitial_grace_days';

  /// Milliseconds the "saved" snackbar shows before the interstitial.
  static const String interstitialSnackbarMs = 'ads_interstitial_snackbar_ms';

  /// Extra AI uses a rewarded video gives.
  static const String rewardedAiUses = 'ads_rewarded_ai_uses';

  /// Rewarded videos per day, at most.
  static const String rewardedMaxPerDay = 'ads_rewarded_max_per_day';

  /// Every ads key.
  static const List<String> all = [
    enabled,
    webEnabled,
    rewardedEnabled,
    homeNativeEnabled,
    bookNativeEnabled,
    bannerEnabled,
    interstitialEnabled,
    bookNativeEveryDays,
    bookNativeMaxPerPeriod,
    nativeDismissHours,
    bannerScreens,
    interstitialMinSaves,
    interstitialMinIntervalMinutes,
    interstitialMaxPerDay,
    interstitialGraceDays,
    interstitialSnackbarMs,
    rewardedAiUses,
    rewardedMaxPerDay,
  ];
}

/// The ads settings, read by [parseAdsConfig].
///
/// Remote Config only tunes numbers and switches: no value here opens a place
/// where ads never show (see `adsEligibility`).
@immutable
final class AdsConfig {
  /// Creates the settings; the defaults are the bundled ones.
  const new({
    this.enabled = false,
    this.webEnabled = false,
    this.rewardedEnabled = false,
    this.homeNativeEnabled = true,
    this.bookNativeEnabled = true,
    this.bannerEnabled = true,
    this.interstitialEnabled = true,
    this.bookNativeEveryDays = 8,
    this.bookNativeMaxPerPeriod = 3,
    this.nativeDismissHours = 24,
    this.bannerScreens = const {
      AdBannerScreen.reports,
      AdBannerScreen.accounts,
      AdBannerScreen.bookPeriods,
    },
    this.interstitialMinSaves = 4,
    this.interstitialMinIntervalMinutes = 10,
    this.interstitialMaxPerDay = 4,
    this.interstitialGraceDays = 3,
    this.interstitialSnackbarMs = 800,
    this.rewardedAiUses = 5,
    this.rewardedMaxPerDay = 3,
    this.invalidKeys = const {},
  });

  /// The bundled defaults.
  static const AdsConfig defaults = AdsConfig();

  /// Whether ads are shown at all (`ads_enabled`).
  final bool enabled;

  /// Whether ads are shown in the web app too (`ads_web_enabled`).
  final bool webEnabled;

  /// Whether the rewarded video is offered (`ads_rewarded_enabled`).
  final bool rewardedEnabled;

  /// Whether the Home native card is on. Home is gone (Story 24.15): unused.
  final bool homeNativeEnabled;

  /// Whether the Book native cards are on.
  final bool bookNativeEnabled;

  /// Whether banners are on.
  final bool bannerEnabled;

  /// Whether the interstitial is on.
  final bool interstitialEnabled;

  /// Day blocks between two native cards in the Book (1-60).
  final int bookNativeEveryDays;

  /// Native cards in the Book per period, at most (0-10).
  final int bookNativeMaxPerPeriod;

  /// Hours a dismissed native card stays hidden (1-720).
  final int nativeDismissHours;

  /// The screens with a banner.
  final Set<AdBannerScreen> bannerScreens;

  /// Valid saves before an interstitial, at least (1-50).
  final int interstitialMinSaves;

  /// Minutes between two interstitials, at least (1-1440).
  final int interstitialMinIntervalMinutes;

  /// Interstitials per day, at most (0-20).
  final int interstitialMaxPerDay;

  /// Days after the household was created without an interstitial (0-30).
  final int interstitialGraceDays;

  /// Milliseconds of the "saved" snackbar before the video (300-3000).
  final int interstitialSnackbarMs;

  /// Extra AI uses of one rewarded video (1-50).
  final int rewardedAiUses;

  /// Rewarded videos per day, at most (0-10).
  final int rewardedMaxPerDay;

  /// Keys whose value could not be read and fell back to the default.
  final Set<String> invalidKeys;

  List<Object> get _fields => [
    enabled,
    webEnabled,
    rewardedEnabled,
    homeNativeEnabled,
    bookNativeEnabled,
    bannerEnabled,
    interstitialEnabled,
    bookNativeEveryDays,
    bookNativeMaxPerPeriod,
    nativeDismissHours,
    bannerScreens.map((screen) => screen.key).join('+'),
    interstitialMinSaves,
    interstitialMinIntervalMinutes,
    interstitialMaxPerDay,
    interstitialGraceDays,
    interstitialSnackbarMs,
    rewardedAiUses,
    rewardedMaxPerDay,
    (invalidKeys.toList()..sort()).join('+'),
  ];

  @override
  bool operator ==(Object other) {
    if (other is! AdsConfig) return false;
    final a = _fields;
    final b = other._fields;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_fields);

  @override
  String toString() => 'AdsConfig(enabled: $enabled, invalid: $invalidKeys)';
}

final RegExp _integer = RegExp(r'^-?\d{1,9}$');

/// Reads the ads settings from the raw Remote Config strings [raw] (key to
/// value). A missing key gives its default. A value of the wrong type or out
/// of range gives the default and the key (never the value) goes to
/// [AdsConfig.invalidKeys]. Never throws.
AdsConfig parseAdsConfig(Map<String, String> raw) {
  const defaults = AdsConfig.defaults;
  final invalid = <String>{};

  String? value(String key) => raw[key]?.trim();

  bool boolean(String key, {required bool fallback}) {
    final text = value(key)?.toLowerCase();
    if (text == null) return fallback;
    if (text == 'true') return true;
    if (text == 'false') return false;
    invalid.add(key);
    return fallback;
  }

  int number(
    String key, {
    required int min,
    required int max,
    required int fallback,
  }) {
    final text = value(key);
    if (text == null) return fallback;
    if (_integer.hasMatch(text)) {
      final parsed = int.parse(text);
      if (parsed >= min && parsed <= max) return parsed;
    }
    invalid.add(key);
    return fallback;
  }

  Set<AdBannerScreen> screens() {
    final text = value(AdsKeys.bannerScreens);
    if (text == null || text.isEmpty) return defaults.bannerScreens;
    final known = <AdBannerScreen>{};
    var foreign = false;
    for (final part in text.split(',')) {
      final name = part.trim().toLowerCase();
      if (name.isEmpty) continue;
      final match = AdBannerScreen.values.where((s) => s.key == name);
      if (match.isEmpty) {
        foreign = true;
      } else {
        known.add(match.first);
      }
    }
    if (foreign) invalid.add(AdsKeys.bannerScreens);
    return known.isEmpty ? defaults.bannerScreens : Set.unmodifiable(known);
  }

  return AdsConfig(
    enabled: boolean(AdsKeys.enabled, fallback: defaults.enabled),
    webEnabled: boolean(AdsKeys.webEnabled, fallback: defaults.webEnabled),
    rewardedEnabled: boolean(
      AdsKeys.rewardedEnabled,
      fallback: defaults.rewardedEnabled,
    ),
    homeNativeEnabled: boolean(
      AdsKeys.homeNativeEnabled,
      fallback: defaults.homeNativeEnabled,
    ),
    bookNativeEnabled: boolean(
      AdsKeys.bookNativeEnabled,
      fallback: defaults.bookNativeEnabled,
    ),
    bannerEnabled: boolean(
      AdsKeys.bannerEnabled,
      fallback: defaults.bannerEnabled,
    ),
    interstitialEnabled: boolean(
      AdsKeys.interstitialEnabled,
      fallback: defaults.interstitialEnabled,
    ),
    bookNativeEveryDays: number(
      AdsKeys.bookNativeEveryDays,
      min: 1,
      max: 60,
      fallback: defaults.bookNativeEveryDays,
    ),
    bookNativeMaxPerPeriod: number(
      AdsKeys.bookNativeMaxPerPeriod,
      min: 0,
      max: 10,
      fallback: defaults.bookNativeMaxPerPeriod,
    ),
    nativeDismissHours: number(
      AdsKeys.nativeDismissHours,
      min: 1,
      max: 720,
      fallback: defaults.nativeDismissHours,
    ),
    bannerScreens: screens(),
    interstitialMinSaves: number(
      AdsKeys.interstitialMinSaves,
      min: 1,
      max: 50,
      fallback: defaults.interstitialMinSaves,
    ),
    interstitialMinIntervalMinutes: number(
      AdsKeys.interstitialMinIntervalMinutes,
      min: 1,
      max: 1440,
      fallback: defaults.interstitialMinIntervalMinutes,
    ),
    interstitialMaxPerDay: number(
      AdsKeys.interstitialMaxPerDay,
      min: 0,
      max: 20,
      fallback: defaults.interstitialMaxPerDay,
    ),
    interstitialGraceDays: number(
      AdsKeys.interstitialGraceDays,
      min: 0,
      max: 30,
      fallback: defaults.interstitialGraceDays,
    ),
    interstitialSnackbarMs: number(
      AdsKeys.interstitialSnackbarMs,
      min: 300,
      max: 3000,
      fallback: defaults.interstitialSnackbarMs,
    ),
    rewardedAiUses: number(
      AdsKeys.rewardedAiUses,
      min: 1,
      max: 50,
      fallback: defaults.rewardedAiUses,
    ),
    rewardedMaxPerDay: number(
      AdsKeys.rewardedMaxPerDay,
      min: 0,
      max: 10,
      fallback: defaults.rewardedMaxPerDay,
    ),
    invalidKeys: Set.unmodifiable(invalid),
  );
}
