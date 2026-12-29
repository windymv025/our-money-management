import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart' show Orientation, SizedBox, Widget;
import 'package:google_mobile_ads/google_mobile_ads.dart' as gma;
import 'package:our_money/services/ads_service.dart';
import 'package:our_money/services/impl/ads/ad_request_mapper.dart';
import 'package:our_money/services/impl/ads/ad_unit_ids.dart';

/// How long a load may take before it fails.
const Duration adLoadTimeout = Duration(seconds: 10);

/// [AdsService] on Google AdMob (`google_mobile_ads`), for the Android app.
///
/// The only file that imports the SDK (AD-1, AD-32). The SDK starts at the
/// first call of [initialize] (the app calls it when the gate first allows
/// ads), never at app start and never on web. Every request is built from
/// the options of the policy ([toAdRequest]): non-personalized (`npa=1`),
/// rating `PG`, no keyword, content URL or custom targeting. A failure is
/// swallowed into an [AdFailure]; the network's message is dropped.
///
/// [dispose] ends the session: loads that follow answer "blocked" until
/// [initialize] is called again, and an ad still loading when it is called is
/// released when it arrives.
final class AdMobAdsService implements AdsService {
  /// Creates the service with the ad units of the flavor.
  new({required this._unitIds, this.loadTimeout = adLoadTimeout});

  final AdUnitIds _unitIds;

  /// How long a load may take before it fails with an error.
  final Duration loadTimeout;

  AdRequestPolicy? _policy;
  Future<void>? _initializing;
  final Set<_AdMobHandle> _handles = {};
  gma.InterstitialAd? _interstitial;
  bool _loadingInterstitial = false;

  // Bumped by dispose(): a load that started before it must not keep its ad.
  int _epoch = 0;

  @override
  Future<void> initialize(AdRequestPolicy policy) {
    _policy = policy;
    final running = _initializing;
    if (running != null) return running;
    Future<void>? future;
    future = _start(policy).then((started) {
      // Only the start that is still current may allow another try.
      if (!started && identical(_initializing, future)) _initializing = null;
    });
    return _initializing = future;
  }

  Future<bool> _start(AdRequestPolicy policy) async {
    try {
      await gma.MobileAds.instance.updateRequestConfiguration(
        toRequestConfiguration(policy.options),
      );
      await gma.MobileAds.instance.initialize();
      return true;
    } on Object {
      // Loads that follow fail on their own; try again at the next call.
      return false;
    }
  }

  gma.AdRequest? _request() {
    final policy = _policy;
    return policy == null ? null : toAdRequest(policy.options);
  }

  static AdFailure _failureOf(gma.LoadAdError error) => switch (error.code) {
    3 => const AdFailure.noFill(),
    2 => const AdFailure.offline(),
    _ => const AdFailure.error(),
  };

  /// Completes [done] with [fallback] after [loadTimeout]; cancel the timer
  /// when [done] completes.
  Timer _timeout<T>(Completer<T> done, T fallback) => Timer(loadTimeout, () {
    if (!done.isCompleted) done.complete(fallback);
  });

  Future<AdLoadResult> _loadView(
    AdPlacement placement,
    gma.AdWithView Function(
      String unit,
      gma.AdRequest request,
      void Function(gma.Ad) onLoaded,
      void Function(gma.Ad, gma.LoadAdError) onFailed,
    )
    create,
  ) async {
    final request = _request();
    if (request == null) return const AdLoadFailed.blocked();
    final unit = _unitIds.forPlacement(placement);
    if (unit.isEmpty) return const AdLoadFailed(AdFailure.error());
    final epoch = _epoch;
    final done = Completer<AdLoadResult>();
    final timer = _timeout<AdLoadResult>(
      done,
      const AdLoadFailed(AdFailure.error()),
    );
    try {
      await _initializing;
      if (epoch != _epoch) return const AdLoadFailed.blocked();
      final ad = create(
        unit,
        request,
        (loaded) {
          if (done.isCompleted || epoch != _epoch) {
            unawaited(loaded.dispose());
            if (!done.isCompleted) done.complete(const AdLoadFailed.blocked());
            return;
          }
          final handle = _AdMobHandle(
            placement,
            loaded as gma.AdWithView,
            _handles.remove,
          );
          _handles.add(handle);
          done.complete(AdLoaded(handle));
        },
        (failed, error) {
          unawaited(failed.dispose());
          if (!done.isCompleted) {
            done.complete(AdLoadFailed(_failureOf(error)));
          }
        },
      );
      await ad.load();
    } on Object {
      if (!done.isCompleted) {
        done.complete(const AdLoadFailed(AdFailure.error()));
      }
    }
    try {
      return await done.future;
    } finally {
      timer.cancel();
    }
  }

  @override
  Future<AdLoadResult> loadNative(AdPlacement placement) => _loadView(
    placement,
    (unit, request, onLoaded, onFailed) => gma.NativeAd(
      adUnitId: unit,
      request: request,
      nativeTemplateStyle: gma.NativeTemplateStyle(
        templateType: gma.TemplateType.small,
      ),
      listener: gma.NativeAdListener(
        onAdLoaded: onLoaded,
        onAdFailedToLoad: onFailed,
      ),
    ),
  );

  @override
  Future<AdLoadResult> loadBanner(AdPlacement placement, double width) async {
    if (!width.isFinite || width.truncate() < 1) {
      return const AdLoadFailed(AdFailure.error());
    }
    if (_request() == null) return const AdLoadFailed.blocked();
    final epoch = _epoch;
    gma.AnchoredAdaptiveBannerAdSize? size;
    try {
      await _initializing;
      size =
          await gma.AdSize.getLargeAnchoredAdaptiveBannerAdSizeWithOrientation(
            Orientation.portrait,
            width.truncate(),
          );
    } on Object {
      return const AdLoadFailed(AdFailure.error());
    }
    if (epoch != _epoch) return const AdLoadFailed.blocked();
    if (size == null) return const AdLoadFailed(AdFailure.error());
    final adSize = size;
    return await _loadView(
      placement,
      (unit, request, onLoaded, onFailed) => gma.BannerAd(
        adUnitId: unit,
        size: adSize,
        request: request,
        listener: gma.BannerAdListener(
          onAdLoaded: onLoaded,
          onAdFailedToLoad: onFailed,
        ),
      ),
    );
  }

  @override
  Widget buildView(AdHandle handle) {
    if (handle is! _AdMobHandle || handle.disposed) {
      return const SizedBox.shrink();
    }
    return gma.AdWidget(ad: handle.ad);
  }

  @override
  Future<void> preloadInterstitial() async {
    final request = _request();
    final unit = _unitIds.interstitial;
    if (request == null ||
        unit.isEmpty ||
        _interstitial != null ||
        _loadingInterstitial) {
      return;
    }
    final epoch = _epoch;
    _loadingInterstitial = true;
    final timer = Timer(loadTimeout, () {
      if (epoch == _epoch) _loadingInterstitial = false;
    });
    try {
      await _initializing;
      if (epoch != _epoch) return;
      await gma.InterstitialAd.load(
        adUnitId: unit,
        request: request,
        adLoadCallback: gma.InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            timer.cancel();
            if (epoch != _epoch || _interstitial != null) {
              unawaited(ad.dispose());
              return;
            }
            _loadingInterstitial = false;
            _interstitial = ad;
          },
          onAdFailedToLoad: (error) {
            timer.cancel();
            if (epoch == _epoch) _loadingInterstitial = false;
          },
        ),
      );
    } on Object {
      timer.cancel();
      if (epoch == _epoch) _loadingInterstitial = false;
    }
  }

  @override
  Future<AdShowResult> showInterstitial() async {
    final ad = _interstitial;
    if (ad == null) return const AdShowFailed(AdFailure.noFill());
    _interstitial = null;
    final done = Completer<AdShowResult>();
    ad.fullScreenContentCallback =
        gma.FullScreenContentCallback<gma.InterstitialAd>(
          onAdDismissedFullScreenContent: (ad) {
            unawaited(ad.dispose());
            if (!done.isCompleted) done.complete(const AdShown());
          },
          onAdFailedToShowFullScreenContent: (ad, error) {
            unawaited(ad.dispose());
            if (!done.isCompleted) {
              done.complete(const AdShowFailed(AdFailure.error()));
            }
          },
        );
    try {
      await ad.show();
    } on Object {
      unawaited(ad.dispose());
      if (!done.isCompleted) {
        done.complete(const AdShowFailed(AdFailure.error()));
      }
    }
    return await done.future;
  }

  @override
  Future<AdShowResult> showRewarded({
    required String customData,
    required String userId,
  }) async {
    final request = _request();
    if (request == null) return const AdShowFailed(AdFailure.blocked());
    final unit = _unitIds.rewarded;
    if (unit.isEmpty) return const AdShowFailed(AdFailure.error());
    final epoch = _epoch;
    final loaded = Completer<gma.RewardedAd?>();
    AdFailure? loadFailure;
    final timer = _timeout<gma.RewardedAd?>(loaded, null);
    try {
      await _initializing;
      if (epoch != _epoch) return const AdShowFailed(AdFailure.blocked());
      await gma.RewardedAd.load(
        adUnitId: unit,
        request: request,
        rewardedAdLoadCallback: gma.RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            if (loaded.isCompleted || epoch != _epoch) {
              unawaited(ad.dispose());
              if (!loaded.isCompleted) {
                loadFailure = const AdFailure.blocked();
                loaded.complete(null);
              }
              return;
            }
            loaded.complete(ad);
          },
          onAdFailedToLoad: (error) {
            loadFailure = _failureOf(error);
            if (!loaded.isCompleted) loaded.complete(null);
          },
        ),
      );
    } on Object {
      if (!loaded.isCompleted) loaded.complete(null);
    }
    final gma.RewardedAd? ad;
    try {
      ad = await loaded.future;
    } finally {
      timer.cancel();
    }
    if (ad == null) return AdShowFailed(loadFailure ?? const AdFailure.error());
    if (epoch != _epoch) {
      unawaited(ad.dispose());
      return const AdShowFailed(AdFailure.blocked());
    }
    final done = Completer<AdShowResult>();
    var earned = false;
    ad.fullScreenContentCallback =
        gma.FullScreenContentCallback<gma.RewardedAd>(
          onAdDismissedFullScreenContent: (ad) {
            unawaited(ad.dispose());
            if (!done.isCompleted) {
              done.complete(earned ? const AdShown() : const AdDismissed());
            }
          },
          onAdFailedToShowFullScreenContent: (ad, error) {
            unawaited(ad.dispose());
            if (!done.isCompleted) {
              done.complete(const AdShowFailed(AdFailure.error()));
            }
          },
        );
    try {
      await ad.setServerSideOptions(
        gma.ServerSideVerificationOptions(
          userId: userId,
          customData: customData,
        ),
      );
      await ad.show(onUserEarnedReward: (ad, reward) => earned = true);
    } on Object {
      unawaited(ad.dispose());
      if (!done.isCompleted) {
        done.complete(const AdShowFailed(AdFailure.error()));
      }
    }
    return await done.future;
  }

  @override
  Future<void> dispose() async {
    _epoch++;
    _policy = null;
    _initializing = null;
    _loadingInterstitial = false;
    for (final handle in _handles.toList()) {
      handle.dispose();
    }
    _handles.clear();
    final interstitial = _interstitial;
    _interstitial = null;
    try {
      await interstitial?.dispose();
    } on Object {
      // Nothing to release.
    }
  }
}

final class _AdMobHandle implements AdHandle {
  new(this.placement, this.ad, this._onDispose);

  @override
  final AdPlacement placement;

  @override
  ValueListenable<bool>? get unfilled => null;

  final gma.AdWithView ad;
  final void Function(_AdMobHandle) _onDispose;
  bool disposed = false;

  @override
  void dispose() {
    if (disposed) return;
    disposed = true;
    _onDispose(this);
    unawaited(ad.dispose());
  }
}
