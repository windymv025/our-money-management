/// The places an ad can show (Epic 17). The [key] is the `placement`
/// parameter of the Analytics events.
enum AdPlacement {
  /// Native card on Home, which is gone (Story 24.15): unused.
  homeNative('home_native'),

  /// Native card between day blocks of the Book.
  bookNative('book_native'),

  /// Thin banner on Reports.
  bannerReports('banner_reports'),

  /// Thin banner on Accounts.
  bannerAccounts('banner_accounts'),

  /// Thin banner on the Book's Week and Month views.
  bannerBookPeriods('banner_book_periods'),

  /// Interstitial after saving a new transaction.
  interstitialAfterSave('interstitial_after_save'),

  /// Rewarded video for extra AI uses.
  rewardedAiUses('rewarded_ai_uses');

  new(this.key);

  /// The name used in Analytics events.
  final String key;
}
