import 'package:our_money/domain/ads/ad_placement.dart';
import 'package:our_money/domain/ads/ads_config.dart';

/// Whether the thin banner shows now: the [screen] (`null` for any screen
/// without a banner) is one of the [bannerScreens] of the settings,
/// [bannerEnabled] is on and the gate allows ads ([adsAllowed]), and neither
/// the keyboard ([keyboardOpen]) nor the multi-select bar ([selecting]) is
/// up. Pure.
bool bannerVisible({
  required AdBannerScreen? screen,
  required Set<AdBannerScreen> bannerScreens,
  required bool bannerEnabled,
  required bool adsAllowed,
  required bool keyboardOpen,
  required bool selecting,
}) {
  if (screen == null || !bannerEnabled || !adsAllowed) return false;
  if (keyboardOpen || selecting) return false;
  return bannerScreens.contains(screen);
}

/// The [AdPlacement] (Analytics `placement`) of the banner of [screen].
AdPlacement bannerPlacementOf(AdBannerScreen screen) => switch (screen) {
  AdBannerScreen.reports => AdPlacement.bannerReports,
  AdBannerScreen.accounts => AdPlacement.bannerAccounts,
  AdBannerScreen.bookPeriods => AdPlacement.bannerBookPeriods,
};
