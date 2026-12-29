import 'package:flutter/widgets.dart' show SizedBox, Widget;
import 'package:our_money/services/ads_service.dart';

/// [AdsService] that never shows an ad: for a platform or a build without an
/// ad network, and while the gate blocks ads. Initializes nothing and
/// touches no SDK; every load and show answers "blocked".
final class NoAdsService implements AdsService {
  /// Creates the service.
  const new();

  @override
  Future<void> initialize(AdRequestPolicy policy) async {}

  @override
  Future<AdLoadResult> loadNative(AdPlacement placement) async =>
      const AdLoadFailed.blocked();

  @override
  Future<AdLoadResult> loadBanner(AdPlacement placement, double width) async =>
      const AdLoadFailed.blocked();

  @override
  Widget buildView(AdHandle handle) => const SizedBox.shrink();

  @override
  Future<void> preloadInterstitial() async {}

  @override
  Future<AdShowResult> showInterstitial() async =>
      const AdShowFailed(AdFailure.blocked());

  @override
  Future<AdShowResult> showRewarded({
    required String customData,
    required String userId,
  }) async => const AdShowFailed(AdFailure.blocked());

  @override
  Future<void> dispose() async {}
}
