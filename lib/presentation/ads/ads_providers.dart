import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ads_state_store.dart';
import 'package:our_money/domain/ads/ads_config.dart';
import 'package:our_money/domain/ads/ads_eligibility.dart' as gate;
import 'package:our_money/domain/ads/ads_eligibility.dart'
    show AdsContext, AdsDecision;
import 'package:our_money/domain/ads/ads_state_store.dart';
import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/presentation/announcements/announcement_controller.dart';
import 'package:our_money/presentation/applock/app_lock_controller.dart';
import 'package:our_money/services/ads_service.dart';
import 'package:our_money/services/feature_flags.dart';
import 'package:our_money/services/impl/ads/no_ads_service.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'ads_providers.g.dart';

/// Fixed `reason` of the report about ads settings that cannot be read.
const String invalidAdsConfigReason = 'invalid ads config';

/// The app's single [AdsService]: [NoAdsService] by default; `bootstrap`
/// overrides it with AdMob on Android and AdSense on web. Tests override it with a
/// `FakeAdsService`.
@Riverpod(keepAlive: true)
AdsService adsService(Ref ref) => const NoAdsService();

/// Where this device keeps its ads counters: in memory by default;
/// `bootstrap` overrides it with `shared_preferences`. Cleared on sign-out.
@Riverpod(keepAlive: true)
AdsStateStore adsStateStore(Ref ref) => MemoryAdsStateStore();

/// The sets of invalid keys already reported, so each set is reported once.
@Riverpod(keepAlive: true)
Set<String> reportedAdsConfigKeys(Ref ref) => <String>{};

/// The ads settings of Remote Config ([parseAdsConfig] of the raw values).
/// Wrong values fall back to the defaults, and the keys (never the values)
/// are reported once to the `ErrorReporter`.
@Riverpod(keepAlive: true)
AdsConfig adsConfig(Ref ref) {
  final raw = ref.watch(currentFeatureFlagsProvider.select((v) => v.adsValues));
  final config = parseAdsConfig(raw);
  // Keys the Remote Config reader already reported (`ads_enabled`) are not
  // reported again.
  final known = ref.watch(
    currentFeatureFlagsProvider.select((v) => v.invalidKeys),
  );
  final fresh = config.invalidKeys.difference(known);
  if (fresh.isNotEmpty) {
    final error = InvalidRemoteConfigError(fresh);
    final reported = ref.read(reportedAdsConfigKeysProvider);
    if (reported.add(error.keys.join(','))) {
      unawaited(
        ref
            .read(errorReporterProvider)
            .recordError(
              error,
              StackTrace.current,
              reason: invalidAdsConfigReason,
            ),
      );
    }
  }
  return config;
}

/// Whether ads may show now ([gate.adsEligibility]): re-evaluated at once
/// when the setting, the household, its plan, the consent, the app lock or
/// the update screen changes. `is_child` does not exist yet (FR-47), so
/// the child condition is always false.
///
/// On web it also needs `ads_web_enabled`, a consent to terms that name the
/// web ads, and a household known to have Ăn uống off.
@Riverpod(keepAlive: true)
AdsDecision adsEligibility(Ref ref) {
  // Loading or failed counts as not Free: a paid household must never see
  // ads while its plan is unknown.
  final plan = ref.watch(householdPlanProvider).value;
  final isWeb = ref.watch(isWebProvider);
  return gate.adsEligibility(
    AdsContext(
      adsEnabled: ref.watch(adsConfigProvider.select((c) => c.enabled)),
      isWeb: isWeb,
      isFreePlan: plan == HouseholdPlanTier.free,
      isChild: false,
      webAdsEnabled: ref.watch(adsConfigProvider.select((c) => c.webEnabled)),
      webAdsTermsAccepted:
          ref.watch(
            consentStateProvider.select((s) => s.value?.policy.namesWebAds),
          ) ??
          false,
      mayHoldHealthData:
          isWeb &&
          ref.watch(
            nutritionSettingsProvider.select(
              (s) => s.isLoading || s.hasError || (s.value?.enabled ?? true),
            ),
          ),
      consentAccepted:
          ref.watch(
            consentStateProvider.select((s) => s.value?.coreAccepted),
          ) ??
          false,
      isLocked:
          ref.watch(appLockControllerProvider.select((s) => s.locked)) ||
          ref.watch(updateRequiredProvider),
    ),
  );
}

/// Keeps the ad SDK in line with the gate: starts it the first time the gate
/// allows ads (lazy), and releases every loaded ad when the gate goes from
/// allowed to blocked. Watched by the root widget.
@Riverpod(keepAlive: true)
void adsLifecycle(Ref ref) {
  var wasAllowed = false;
  ref.listen(adsEligibilityProvider, (_, decision) {
    final service = ref.read(adsServiceProvider);
    if (decision.isAllowed) {
      wasAllowed = true;
      unawaited(service.initialize(AdRequestPolicy()));
    } else if (wasAllowed) {
      wasAllowed = false;
      unawaited(service.dispose());
    }
  }, fireImmediately: true);
}
