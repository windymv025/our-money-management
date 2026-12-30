import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/ads/ads_eligibility.dart';

AdsContext _with({
  bool adsEnabled = true,
  bool isWeb = false,
  bool isFreePlan = true,
  bool isChild = false,
  bool consentAccepted = true,
  bool isLocked = false,
  bool webAdsEnabled = false,
  bool webAdsTermsAccepted = false,
  bool mayHoldHealthData = true,
  bool serverConfirmed = false,
}) => AdsContext(
  adsEnabled: adsEnabled,
  isWeb: isWeb,
  isFreePlan: isFreePlan,
  isChild: isChild,
  consentAccepted: consentAccepted,
  isLocked: isLocked,
  webAdsEnabled: webAdsEnabled,
  webAdsTermsAccepted: webAdsTermsAccepted,
  mayHoldHealthData: mayHoldHealthData,
  serverConfirmed: serverConfirmed,
);

/// The web app with everything that web ads need, but what is given.
AdsContext _web({
  bool isFreePlan = true,
  bool isLocked = false,
  bool consentAccepted = true,
  bool webAdsTermsAccepted = true,
  bool mayHoldHealthData = false,
  bool serverConfirmed = true,
}) => _with(
  serverConfirmed: serverConfirmed,
  isWeb: true,
  webAdsEnabled: true,
  isFreePlan: isFreePlan,
  isLocked: isLocked,
  consentAccepted: consentAccepted,
  webAdsTermsAccepted: webAdsTermsAccepted,
  mayHoldHealthData: mayHoldHealthData,
);

void main() {
  group('adsEligibility', () {
    test('allows ads when every condition holds', () {
      expect(adsEligibility(_with()), const AdsAllowed());
      expect(adsEligibility(_with()).isAllowed, isTrue);
    });

    test('blocks with the reason of each failing condition', () {
      final cases = <AdsBlockReason, AdsContext>{
        AdsBlockReason.disabled: _with(adsEnabled: false),
        AdsBlockReason.web: _with(isWeb: true),
        AdsBlockReason.paidPlan: _with(isFreePlan: false),
        AdsBlockReason.child: _with(isChild: true),
        AdsBlockReason.noConsent: _with(consentAccepted: false),
        AdsBlockReason.locked: _with(isLocked: true),
      };
      for (final MapEntry(:key, :value) in cases.entries) {
        final decision = adsEligibility(value);
        expect(decision, AdsBlocked(key), reason: key.key);
        expect(decision.isAllowed, isFalse);
      }
    });

    test('checks in the order disabled, web, paid plan, child, no consent, '
        'locked', () {
      expect(
        adsEligibility(
          _with(
            adsEnabled: false,
            isWeb: true,
            isFreePlan: false,
            isChild: true,
            consentAccepted: false,
            isLocked: true,
          ),
        ),
        const AdsBlocked(AdsBlockReason.disabled),
      );
      expect(
        adsEligibility(
          _with(
            isWeb: true,
            isFreePlan: false,
            isChild: true,
            consentAccepted: false,
            isLocked: true,
          ),
        ),
        const AdsBlocked(AdsBlockReason.web),
      );
      expect(
        adsEligibility(
          _with(
            isFreePlan: false,
            isChild: true,
            consentAccepted: false,
            isLocked: true,
          ),
        ),
        const AdsBlocked(AdsBlockReason.paidPlan),
      );
      expect(
        adsEligibility(
          _with(isChild: true, consentAccepted: false, isLocked: true),
        ),
        const AdsBlocked(AdsBlockReason.child),
      );
      expect(
        adsEligibility(_with(consentAccepted: false, isLocked: true)),
        const AdsBlocked(AdsBlockReason.noConsent),
      );
    });

    test('on web, allows ads only with the web switch, the new terms and no '
        'health data', () {
      expect(adsEligibility(_web()), const AdsAllowed());
      expect(
        adsEligibility(_web(webAdsTermsAccepted: false)),
        const AdsBlocked(AdsBlockReason.noConsent),
      );
      expect(
        adsEligibility(_web(consentAccepted: false)),
        const AdsBlocked(AdsBlockReason.noConsent),
      );
      expect(
        adsEligibility(_web(mayHoldHealthData: true)),
        const AdsBlocked(AdsBlockReason.healthData),
      );
      expect(
        adsEligibility(_web(serverConfirmed: false)),
        const AdsBlocked(AdsBlockReason.unconfirmed),
      );
      expect(
        adsEligibility(_web(isFreePlan: false)),
        const AdsBlocked(AdsBlockReason.paidPlan),
      );
      expect(
        adsEligibility(_web(isLocked: true)),
        const AdsBlocked(AdsBlockReason.locked),
      );
    });

    test('the reason keys are the Analytics values', () {
      expect(AdsBlockReason.values.map((r) => r.key), [
        'disabled',
        'web',
        'paid_plan',
        'child',
        'health_data',
        'unconfirmed',
        'no_consent',
        'locked',
      ]);
    });
  });
}
