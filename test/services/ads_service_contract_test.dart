import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/services/ads_service.dart';
import 'package:our_money/services/impl/ads/no_ads_service.dart';

import '../support/fake_ads_service.dart';

/// What every [AdsService] does when ads are blocked.
void _blockedContract(String name, AdsService Function() create) {
  group('$name (blocked)', () {
    late AdsService service;

    setUp(() => service = create());

    test('every native load fails as blocked', () async {
      for (final placement in [
        AdPlacement.homeNative,
        AdPlacement.bookNative,
      ]) {
        final result = await service.loadNative(placement);

        expect(result, isA<AdLoadFailed>());
        expect(
          (result as AdLoadFailed).failure.reason,
          AdFailureReason.blocked,
        );
      }
    });

    test('every banner load fails as blocked', () async {
      final result = await service.loadBanner(AdPlacement.bannerReports, 360);

      expect(result, isA<AdLoadFailed>());
      expect((result as AdLoadFailed).failure.reason, AdFailureReason.blocked);
    });

    test('the videos fail as blocked', () async {
      await service.preloadInterstitial();
      final interstitial = await service.showInterstitial();
      final rewarded = await service.showRewarded(
        customData: 'ticket',
        userId: 'uid',
      );

      expect(interstitial, isA<AdShowFailed>());
      expect(
        (interstitial as AdShowFailed).failure.reason,
        AdFailureReason.blocked,
      );
      expect(rewarded, isA<AdShowFailed>());
      expect(
        (rewarded as AdShowFailed).failure.reason,
        AdFailureReason.blocked,
      );
    });

    test('initialize and dispose never throw', () async {
      await service.initialize(AdRequestPolicy());
      await service.dispose();
      await service.dispose();
    });
  });
}

FakeAdsService _blockedFake() => FakeAdsService()
  ..nativeResult = ((_) => const AdLoadFailed.blocked())
  ..bannerResult = ((_) => const AdLoadFailed.blocked())
  ..interstitialResult = const AdShowFailed(AdFailure.blocked())
  ..rewardedResult = const AdShowFailed(AdFailure.blocked());

void main() {
  _blockedContract('NoAdsService', () => const NoAdsService());
  _blockedContract('FakeAdsService', _blockedFake);

  group('AdRequestPolicy', () {
    test('carries the non-personalized request options', () {
      final policy = AdRequestPolicy();

      expect(policy.options.extras, {'npa': '1'});
      expect(policy.options.maxAdContentRating, 'PG');
    });
  });

  group('AdFailure', () {
    test('each failure has its reason', () {
      expect(const AdFailure.noFill().reason, AdFailureReason.noFill);
      expect(const AdFailure.offline().reason, AdFailureReason.offline);
      expect(const AdFailure.blocked().reason, AdFailureReason.blocked);
      expect(const AdFailure.error().reason, AdFailureReason.error);
    });
  });

  group('FakeAdsService', () {
    test('counts every call and answers from its script', () async {
      final fake = FakeAdsService();
      final handle = FakeAdsService.handle(AdPlacement.homeNative);
      fake
        ..nativeResult = ((_) => AdLoaded(handle))
        ..interstitialResult = const AdShown()
        ..rewardedResult = const AdDismissed();

      await fake.initialize(AdRequestPolicy());
      final native = await fake.loadNative(AdPlacement.homeNative);
      final banner = await fake.loadBanner(AdPlacement.bannerAccounts, 360);
      await fake.preloadInterstitial();
      final interstitial = await fake.showInterstitial();
      final rewarded = await fake.showRewarded(
        customData: 'ticket',
        userId: 'uid',
      );
      await fake.dispose();

      expect(native, isA<AdLoaded>());
      expect(banner, isA<AdLoadFailed>());
      expect(interstitial, isA<AdShown>());
      expect(rewarded, isA<AdDismissed>());
      expect(fake.initializeCalls, hasLength(1));
      expect(fake.nativeLoads, [AdPlacement.homeNative]);
      expect(fake.bannerLoads, [AdPlacement.bannerAccounts]);
      expect(fake.preloadCalls, 1);
      expect(fake.interstitialShows, 1);
      expect(fake.rewardedShows, [(customData: 'ticket', userId: 'uid')]);
      expect(fake.disposeCalls, 1);
    });
  });
}
