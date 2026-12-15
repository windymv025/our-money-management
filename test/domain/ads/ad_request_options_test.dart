import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/ads/ad_analytics.dart';
import 'package:our_money/domain/ads/ad_placement.dart';
import 'package:our_money/domain/ads/ad_request_options.dart';

void main() {
  test('every request is non-personalized, rated PG and untargeted', () {
    final options = buildAdRequestOptions();

    expect(options.extras, {'npa': '1'});
    expect(options.nonPersonalized, isTrue);
    expect(options.maxAdContentRating, 'PG');
    expect(options.keywords, isEmpty);
    expect(options.contentUrl, isNull);
    expect(options.customTargeting, isEmpty);
  });

  group('ad Analytics', () {
    test('the events are the five of the spine', () {
      expect(AdEvent.values.map((e) => e.eventName), [
        'ad_shown',
        'ad_closed',
        'ad_failed',
        'ad_remove_ads_tapped',
        'ad_reward_granted',
      ]);
    });

    test('the parameters are placement, and reason when given', () {
      expect(adEventParameters(placement: AdPlacement.homeNative), {
        'placement': 'home_native',
      });
      expect(
        adEventParameters(
          placement: AdPlacement.interstitialAfterSave,
          reason: AdFailureReason.noFill.key,
        ),
        {'placement': 'interstitial_after_save', 'reason': 'no_fill'},
      );
    });

    test('the placement keys are the seven of the spine', () {
      expect(AdPlacement.values.map((p) => p.key), [
        'home_native',
        'book_native',
        'banner_reports',
        'banner_accounts',
        'banner_book_periods',
        'interstitial_after_save',
        'rewarded_ai_uses',
      ]);
    });

    test('the failure reasons are no_fill, offline, blocked and error', () {
      expect(AdFailureReason.values.map((r) => r.key), [
        'no_fill',
        'offline',
        'blocked',
        'error',
      ]);
    });
  });
}
