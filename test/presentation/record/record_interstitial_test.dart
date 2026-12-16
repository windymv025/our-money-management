import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ads_state_store.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/ads/ads_config.dart';
import 'package:our_money/domain/ads/ads_eligibility.dart';
import 'package:our_money/domain/ads/ads_state_store.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/services/ads_service.dart';

import '../../support/fake_ads_service.dart';
import '../../support/fake_analytics_service.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/record_harness.dart';

/// S11 hands every save of a new transaction to the interstitial rules
/// (Story 17.4): a video follows only after the snackbar, and never for a
/// save from an outside entry or an edit.
void main() {
  late MemoryLedgerServer server;
  late FakeAdsService ads;
  late MemoryAdsStateStore store;

  setUp(() {
    server = MemoryLedgerServer();
    seedRecordLedger(server);
    ads = FakeAdsService()..interstitialResult = const AdShown();
    store = MemoryAdsStateStore();
    store.states[testUser.uid] = const AdsState(saveCount: 3);
  });

  List<Override> overrides() => [
    adsServiceProvider.overrideWithValue(ads),
    adsStateStoreProvider.overrideWithValue(store),
    analyticsServiceProvider.overrideWithValue(FakeAnalyticsService()),
    adsEligibilityProvider.overrideWithValue(const AdsAllowed()),
    adsConfigProvider.overrideWithValue(const AdsConfig(enabled: true)),
  ];

  Future<void> pump(WidgetTester tester, {String location = '/home'}) async {
    await pumpRecord(
      tester,
      server,
      location: location,
      households: FakeHouseholdRepository.owner(
        testHousehold(createdAt: testNow.subtract(const Duration(days: 10))),
      ),
      overrides: overrides(),
    );
  }

  Future<void> fillAndSave(WidgetTester tester) async {
    await typeOnKeypad(tester, '350k');
    await chooseParentOnly(tester, foodId);
    await tester.tap(find.byKey(recordSave));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('the 4th save from [+]: the snackbar first, the video after '
      '800 ms on the screen the form closed onto', (tester) async {
    seedLastUsed(server, walletId);
    await pump(tester);
    await openWithFab(tester);
    await fillAndSave(tester);

    expect(find.byKey(const ValueKey('record-saved-snackbar')), findsWidgets);
    expect(ads.interstitialShows, 0);

    await tester.pump(const Duration(milliseconds: 900));

    expect(ads.interstitialShows, 1);
    expect((await store.read(testUser.uid)).saveCount, 0);
  });

  testWidgets('a save from an outside entry never gets a video and is not '
      'counted', (tester) async {
    seedLastUsed(server, walletId);
    await pump(tester, location: '/transaction/new/expense?source=widget');
    await tester.pumpAndSettle();
    await fillAndSave(tester);

    await tester.pump(const Duration(milliseconds: 900));

    expect(ads.interstitialShows, 0);
    expect((await store.read(testUser.uid)).saveCount, 3);
  });

  testWidgets('a save that is the 3rd valid one only counts', (tester) async {
    store.states[testUser.uid] = const AdsState(saveCount: 1);
    seedLastUsed(server, walletId);
    await pump(tester);
    await openWithFab(tester);
    await fillAndSave(tester);

    await tester.pump(const Duration(milliseconds: 900));

    expect(ads.interstitialShows, 0);
    expect((await store.read(testUser.uid)).saveCount, 2);
  });
}
