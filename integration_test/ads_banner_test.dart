import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/presentation/announcements/announcement_controller.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/services/ads_service.dart';
import 'package:our_money/services/feature_flags.dart';
import 'package:our_money/services/impl/ads/sample_ads_service.dart';

import '../test/support/book_harness.dart';
import '../test/support/fake_ads_service.dart';
import '../test/support/fake_analytics_service.dart';
import '../test/support/fake_consent_repository.dart';
import '../test/support/fake_feature_flags.dart';
import 'support/screenshots.dart';

/// Story 17.3: the thin banner on Reports, Accounts and the Book's Week and
/// Month views, with the `FakeAdsService` and `ads_enabled` on through fake
/// feature flags. Runs on the Emulator or mocks only; no real AdMob. Checked
/// with `flutter analyze` in the batch; the epic QA step runs it.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the banner shows on the screens that may carry one and '
      'nowhere else', (tester) async {
    final ads = FakeAdsService()
      ..bannerResult = ((placement) =>
          AdLoaded(FakeAdsService.handle(placement)))
      ..view = ((_) => const SizedBox(height: 50, width: 320));
    final router = await pumpBook(
      tester,
      location: '/reports',
      overrides: [
        featureFlagsProvider.overrideWithValue(
          FakeFeatureFlags(
            initial: FeatureFlagValues.fromRaw(const {'ads_enabled': 'true'}),
          ),
        ),
        householdPlanProvider.overrideWith(
          (ref) => Stream.value(HouseholdPlanTier.free),
        ),
        consentStateProvider.overrideWith(
          (ref) => Stream.value(acceptedConsent()),
        ),
        adsServiceProvider.overrideWithValue(ads),
        analyticsServiceProvider.overrideWithValue(FakeAnalyticsService()),
      ],
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();

    final banner = find.byKey(const ValueKey('ad-banner-slot'));
    expect(banner, findsOneWidget);
    await takeScreenshot(binding, tester, 'ads_banner_reports');

    router.go('/accounts');
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    await takeScreenshot(binding, tester, 'ads_banner_accounts');

    router.go('/book');
    await tester.pumpAndSettle();
    expect(banner, findsNothing);
    container
        .read(bookSelectionProvider.notifier)
        .selectMode(BookViewMode.week);
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    await takeScreenshot(binding, tester, 'ads_banner_book_week');

    router.go('/household');
    await tester.pumpAndSettle();
    expect(banner, findsNothing);
  });

  // Story 17.6: the web app, with the sample banner of `dev` instead of
  // AdSense. Nothing here calls Google.
  for (final (name, plan, shown) in [
    ('free', HouseholdPlanTier.free, true),
    ('gifted', HouseholdPlanTier.paid, false),
  ]) {
    testWidgets('web: a household on the $name plan '
        '${shown ? 'sees' : 'does not see'} the banner', (tester) async {
      final ads = SampleAdsService();
      // As the app's root does when the gate opens (`adsLifecycle`).
      await ads.initialize(AdRequestPolicy());
      await pumpBook(
        tester,
        location: '/reports',
        overrides: [
          isWebProvider.overrideWithValue(true),
          featureFlagsProvider.overrideWithValue(
            FakeFeatureFlags(
              initial: FeatureFlagValues.fromRaw(const {
                'ads_enabled': 'true',
                'ads_web_enabled': 'true',
              }),
            ),
          ),
          householdPlanProvider.overrideWith((ref) => Stream.value(plan)),
          isOnlineProvider.overrideWith((ref) => Stream.value(true)),
          currentHouseholdIdProvider.overrideWithValue(const AsyncData('h1')),
          nutritionSettingsProvider.overrideWith(
            (ref) =>
                Stream.value(NutritionSettings(editedAt: DateTime.utc(2026))),
          ),
          consentStateProvider.overrideWith(
            (ref) => Stream.value(
              acceptedConsent(
                policy: const PolicyInfo(version: webAdsPolicyVersion),
              ),
            ),
          ),
          webAdsCheckProvider.overrideWithValue(FakeWebAdsCheck()),
          adsServiceProvider.overrideWithValue(ads),
          analyticsServiceProvider.overrideWithValue(FakeAnalyticsService()),
        ],
      );
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('ad-banner-slot')),
        shown ? findsOneWidget : findsNothing,
      );
      await takeScreenshot(binding, tester, 'ads_banner_web_$name');
    });
  }
}
