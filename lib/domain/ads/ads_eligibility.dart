import 'package:meta/meta.dart';

/// Why ads may not show. The [key] is the `reason` of the Analytics events.
enum AdsBlockReason {
  /// `ads_enabled` is off.
  disabled('disabled'),

  /// The app runs on web and web ads (`ads_web_enabled`) are off.
  web('web'),

  /// The household is on a paid plan.
  paidPlan('paid_plan'),

  /// The member is a child.
  child('child'),

  /// On web: the household keeps health data (Ăn uống), or it is not known
  /// yet whether it does. The ad script could read it (AD-32, AD-35).
  healthData('health_data'),

  /// On web: the server has not confirmed yet that the household has no paid
  /// plan and no health data (`WebAdsCheck`).
  unconfirmed('unconfirmed'),

  /// The core-processing consent is not given; on web, not for terms that
  /// name the ads of the web app.
  noConsent('no_consent'),

  /// The app lock (S6) or the update screen (S7) is showing.
  locked('locked');

  new(this.key);

  /// The name used in Analytics events.
  final String key;
}

/// What [adsEligibility] decides on.
@immutable
final class AdsContext {
  /// Creates the context.
  const new({
    required this.adsEnabled,
    required this.isWeb,
    required this.isFreePlan,
    required this.isChild,
    required this.consentAccepted,
    required this.isLocked,
    this.webAdsEnabled = false,
    this.webAdsTermsAccepted = false,
    this.mayHoldHealthData = true,
    this.serverConfirmed = false,
  });

  /// `ads_enabled`.
  final bool adsEnabled;

  /// Whether the app runs on web.
  final bool isWeb;

  /// Whether the open household is on the Free plan.
  final bool isFreePlan;

  /// Whether the member is a child.
  final bool isChild;

  /// Whether the core-processing consent is given.
  final bool consentAccepted;

  /// Whether S6 (app lock) or S7 (update required) shows.
  final bool isLocked;

  /// `ads_web_enabled`. Only read on web.
  final bool webAdsEnabled;

  /// Whether the terms the user accepted name the ads of the web app
  /// (`webAdsPolicyVersion`). Only read on web.
  final bool webAdsTermsAccepted;

  /// Whether the open household has Ăn uống on, or that is not known. Only
  /// read on web.
  final bool mayHoldHealthData;

  /// Whether the server confirmed the plan and the health data of the open
  /// household on this visit (`WebAdsCheck`). Only read on web.
  final bool serverConfirmed;
}

/// The gate's answer.
@immutable
sealed class AdsDecision {
  const new();

  /// Whether ads may show.
  bool get isAllowed => this is AdsAllowed;
}

/// Ads may show.
@immutable
final class AdsAllowed extends AdsDecision {
  /// Creates the decision.
  const new();

  @override
  bool operator ==(Object other) => other is AdsAllowed;

  @override
  int get hashCode => 1;

  @override
  String toString() => 'AdsAllowed';
}

/// Ads may not show, for [reason].
@immutable
final class AdsBlocked extends AdsDecision {
  /// Creates the decision.
  const new(this.reason);

  /// The first condition that failed.
  final AdsBlockReason reason;

  @override
  bool operator ==(Object other) =>
      other is AdsBlocked && other.reason == reason;

  @override
  int get hashCode => reason.hashCode;

  @override
  String toString() => 'AdsBlocked(${reason.key})';
}

/// Whether ads may show: [AdsAllowed], or [AdsBlocked] with the first failing
/// condition, checked in this order: disabled, web, paid plan, child, health
/// data, unconfirmed, no consent, locked. No Remote Config value reaches past
/// it.
AdsDecision adsEligibility(AdsContext context) {
  if (!context.adsEnabled) return const AdsBlocked(AdsBlockReason.disabled);
  if (context.isWeb && !context.webAdsEnabled) {
    return const AdsBlocked(AdsBlockReason.web);
  }
  if (!context.isFreePlan) return const AdsBlocked(AdsBlockReason.paidPlan);
  if (context.isChild) return const AdsBlocked(AdsBlockReason.child);
  if (context.isWeb && context.mayHoldHealthData) {
    return const AdsBlocked(AdsBlockReason.healthData);
  }
  if (context.isWeb && !context.serverConfirmed) {
    return const AdsBlocked(AdsBlockReason.unconfirmed);
  }
  if (!context.consentAccepted ||
      (context.isWeb && !context.webAdsTermsAccepted)) {
    return const AdsBlocked(AdsBlockReason.noConsent);
  }
  if (context.isLocked) return const AdsBlocked(AdsBlockReason.locked);
  return const AdsAllowed();
}
