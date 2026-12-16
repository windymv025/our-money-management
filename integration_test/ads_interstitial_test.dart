import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/ads/ads_config.dart';
import 'package:our_money/domain/ads/ads_eligibility.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/services/ads_service.dart';

import '../test/support/fake_ads_service.dart';
import '../test/support/fake_analytics_service.dart';
import '../test/support/fake_household_repository.dart';
import '../test/support/record_harness.dart';
import 'support/screenshots.dart';

/// Story 17.4: the full-screen video after the 4th new transaction saved from
/// the plus button, with the `FakeAdsService` holding a preloaded video. Runs
/// on the Emulator or mocks only; no real AdMob. Checked with `flutter
/// analyze` in the batch; the epic QA step runs it.
///
/// Not covered here: an edit and a save from a template row while the
/// Emulator is offline never show a video; the unit and widget tests cover
/// both.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the 4th save shows the video after the snackbar, the 5th '
      'does not', (tester) async {
    final server = MemoryLedgerServer();
    seedRecordLedger(server);
    seedLastUsed(server, walletId);
    final ads = FakeAdsService()..interstitialResult = const AdShown();
    await pumpRecord(
      tester,
      server,
      households: FakeHouseholdRepository.owner(
        testHousehold(createdAt: testNow.subtract(const Duration(days: 4))),
      ),
      overrides: [
        adsServiceProvider.overrideWithValue(ads),
        adsEligibilityProvider.overrideWithValue(const AdsAllowed()),
        adsConfigProvider.overrideWithValue(const AdsConfig(enabled: true)),
        analyticsServiceProvider.overrideWithValue(FakeAnalyticsService()),
      ],
    );

    Future<void> saveOne() async {
      await openWithFab(tester);
      await typeOnKeypad(tester, '10k');
      await chooseParentOnly(tester, foodId);
      await tester.tap(find.byKey(recordSave));
      await tester.pump(const Duration(milliseconds: 100));
    }

    for (var i = 1; i <= 3; i++) {
      await saveOne();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(ads.interstitialShows, 0, reason: 'save $i');
    }

    await saveOne();
    await takeScreenshot(binding, tester, 'ads_interstitial_snackbar');
    await tester.pump(const Duration(milliseconds: 900));
    expect(ads.interstitialShows, 1);
    await tester.pumpAndSettle();
    await takeScreenshot(binding, tester, 'ads_interstitial_after_video');

    await saveOne();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(ads.interstitialShows, 1);
  });
}
