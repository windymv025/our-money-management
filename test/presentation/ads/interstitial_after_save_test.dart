import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ads_state_store.dart';
import 'package:our_money/domain/ads/ad_analytics.dart';
import 'package:our_money/domain/ads/ads_config.dart';
import 'package:our_money/domain/ads/ads_eligibility.dart';
import 'package:our_money/domain/ads/ads_state_store.dart';
import 'package:our_money/domain/ads/interstitial_rules.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/presentation/ads/interstitial_providers.dart';
import 'package:our_money/services/ads_service.dart';

import '../../support/fake_ads_service.dart';
import '../../support/fake_analytics_service.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';

final DateTime _now = DateTime.utc(2026, 12, 10, 5);

const SaveEvent _valid = SaveEvent(
  isNew: true,
  source: SaveSource.inAppForm,
  online: true,
);

class _Setup {
  new({
    AdsDecision gate = const AdsAllowed(),
    AdsConfig config = const AdsConfig(enabled: true),
    int saves = 3,
    DateTime? created,
  }) {
    ads.interstitialResult = const AdShown();
    store.states[testUser.uid] = AdsState(saveCount: saves);
    container = ProviderContainer(
      overrides: <Override>[
        adsServiceProvider.overrideWithValue(ads),
        adsStateStoreProvider.overrideWithValue(store),
        analyticsServiceProvider.overrideWithValue(analytics),
        adsEligibilityProvider.overrideWithValue(gate),
        adsConfigProvider.overrideWithValue(config),
        authStateProvider.overrideWith((ref) => Stream.value(testUser)),
        currentHouseholdProvider.overrideWith(
          (ref) => Stream.value(
            testHousehold(
              createdAt: created ?? _now.subtract(const Duration(days: 4)),
            ),
          ),
        ),
        appClockProvider.overrideWithValue(() => _now),
        currentLocationReaderProvider.overrideWithValue(() => location),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(authStateProvider, (_, _) {})
      ..listen(currentHouseholdProvider, (_, _) {});
  }

  final FakeAdsService ads = FakeAdsService();
  final MemoryAdsStateStore store = MemoryAdsStateStore();
  final FakeAnalyticsService analytics = FakeAnalyticsService();
  late final ProviderContainer container;
  String location = '/accounts';

  InterstitialAfterSave get controller =>
      container.read(interstitialAfterSaveProvider);

  /// Lets the streams answer, then runs [event] as the form does.
  Future<void> save(WidgetTester tester, [SaveEvent event = _valid]) async {
    await tester.pump();
    await tester.pump();
    controller.afterSave(event);
    await tester.pump();
  }

  Future<AdsState> state() => store.read(testUser.uid);
}

void main() {
  testWidgets('shows the video after the snackbar time, then records it', (
    tester,
  ) async {
    final setup = _Setup();
    await setup.save(tester);

    await tester.pump(const Duration(milliseconds: 700));
    expect(setup.ads.interstitialShows, 0);
    await tester.pump(const Duration(milliseconds: 100));
    expect(setup.ads.interstitialShows, 1);

    final state = await setup.state();
    expect(state.saveCount, 0);
    expect(state.lastInterstitialAt, _now);
    expect(state.interstitialsToday, 1);
    expect(setup.ads.preloadCalls, 1);
    expect(setup.analytics.adEvents.map((e) => e.event), [
      AdEvent.shown,
      AdEvent.closed,
    ]);
  });

  testWidgets('a video that is not loaded is skipped and not recorded', (
    tester,
  ) async {
    final setup = _Setup();
    setup.ads.interstitialResult = const AdShowFailed(AdFailure.noFill());
    await setup.save(tester);

    await tester.pump(const Duration(milliseconds: 900));

    expect(setup.ads.interstitialShows, 1);
    final state = await setup.state();
    expect(state.lastInterstitialAt, isNull);
    expect(state.saveCount, 4);
    expect(setup.analytics.adEvents.single.event, AdEvent.failed);
  });

  testWidgets('the app going to the background during the snackbar cancels '
      'the video', (tester) async {
    final setup = _Setup();
    await setup.save(tester);

    await tester.pump(const Duration(milliseconds: 300));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(milliseconds: 600));

    expect(setup.ads.interstitialShows, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets('leaving the screen during the snackbar cancels the video', (
    tester,
  ) async {
    final setup = _Setup();
    await setup.save(tester);

    await tester.pump(const Duration(milliseconds: 300));
    setup.location = '/book';
    await tester.pump(const Duration(milliseconds: 600));

    expect(setup.ads.interstitialShows, 0);
    expect((await setup.state()).lastInterstitialAt, isNull);
  });

  testWidgets('opening the form again cancels the video', (tester) async {
    final setup = _Setup();
    await setup.save(tester);

    await tester.pump(const Duration(milliseconds: 300));
    setup.controller.cancel();
    await tester.pump(const Duration(milliseconds: 600));

    expect(setup.ads.interstitialShows, 0);
  });

  testWidgets('a form still on top at the end cancels the video', (
    tester,
  ) async {
    final setup = _Setup()..location = '/transaction/new/expense';
    await setup.save(tester);

    await tester.pump(const Duration(milliseconds: 900));

    expect(setup.ads.interstitialShows, 0);
  });

  testWidgets('a save that does not count never shows and keeps the state', (
    tester,
  ) async {
    final setup = _Setup();
    await setup.save(
      tester,
      const SaveEvent(
        isNew: true,
        source: SaveSource.outsideEntry,
        online: true,
      ),
    );
    setup.controller.afterSave(_valid, isCopy: true);
    await tester.pump(const Duration(milliseconds: 900));

    expect(setup.ads.interstitialShows, 0);
    expect((await setup.state()).saveCount, 3);
  });

  testWidgets('the 3rd valid save only counts', (tester) async {
    final setup = _Setup(saves: 2);
    await setup.save(tester);

    await tester.pump(const Duration(milliseconds: 900));

    expect(setup.ads.interstitialShows, 0);
    expect((await setup.state()).saveCount, 3);
  });

  testWidgets('a household younger than 3 days gets no video', (tester) async {
    final setup = _Setup(created: _now.subtract(const Duration(days: 2)));
    await setup.save(tester);

    await tester.pump(const Duration(milliseconds: 900));

    expect(setup.ads.interstitialShows, 0);
  });

  testWidgets('a blocked gate leaves the state and shows nothing', (
    tester,
  ) async {
    final setup = _Setup(gate: const AdsBlocked(AdsBlockReason.paidPlan));
    await setup.save(tester);

    await tester.pump(const Duration(milliseconds: 900));

    expect(setup.ads.interstitialShows, 0);
    expect((await setup.state()).saveCount, 3);
  });

  testWidgets('ads_interstitial_enabled off leaves the state', (tester) async {
    final setup = _Setup(
      config: const AdsConfig(enabled: true, interstitialEnabled: false),
    );
    await setup.save(tester);

    await tester.pump(const Duration(milliseconds: 900));

    expect(setup.ads.interstitialShows, 0);
    expect((await setup.state()).saveCount, 3);
  });

  testWidgets('the preloader loads a video while interstitials are on', (
    tester,
  ) async {
    final setup = _Setup();
    setup.container.listen(interstitialPreloaderProvider, (_, _) {});
    await tester.pump();

    expect(setup.ads.preloadCalls, 1);
  });

  testWidgets('the preloader does nothing when the gate blocks ads', (
    tester,
  ) async {
    final setup = _Setup(gate: const AdsBlocked(AdsBlockReason.paidPlan));
    setup.container.listen(interstitialPreloaderProvider, (_, _) {});
    await tester.pump();

    expect(setup.ads.preloadCalls, 0);
  });
}
