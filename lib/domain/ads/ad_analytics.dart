import 'package:our_money/domain/ads/ad_placement.dart';

/// The Analytics events about ads (sent only after consent). They carry the
/// parameters [adPlacementParameter] and [adReasonParameter] and nothing
/// else.
enum AdEvent {
  /// An ad showed.
  shown('ad_shown'),

  /// An ad was closed.
  closed('ad_closed'),

  /// An ad failed to load or show.
  failed('ad_failed'),

  /// The "remove ads" link was tapped.
  removeAdsTapped('ad_remove_ads_tapped'),

  /// A rewarded video earned its reward.
  rewardGranted('ad_reward_granted');

  new(this.eventName);

  /// The Analytics event name.
  final String eventName;
}

/// The parameter with the [AdPlacement] key.
const String adPlacementParameter = 'placement';

/// The parameter with the reason (a failure or block reason key).
const String adReasonParameter = 'reason';

/// The parameters of an ad event: `placement`, and `reason` when given.
Map<String, String> adEventParameters({
  required AdPlacement placement,
  String? reason,
}) => {adPlacementParameter: placement.key, adReasonParameter: ?reason};

/// Why a load or a show failed. The [key] is the `reason` parameter.
enum AdFailureReason {
  /// The network had no ad.
  noFill('no_fill'),

  /// The device is offline.
  offline('offline'),

  /// The gate blocks ads.
  blocked('blocked'),

  /// Any other error.
  error('error');

  new(this.key);

  /// The name used in Analytics events.
  final String key;
}
