import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/ads/ad_analytics.dart';
import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/ads/ad_banner_slot.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/presentation/announcements/announcement_controller.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_selection.dart';
import 'package:our_money/presentation/reports/reports_screen.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/services/ads_service.dart';
import 'package:our_money/services/feature_flags.dart';

import '../../support/book_harness.dart';
import '../../support/fake_ads_service.dart';
import '../../support/fake_analytics_service.dart';
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_feature_flags.dart';
import '../../support/shell_harness.dart';

const double _bannerHeight = 50;

class _Setup {
  new({
    this.plan = HouseholdPlanTier.free,
    this.adsOn = true,
    this.moreFlags = const {},
    this.planStream,
    bool loads = true,
  }) {
    if (loads) {
      service.bannerResult = (placement) =>
          AdLoaded(FakeAdsService.handle(placement));
    }
    service.view = (_) => const SizedBox(height: _bannerHeight, width: 320);
  }

  final HouseholdPlanTier plan;
  final bool adsOn;
  final Map<String, String> moreFlags;
  final Stream<HouseholdPlanTier>? planStream;
  final FakeAdsService service = FakeAdsService();
  final FakeAnalyticsService analytics = FakeAnalyticsService();
  final FakeConnectivityService connectivity = FakeConnectivityService();

  List<Override> get overrides => [
    featureFlagsProvider.overrideWithValue(
      FakeFeatureFlags(
        initial: FeatureFlagValues.fromRaw({
          'ads_enabled': '$adsOn',
          ...moreFlags,
        }),
      ),
    ),
    householdPlanProvider.overrideWith(
      (ref) => planStream ?? Stream.value(plan),
    ),
    consentStateProvider.overrideWith((ref) => Stream.value(acceptedConsent())),
    adsServiceProvider.overrideWithValue(service),
    analyticsServiceProvider.overrideWithValue(analytics),
    connectivityServiceProvider.overrideWithValue(connectivity),
  ];
}

Future<void> _settleStreams(WidgetTester tester) async {
  // The streams of the gate's inputs deliver on the real event loop.
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump();
  }
}

Future<(GoRouter, ProviderContainer)> _pump(
  WidgetTester tester,
  _Setup setup, {
  String location = '/reports',
  Size size = compactSize,
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) async {
  final router = await pumpBook(
    tester,
    location: location,
    size: size,
    textScale: textScale,
    brightness: brightness,
    overrides: setup.overrides,
  );
  final container = ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  );
  await _settleStreams(tester);
  await tester.pumpAndSettle();
  return (router, container);
}

final Finder _banner = find.byKey(const ValueKey('ad-banner-slot'));

AdLoadResult _loaded(AdPlacement placement) =>
    AdLoaded(FakeAdsService.handle(placement));

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  group('adBannerScreenFor', () {
    test(
      'only the roots of Reports and Accounts, and Book weeks or months',
      () {
        expect(adBannerScreenFor('/reports', BookViewMode.day), isNotNull);
        expect(adBannerScreenFor('/accounts', BookViewMode.day), isNotNull);
        expect(
          adBannerScreenFor('/accounts/funds', BookViewMode.day),
          isNotNull,
        );
        expect(adBannerScreenFor('/book', BookViewMode.week), isNotNull);
        expect(adBannerScreenFor('/book', BookViewMode.month), isNotNull);
        for (final mode in [
          BookViewMode.day,
          BookViewMode.calendar,
          BookViewMode.summary,
          BookViewMode.notes,
        ]) {
          expect(adBannerScreenFor('/book', mode), isNull, reason: mode.name);
        }
        expect(adBannerScreenFor('/home', BookViewMode.week), isNull);
        expect(adBannerScreenFor('/accounts/abc', BookViewMode.day), isNull);
        expect(adBannerScreenFor('/household', BookViewMode.week), isNull);
      },
    );
  });

  group('compact', () {
    testWidgets('Reports and Accounts show the strip just above the nav', (
      tester,
    ) async {
      final setup = _Setup();
      final (router, _) = await _pump(tester, setup);

      expect(_banner, findsOneWidget);
      final strip = tester.getRect(_banner);
      final nav = tester.getRect(find.byType(AppBottomNav));
      expect(strip.height, closeTo(_bannerHeight, 0.5));
      expect(strip.bottom, closeTo(nav.top, 0.5));
      expect(strip.width, 360);
      expect(setup.service.bannerLoads, [AdPlacement.bannerReports]);

      router.go('/accounts');
      await tester.pumpAndSettle();
      expect(_banner, findsOneWidget);
      expect(setup.service.bannerLoads.last, AdPlacement.bannerAccounts);

      router.go('/accounts/funds');
      await tester.pumpAndSettle();
      expect(_banner, findsOneWidget);
    });

    testWidgets('Book shows it in Week and Month only', (tester) async {
      final setup = _Setup();
      final (_, container) = await _pump(tester, setup, location: '/book');
      expect(_banner, findsNothing);

      final selection = container.read(bookSelectionProvider.notifier)
        ..selectMode(BookViewMode.week);
      await tester.pumpAndSettle();
      expect(_banner, findsOneWidget);
      expect(setup.service.bannerLoads, [AdPlacement.bannerBookPeriods]);

      selection.selectMode(BookViewMode.month);
      await tester.pumpAndSettle();
      expect(_banner, findsOneWidget);

      for (final mode in [
        BookViewMode.day,
        BookViewMode.calendar,
        BookViewMode.summary,
        BookViewMode.notes,
      ]) {
        selection.selectMode(mode);
        await tester.pumpAndSettle();
        expect(_banner, findsNothing, reason: mode.name);
      }
    });

    testWidgets('an ad that turns out unfilled takes the strip away', (
      tester,
    ) async {
      final setup = _Setup();
      final handle = FakeAdsService.handle(AdPlacement.bannerReports);
      setup.service.bannerResult = (_) => AdLoaded(handle);
      await _pump(tester, setup);
      expect(_banner, findsOneWidget);

      handle.unfilled.value = true;
      await tester.pumpAndSettle();

      expect(_banner, findsNothing);
      expect(handle.disposeCalls, 1);
      expect(setup.service.bannerLoads, hasLength(1));
    });

    testWidgets('Home has no strip and no load', (tester) async {
      final setup = _Setup();
      await _pump(tester, setup, location: '/book');

      expect(_banner, findsNothing);
      expect(setup.service.bannerLoads, isEmpty);
    });

    testWidgets('the body gets bottom padding equal to the strip', (
      tester,
    ) async {
      double bottomPadding() =>
          MediaQuery.paddingOf(tester.element(find.byType(ReportsBody))).bottom;

      await _pump(tester, _Setup(loads: false));
      final without = bottomPadding();
      expect(_banner, findsNothing);

      await _pump(tester, _Setup());
      expect(_banner, findsOneWidget);
      expect(
        bottomPadding() - without,
        closeTo(tester.getSize(_banner).height, 0.5),
      );
    });

    testWidgets('a failed load leaves no strip and no padding, and is logged', (
      tester,
    ) async {
      final setup = _Setup(loads: false);
      await _pump(tester, setup);

      expect(_banner, findsNothing);
      expect(setup.service.bannerLoads, hasLength(1));
      final failed = setup.analytics.adEvents.where(
        (e) => e.event == AdEvent.failed,
      );
      expect(failed, hasLength(1));
      expect(failed.single.parameters, {
        'placement': 'banner_reports',
        'reason': 'no_fill',
      });
    });

    testWidgets('a failure is tried again on the next screen with a banner', (
      tester,
    ) async {
      final setup = _Setup(loads: false);
      final (router, _) = await _pump(tester, setup);
      expect(_banner, findsNothing);

      setup.service.bannerResult = _loaded;
      router.go('/book');
      await tester.pumpAndSettle();
      router.go('/accounts');
      await tester.pumpAndSettle();
      expect(_banner, findsOneWidget);
      expect(setup.service.bannerLoads, hasLength(2));
    });

    testWidgets('a failure is tried again when the network is back', (
      tester,
    ) async {
      final setup = _Setup(loads: false);
      await _pump(tester, setup);
      expect(setup.service.bannerLoads, hasLength(1));

      setup.service.bannerResult = _loaded;
      setup.connectivity.online = false;
      await _settleStreams(tester);
      expect(setup.service.bannerLoads, hasLength(1));
      setup.connectivity.online = true;
      await _settleStreams(tester);
      await tester.pumpAndSettle();

      expect(setup.service.bannerLoads, hasLength(2));
      expect(_banner, findsOneWidget);
    });

    testWidgets('the keyboard hides it and takes no room; then it is back', (
      tester,
    ) async {
      final setup = _Setup();
      await _pump(tester, setup);
      expect(_banner, findsOneWidget);

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(_banner, findsNothing);

      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(_banner, findsOneWidget);
      // The same ad: it did not load again.
      expect(setup.service.bannerLoads, hasLength(1));
    });

    testWidgets('multi-select hides it in the Book', (tester) async {
      final setup = _Setup();
      final (_, container) = await _pump(tester, setup, location: '/book');
      container
          .read(bookSelectionProvider.notifier)
          .selectMode(BookViewMode.week);
      container.listen(rowSelectionProvider, (_, _) {});
      await tester.pumpAndSettle();
      expect(_banner, findsOneWidget);

      container.read(rowSelectionProvider.notifier).enter();
      await tester.pumpAndSettle();
      expect(container.read(rowSelectionProvider).active, isTrue);
      expect(_banner, findsNothing);

      container.read(rowSelectionProvider.notifier).exit();
      await tester.pumpAndSettle();
      expect(_banner, findsOneWidget);
    });

    testWidgets('leaving a screen with a banner releases the ad', (
      tester,
    ) async {
      final setup = _Setup();
      final handles = <FakeAdHandle>[];
      setup.service.bannerResult = (placement) {
        final handle = FakeAdsService.handle(placement);
        handles.add(handle);
        return AdLoaded(handle);
      };
      final (router, _) = await _pump(tester, setup);
      expect(handles, hasLength(1));

      router.go('/book');
      await tester.pumpAndSettle();
      expect(_banner, findsNothing);
      expect(handles.single.disposeCalls, 1);
    });

    testWidgets('the gate closing while it shows removes it and its room', (
      tester,
    ) async {
      final plan = StreamController<HouseholdPlanTier>();
      addTearDown(plan.close);
      plan.add(HouseholdPlanTier.free);
      final setup = _Setup(planStream: plan.stream);
      final handles = <FakeAdHandle>[];
      setup.service.bannerResult = (placement) {
        final handle = FakeAdsService.handle(placement);
        handles.add(handle);
        return AdLoaded(handle);
      };
      await _pump(tester, setup);
      expect(_banner, findsOneWidget);

      plan.add(HouseholdPlanTier.paid);
      await _settleStreams(tester);
      await tester.pumpAndSettle();

      expect(_banner, findsNothing);
      expect(handles.single.disposeCalls, 1);
      expect(
        tester.getRect(find.byType(AppBottomNav)).bottom,
        closeTo(800, 0.5),
      );
    });

    testWidgets('a load pending when the screen changes is dropped', (
      tester,
    ) async {
      final setup = _Setup();
      final wait = Completer<void>();
      final handles = <FakeAdHandle>[];
      setup.service
        ..bannerWait = wait.future
        ..bannerResult = (placement) {
          final handle = FakeAdsService.handle(placement);
          handles.add(handle);
          return AdLoaded(handle);
        };
      final (router, _) = await _pump(tester, setup);
      expect(setup.service.bannerLoads, hasLength(1));

      router.go('/book');
      await tester.pumpAndSettle();
      wait.complete();
      await _settleStreams(tester);
      await tester.pumpAndSettle();

      expect(_banner, findsNothing);
      expect(handles, hasLength(1));
      expect(handles.single.disposeCalls, 1);
    });

    testWidgets('a new width loads again and frees the first ad', (
      tester,
    ) async {
      final setup = _Setup();
      final handles = <FakeAdHandle>[];
      setup.service.bannerResult = (placement) {
        final handle = FakeAdsService.handle(placement);
        handles.add(handle);
        return AdLoaded(handle);
      };
      await _pump(tester, setup);
      expect(handles, hasLength(1));

      tester.view.physicalSize = const Size(420, 800);
      await tester.pumpAndSettle();

      expect(setup.service.bannerLoads, hasLength(2));
      expect(handles.first.disposeCalls, 1);
      expect(handles.last.disposeCalls, 0);
      expect(_banner, findsOneWidget);
      expect(tester.getSize(_banner).width, 420);
    });

    testWidgets('a paid plan has no strip, no load and no extra padding', (
      tester,
    ) async {
      final setup = _Setup(plan: HouseholdPlanTier.paid);
      await _pump(tester, setup);

      expect(_banner, findsNothing);
      expect(setup.service.bannerLoads, isEmpty);
    });

    for (final (label, make) in <(String, _Setup Function())>[
      ('ads off', () => _Setup(adsOn: false)),
      ('banners off', () => _Setup(moreFlags: {'ads_banner_enabled': 'false'})),
      (
        'screen not listed',
        () => _Setup(moreFlags: {'ads_banner_screens': 'accounts'}),
      ),
    ]) {
      testWidgets('$label: nothing is loaded and nothing shows', (
        tester,
      ) async {
        final setup = make();
        await _pump(tester, setup);

        expect(_banner, findsNothing);
        expect(setup.service.bannerLoads, isEmpty);
      });
    }

    testWidgets('logs ad_shown once with the placement only', (tester) async {
      final setup = _Setup();
      await _pump(tester, setup);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();

      final shown = setup.analytics.adEvents.where(
        (e) => e.event == AdEvent.shown,
      );
      expect(shown, hasLength(1));
      expect(shown.single.parameters, {'placement': 'banner_reports'});
    });

    testWidgets('semantics say "Quảng cáo"; 200% text does not overflow', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _Setup(), textScale: 2);

      expect(vi.adBannerSemanticsLabel, 'Quảng cáo');
      expect(find.bySemanticsLabel(vi.adBannerSemanticsLabel), findsOneWidget);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });
  });

  group('expanded', () {
    testWidgets('the strip is the bottom of the content, not under the '
        'sidebar', (tester) async {
      final setup = _Setup();
      await _pump(tester, setup, size: expandedSize);

      expect(_banner, findsOneWidget);
      final strip = tester.getRect(_banner);
      expect(strip.bottom, closeTo(800, 0.5));
      expect(strip.left, greaterThan(100));
      expect(strip.right, closeTo(1280, 0.5));
      expect(find.byType(AppBottomNav), findsNothing);
      expect(setup.service.bannerLoads, [AdPlacement.bannerReports]);
    });

    testWidgets('Home has none', (tester) async {
      await _pump(tester, _Setup(), size: expandedSize, location: '/book');
      expect(_banner, findsNothing);
    });
  });

  group('goldens', () {
    for (final (name, brightness) in [
      ('reports_with_banner_compact_light', Brightness.light),
      ('reports_with_banner_compact_dark', Brightness.dark),
    ]) {
      testWidgets('$name golden', (tester) async {
        await _pump(tester, _Setup(), brightness: brightness);
        expect(_banner, findsOneWidget);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
        );
      });
    }
  });
}
