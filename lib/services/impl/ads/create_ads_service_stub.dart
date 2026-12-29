import 'package:our_money/services/ads_service.dart';
import 'package:our_money/services/impl/ads/no_ads_service.dart';

/// The [AdsService] of a platform that is neither mobile nor web: never an ad.
AdsService createAdsService({required bool useTestUnits}) =>
    const NoAdsService();
