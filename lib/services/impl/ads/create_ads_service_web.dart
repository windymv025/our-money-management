import 'package:our_money/services/ads_service.dart';
import 'package:our_money/services/impl/ads/adsense_ads_service.dart';
import 'package:our_money/services/impl/ads/adsense_config.dart';
import 'package:our_money/services/impl/ads/no_ads_service.dart';
import 'package:our_money/services/impl/ads/sample_ads_service.dart';

/// The [AdsService] of the web app: AdSense when the build has an account
/// (`ADSENSE_CLIENT`, `ADSENSE_SLOT_BANNER`). Without one, `dev`
/// ([useTestUnits]) draws a sample banner and `prod` shows nothing.
AdsService createAdsService({required bool useTestUnits}) {
  const config = AdSenseConfig.fromEnvironment;
  if (config.isValid) {
    return AdSenseAdsService(config: config, testAds: useTestUnits);
  }
  return useTestUnits ? SampleAdsService() : const NoAdsService();
}
