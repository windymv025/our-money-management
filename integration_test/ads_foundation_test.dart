import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/ads/ads_eligibility.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/services/feature_flags.dart';

import '../test/support/fake_ads_service.dart';
import '../test/support/fake_auth_service.dart';
import '../test/support/fake_feature_flags.dart';
import 'support/screenshots.dart';

/// Story 17.1: with the `FakeAdsService` and `ads_enabled` off (the default),
/// the app shows no ad frame and never starts the ad SDK. Runs on the
/// Emulator or mocks only; no real AdMob. Checked with `flutter analyze` in
/// the batch; the epic QA step runs it.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ads_enabled off: Home has no ad and the SDK stays '
      'untouched', (tester) async {
    final ads = FakeAdsService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adsServiceProvider.overrideWithValue(ads),
          featureFlagsProvider.overrideWithValue(
            FakeFeatureFlags(initial: FeatureFlagValues.defaults),
          ),
          authServiceProvider.overrideWithValue(FakeAuthService.signedIn()),
        ],
        child: const OurMoneyApp(),
      ),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(OurMoneyApp)),
    );
    expect(
      container.read(adsEligibilityProvider),
      const AdsBlocked(AdsBlockReason.disabled),
    );
    expect(ads.initializeCalls, isEmpty);
    expect(ads.nativeLoads, isEmpty);
    expect(ads.bannerLoads, isEmpty);
    expect(find.text('QC'), findsNothing);
    expect(find.text('Ad'), findsNothing);

    await takeScreenshot(binding, tester, 'ads_foundation_home_no_ads');
  });
}
