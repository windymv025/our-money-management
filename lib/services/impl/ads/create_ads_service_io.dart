import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:our_money/services/ads_service.dart';
import 'package:our_money/services/impl/ads/ad_unit_ids.dart';
import 'package:our_money/services/impl/ads/admob_ads_service.dart';
import 'package:our_money/services/impl/ads/no_ads_service.dart';

/// The [AdsService] of the app on mobile: AdMob on Android, nothing
/// elsewhere (iOS comes in P3). [useTestUnits] is true for the `dev` flavor,
/// which always uses Google's test units.
AdsService createAdsService({required bool useTestUnits}) =>
    defaultTargetPlatform == TargetPlatform.android
    ? AdMobAdsService(
        unitIds: useTestUnits ? AdUnitIds.test : AdUnitIds.production,
      )
    : const NoAdsService();
