import 'package:google_mobile_ads/google_mobile_ads.dart' as gma;
import 'package:our_money/domain/ads/ad_request_options.dart';

/// The SDK request for [options]: non-personalized with the `npa=1` extra,
/// and no keywords, content URL or other targeting. Pure, so a unit test can
/// check what reaches the SDK without a platform channel.
gma.AdRequest toAdRequest(AdRequestOptions options) => gma.AdRequest(
  nonPersonalizedAds: options.nonPersonalized,
  extras: options.extras,
);

/// The SDK-wide configuration for [options]: the content rating cap only.
gma.RequestConfiguration toRequestConfiguration(AdRequestOptions options) =>
    gma.RequestConfiguration(maxAdContentRating: options.maxAdContentRating);
