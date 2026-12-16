import 'package:our_money/services/ads_service.dart';
import 'package:our_money/services/impl/ads/no_ads_service.dart';

/// The [AdsService] of the app on web: never an ad, and the ad SDK is not
/// even compiled in.
AdsService createAdsService({required bool useTestUnits}) =>
    const NoAdsService();
