import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/widgets.dart' show SizedBox, Widget;
import 'package:our_money/domain/ads/web_ads_check.dart';
import 'package:our_money/services/ads_service.dart';

/// An [AdsService] that answers from a script and counts every call; no SDK,
/// no network. Used by unit, widget and `integration_test` tests.
///
/// By default every load fails with no fill and every show fails; set the
/// `...Result` fields to script other answers.
class FakeAdsService implements AdsService {
  /// What [loadNative] answers.
  AdLoadResult Function(AdPlacement placement) nativeResult = (_) =>
      const AdLoadFailed(AdFailure.noFill());

  /// What [loadBanner] answers.
  AdLoadResult Function(AdPlacement placement) bannerResult = (_) =>
      const AdLoadFailed(AdFailure.noFill());

  /// What [buildView] answers; by default nothing visible.
  Widget Function(AdHandle handle) view = _emptyView;

  static Widget _emptyView(AdHandle handle) => const SizedBox.shrink();

  /// When set, [loadBanner] waits for it before it answers.
  Future<void>? bannerWait;

  /// What [showInterstitial] answers.
  AdShowResult interstitialResult = const AdShowFailed(AdFailure.noFill());

  /// What [showRewarded] answers.
  AdShowResult rewardedResult = const AdShowFailed(AdFailure.noFill());

  /// The policies passed to [initialize], in order.
  final List<AdRequestPolicy> initializeCalls = [];

  /// The placements passed to [loadNative], in order.
  final List<AdPlacement> nativeLoads = [];

  /// The placements passed to [loadBanner], in order.
  final List<AdPlacement> bannerLoads = [];

  /// How often [preloadInterstitial] was called.
  int preloadCalls = 0;

  /// How often [showInterstitial] was called.
  int interstitialShows = 0;

  /// The `(customData, userId)` of every [showRewarded] call, in order.
  final List<({String customData, String userId})> rewardedShows = [];

  /// How often [dispose] was called.
  int disposeCalls = 0;

  /// A handle for [placement] that records its [FakeAdHandle.dispose].
  static FakeAdHandle handle(AdPlacement placement) => FakeAdHandle(placement);

  @override
  Future<void> initialize(AdRequestPolicy policy) async {
    initializeCalls.add(policy);
  }

  @override
  Future<AdLoadResult> loadNative(AdPlacement placement) async {
    nativeLoads.add(placement);
    return nativeResult(placement);
  }

  @override
  Future<AdLoadResult> loadBanner(AdPlacement placement, double width) async {
    bannerLoads.add(placement);
    await bannerWait;
    return bannerResult(placement);
  }

  @override
  Widget buildView(AdHandle handle) => view(handle);

  @override
  Future<void> preloadInterstitial() async {
    preloadCalls++;
  }

  @override
  Future<AdShowResult> showInterstitial() async {
    interstitialShows++;
    return interstitialResult;
  }

  @override
  Future<AdShowResult> showRewarded({
    required String customData,
    required String userId,
  }) async {
    rewardedShows.add((customData: customData, userId: userId));
    return rewardedResult;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

/// An [AdHandle] that remembers it was disposed.
class FakeAdHandle implements AdHandle {
  /// Creates a handle for [placement].
  new(this.placement);

  @override
  final AdPlacement placement;

  @override
  final ValueNotifier<bool> unfilled = ValueNotifier(false);

  /// How often [dispose] was called.
  int disposeCalls = 0;

  @override
  void dispose() {
    disposeCalls++;
  }
}

/// A [WebAdsCheck] that answers [clear].
class FakeWebAdsCheck implements WebAdsCheck {
  /// What [isClear] answers.
  bool clear = true;

  /// The households asked about, in order.
  final List<String> calls = [];

  @override
  Future<bool> isClear(String householdId) async {
    calls.add(householdId);
    return clear;
  }
}
