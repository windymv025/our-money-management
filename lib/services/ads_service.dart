import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart' show Widget;
import 'package:our_money/domain/ads/ad_analytics.dart';
import 'package:our_money/domain/ads/ad_placement.dart';
import 'package:our_money/domain/ads/ad_request_options.dart';

export 'package:our_money/domain/ads/ad_analytics.dart' show AdFailureReason;
export 'package:our_money/domain/ads/ad_placement.dart' show AdPlacement;

/// Shows ads (Epic 17, AD-32). The port exposes no ad SDK type: the adapter
/// builds the ad's view ([buildView]) and the app only places it in its own
/// frame.
///
/// Nothing of the ledger goes through this port. The adapter initializes its
/// SDK lazily, at the first load that the gate allows.
/// Every method never throws; a problem is an [AdFailure] in the result.
abstract interface class AdsService {
  /// Prepares the SDK for requests that follow [policy]. Safe to call again.
  Future<void> initialize(AdRequestPolicy policy);

  /// Loads a native ad for [placement].
  Future<AdLoadResult> loadNative(AdPlacement placement);

  /// Loads an adaptive banner of [width] logical pixels for [placement].
  Future<AdLoadResult> loadBanner(AdPlacement placement, double width);

  /// The widget of the loaded ad [handle]. Not selectable and not drawn over
  /// by the app.
  Widget buildView(AdHandle handle);

  /// Loads an interstitial ahead of time, so it can show without waiting.
  Future<void> preloadInterstitial();

  /// Shows the preloaded interstitial; completes when it is closed. Fails
  /// with [AdFailureReason.noFill] when none is ready.
  Future<AdShowResult> showInterstitial();

  /// Shows a rewarded video for the ticket [customData] of user [userId];
  /// completes when it is closed. The client never credits the reward: the
  /// server does, from the network's signed callback.
  Future<AdShowResult> showRewarded({
    required String customData,
    required String userId,
  });

  /// Releases every loaded ad and the preloaded videos. The service can load
  /// again afterwards.
  Future<void> dispose();
}

/// How requests are made: [options] go to every request.
final class AdRequestPolicy {
  /// Creates the policy; by default the options of [buildAdRequestOptions].
  new({AdRequestOptions? options})
    : options = options ?? buildAdRequestOptions();

  /// The options of every request.
  final AdRequestOptions options;
}

/// A loaded ad that belongs to one placement. Call [dispose] when its view
/// leaves the screen.
abstract interface class AdHandle {
  /// Where the ad was loaded for.
  AdPlacement get placement;

  /// Becomes `true` when the network turns out to have no ad after the view
  /// is on the screen (AdSense answers only then); the app then takes the
  /// place away. `null` when the load already gave the answer.
  ValueListenable<bool>? get unfilled;

  /// Releases the ad. Safe to call again.
  void dispose();
}

/// The answer to a load.
sealed class AdLoadResult {
  const new();
}

/// An ad is ready: show its view with [AdsService.buildView].
final class AdLoaded extends AdLoadResult {
  /// Creates the result.
  const new(this.handle);

  /// The loaded ad.
  final AdHandle handle;
}

/// No ad could be loaded; the screen shows nothing in its place.
final class AdLoadFailed extends AdLoadResult {
  /// Creates the result.
  const new(this.failure);

  /// A load blocked by the gate.
  const new blocked() : failure = const AdFailure.blocked();

  /// Why.
  final AdFailure failure;
}

/// The answer to a show.
sealed class AdShowResult {
  const new();
}

/// The video showed to its end and was closed.
final class AdShown extends AdShowResult {
  /// Creates the result.
  const new();
}

/// The user closed the video before its end.
final class AdDismissed extends AdShowResult {
  /// Creates the result.
  const new();
}

/// The video could not show.
final class AdShowFailed extends AdShowResult {
  /// Creates the result.
  const new(this.failure);

  /// Why.
  final AdFailure failure;
}

/// Why an ad could not load or show. Holds a reason only, never a message
/// from the network (it could carry content).
sealed class AdFailure {
  const new();

  /// The network had no ad.
  const factory noFill() = AdNoFill;

  /// The device is offline.
  const factory offline() = AdOffline;

  /// The gate blocks ads.
  const factory blocked() = AdBlocked;

  /// Any other error.
  const factory error() = AdError;

  /// The reason, for logs and Analytics.
  AdFailureReason get reason;
}

/// The network had no ad.
final class AdNoFill extends AdFailure {
  /// Creates the failure.
  const new();

  @override
  AdFailureReason get reason => AdFailureReason.noFill;
}

/// The device is offline.
final class AdOffline extends AdFailure {
  /// Creates the failure.
  const new();

  @override
  AdFailureReason get reason => AdFailureReason.offline;
}

/// The gate blocks ads.
final class AdBlocked extends AdFailure {
  /// Creates the failure.
  const new();

  @override
  AdFailureReason get reason => AdFailureReason.blocked;
}

/// Any other error.
final class AdError extends AdFailure {
  /// Creates the failure.
  const new();

  @override
  AdFailureReason get reason => AdFailureReason.error;
}
