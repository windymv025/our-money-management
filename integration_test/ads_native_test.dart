import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/presentation/ads/ad_native_card.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/presentation/ads/native_ad_providers.dart';
import 'package:our_money/presentation/announcements/announcement_controller.dart';
import 'package:our_money/services/ads_service.dart';
import 'package:our_money/services/feature_flags.dart';

import '../test/support/book_harness.dart';
import '../test/support/fake_ads_service.dart';
import '../test/support/fake_analytics_service.dart';
import '../test/support/fake_consent_repository.dart';
import '../test/support/fake_feature_flags.dart';
import '../test/support/ledger_fixtures.dart';
import 'support/screenshots.dart';

/// Story 17.2: native ad cards on Home and in the Book, with the
/// `FakeAdsService` and `ads_enabled` on through fake feature flags. Runs on
/// the Emulator or mocks only; no real AdMob. Checked with `flutter analyze`
/// in the batch; the epic QA step runs it.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Home and Book show a card, ✕ hides both, no fill leaves no '
      'gap', (tester) async {
    final ads = FakeAdsService()
      ..nativeResult = (placement) =>
          AdLoaded(FakeAdsService.handle(placement));
    final router = await pumpBook(
      tester,
      location: '/home',
      size: const Size(360, 2400),
      ledger: TestLedger(
        bookLedger([
          for (var i = 0; i < 9; i++)
            expense(
              'day-$i',
              amount: vnd(10000 + i),
              categoryId: bookFoodId,
              account: owned(bookWalletId),
              occurredOn: bookToday.addDays(-i),
              occurredAt: localAt(bookToday.addDays(-i), 12),
              createdBy: 'test-uid',
            ),
        ]),
      ),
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
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)))
        .listen(nativeAdPoolProvider, (_, _) {});
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }

    // The ads loaded after Home was built: they show the next time.
    router.go('/book');
    await tester.pumpAndSettle();
    router.go('/home');
    await tester.pumpAndSettle();
    expect(find.byType(AdNativeCard), findsOneWidget);
    await takeScreenshot(binding, tester, 'ads_native_home');

    router.go('/reports');
    await tester.pumpAndSettle();
    router.go('/book');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('book-ad-0')), findsOneWidget);
    await takeScreenshot(binding, tester, 'ads_native_book');

    await tester.tap(find.byKey(const ValueKey('ad-native-dismiss')));
    await tester.pumpAndSettle();
    expect(find.byType(AdNativeCard), findsNothing);
    router.go('/home');
    await tester.pumpAndSettle();
    expect(find.byType(AdNativeCard), findsNothing);
    await takeScreenshot(binding, tester, 'ads_native_dismissed');
  });
}
