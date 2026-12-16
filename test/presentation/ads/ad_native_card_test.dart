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
import 'package:our_money/presentation/ads/ad_native_card.dart';
import 'package:our_money/presentation/ads/ads_providers.dart';
import 'package:our_money/presentation/ads/native_ad_providers.dart';
import 'package:our_money/presentation/announcements/announcement_controller.dart';
import 'package:our_money/presentation/home/period_card.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/contrast.dart';
import 'package:our_money/services/ads_service.dart';
import 'package:our_money/services/feature_flags.dart';
import 'package:yaml/yaml.dart';

import '../../support/book_harness.dart';
import '../../support/design_md.dart';
import '../../support/fake_ads_service.dart';
import '../../support/fake_analytics_service.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_feature_flags.dart';
import '../../support/fake_household_repository.dart' show testNow;
import '../../support/ledger_fixtures.dart';
import '../../support/shell_harness.dart';

/// A ledger with one expense a day on the [days] days up to [bookToday].
TestLedger _ledgerOfDays(int days) => TestLedger(
  bookLedger([
    for (var i = 0; i < days; i++)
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
);

/// Tall enough to build every day block of the lazy list at once.
const Size _bookSize = Size(360, 2400);

/// The key of the block of the [index]th newest day (0-based).
Key _dayKey(int index) =>
    ValueKey('book-group-${bookToday.addDays(-index).iso}');

class _Setup {
  new({
    this.ads,
    this.plan = HouseholdPlanTier.free,
    this.adsOn = true,
    this.removeAds = false,
    this.moreFlags = const {},
  }) {
    service = ads ?? (FakeAdsService()..nativeResult = _loaded);
  }

  final FakeAdsService? ads;
  final HouseholdPlanTier plan;
  final bool adsOn;
  final bool removeAds;
  final Map<String, String> moreFlags;
  late final FakeAdsService service;
  final FakeAnalyticsService analytics = FakeAnalyticsService();

  static AdLoadResult _loaded(AdPlacement placement) =>
      AdLoaded(FakeAdsService.handle(placement));

  List<Override> get overrides => [
    featureFlagsProvider.overrideWithValue(
      FakeFeatureFlags(
        initial: FeatureFlagValues.fromRaw({
          'ads_enabled': '$adsOn',
          ...moreFlags,
        }),
      ),
    ),
    householdPlanProvider.overrideWith((ref) => Stream.value(plan)),
    consentStateProvider.overrideWith((ref) => Stream.value(acceptedConsent())),
    adsServiceProvider.overrideWithValue(service),
    analyticsServiceProvider.overrideWithValue(analytics),
    removeAdsAvailableProvider.overrideWithValue(removeAds),
  ];
}

/// Pumps [location], then lets the pool load its ads, as the app does from
/// its start.
Future<(GoRouter, ProviderContainer)> _pump(
  WidgetTester tester,
  _Setup setup, {
  String location = '/home',
  TestLedger? ledger,
  double textScale = 1,
  Brightness brightness = Brightness.light,
  Size size = tallCompactSize,
}) async {
  final router = await pumpBook(
    tester,
    ledger: ledger,
    location: location,
    textScale: textScale,
    brightness: brightness,
    size: size,
    overrides: setup.overrides,
  );
  final container = ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  )..listen(nativeAdPoolProvider, (_, _) {});
  // The streams of the gate's inputs deliver on the real event loop.
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump();
  }
  return (router, container);
}

/// Leaves [router] for the Book and comes back: the screens count as built
/// again, so the ads loaded meanwhile show.
Future<void> _visitAgain(
  WidgetTester tester,
  GoRouter router, {
  required String back,
  String away = '/reports',
}) async {
  router.go(away);
  await tester.pumpAndSettle();
  router.go(back);
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  group('Home', () {
    testWidgets('the card sits last in the column, above "Số dư"', (
      tester,
    ) async {
      final setup = _Setup();
      final (router, _) = await _pump(tester, setup);
      await _visitAgain(tester, router, back: '/home');

      expect(find.byType(AdNativeCard), findsOneWidget);
      final card = tester.getRect(find.byType(AdNativeCard));
      final recent = tester.getRect(find.text(vi.homeRecentHeading));
      final balances = tester.getRect(find.text(vi.homeBalancesHeading));
      expect(card.top, greaterThan(recent.bottom));
      expect(card.bottom, lessThan(balances.top));
      // The Period card and "Ghi nhanh" come first.
      expect(
        tester.getRect(find.byType(PeriodCard)).bottom,
        lessThan(recent.top),
      );
      expect(setup.service.nativeLoads, contains(AdPlacement.homeNative));
      expect(
        setup.analytics.adEvents.where((e) => e.event == AdEvent.shown),
        isNotEmpty,
      );
    });

    testWidgets('an ad that loads after Home was built is not inserted', (
      tester,
    ) async {
      final setup = _Setup();
      final (router, _) = await _pump(tester, setup);

      expect(find.byType(AdNativeCard), findsNothing);
      await _visitAgain(tester, router, back: '/home');
      expect(find.byType(AdNativeCard), findsOneWidget);
    });

    for (final (label, result) in [
      ('no fill', const AdLoadFailed(AdFailure.noFill())),
      ('offline', const AdLoadFailed(AdFailure.offline())),
      ('blocked', const AdLoadFailed(AdFailure.blocked())),
      ('error', const AdLoadFailed(AdFailure.error())),
    ]) {
      testWidgets('a load that fails ($label) leaves no card and no gap', (
        tester,
      ) async {
        final setup = _Setup(
          ads: FakeAdsService()..nativeResult = (_) => result,
        );
        final (router, _) = await _pump(tester, setup);
        await _visitAgain(tester, router, back: '/home');

        expect(find.byType(AdNativeCard), findsNothing);
        expect(tester.getSize(find.byType(NativeAdSlotView)).height, 0);
        expect(
          setup.analytics.adEvents.map((e) => e.event),
          contains(AdEvent.failed),
        );
      });
    }

    testWidgets('a paid plan has no card and no link', (tester) async {
      final setup = _Setup(plan: HouseholdPlanTier.paid, removeAds: true);
      final (router, _) = await _pump(tester, setup);
      await _visitAgain(tester, router, back: '/home');

      expect(find.byType(AdNativeCard), findsNothing);
      expect(find.byKey(const ValueKey('ad-native-remove-ads')), findsNothing);
      expect(setup.service.nativeLoads, isEmpty);
      expect(tester.getSize(find.byType(NativeAdSlotView)).height, 0);
    });

    testWidgets('ads off: nothing is loaded and nothing shows', (tester) async {
      final setup = _Setup(adsOn: false);
      final (router, _) = await _pump(tester, setup);
      await _visitAgain(tester, router, back: '/home');

      expect(find.byType(AdNativeCard), findsNothing);
      expect(setup.service.nativeLoads, isEmpty);
    });

    testWidgets('the Home switch off: no Home card, the Book may have one', (
      tester,
    ) async {
      final setup = _Setup(moreFlags: {'ads_home_native_enabled': 'false'});
      final (router, _) = await _pump(tester, setup);
      await _visitAgain(tester, router, back: '/home');

      expect(find.byType(AdNativeCard), findsNothing);
      expect(
        setup.service.nativeLoads,
        isNot(contains(AdPlacement.homeNative)),
      );
    });

    testWidgets('✕ hides the card at once, on every screen, and is kept', (
      tester,
    ) async {
      final setup = _Setup();
      final (router, container) = await _pump(
        tester,
        setup,
        ledger: _ledgerOfDays(9),
      );
      await _visitAgain(tester, router, back: '/home');
      await tester.ensureVisible(
        find.byKey(const ValueKey('ad-native-dismiss')),
      );
      await tester.tap(find.byKey(const ValueKey('ad-native-dismiss')));
      await tester.pumpAndSettle();

      expect(find.byType(AdNativeCard), findsNothing);
      expect(
        setup.analytics.adEvents.map((e) => e.event),
        contains(AdEvent.closed),
      );
      final dismissed = await container.read(nativeAdDismissalProvider.future);
      expect(dismissed, testNow);
      // Kept on this device, so it survives a restart.
      final stored = await container
          .read(adsStateStoreProvider)
          .read('test-uid');
      expect(stored.nativeDismissedAt, testNow);
      expect(container.read(nativeAdsVisibleProvider), isFalse);

      await _visitAgain(tester, router, back: '/book');
      expect(find.byType(AdNativeCard), findsNothing);
      // The ads were released.
      expect(container.read(nativeAdPoolProvider), isEmpty);
    });

    testWidgets('"Bỏ quảng cáo" shows only when the Plan screen exists', (
      tester,
    ) async {
      final without = _Setup();
      final (router, _) = await _pump(tester, without);
      await _visitAgain(tester, router, back: '/home');
      expect(find.byType(AdNativeCard), findsOneWidget);
      expect(find.byKey(const ValueKey('ad-native-remove-ads')), findsNothing);
    });

    testWidgets('"Bỏ quảng cáo" is tapped: Analytics, and the plan route', (
      tester,
    ) async {
      final setup = _Setup(removeAds: true);
      final (router, _) = await _pump(tester, setup);
      await _visitAgain(tester, router, back: '/home');
      final link = find.byKey(const ValueKey('ad-native-remove-ads'));
      expect(link, findsOneWidget);
      expect(find.text(vi.adRemoveAdsLink), findsOneWidget);
      await tester.ensureVisible(link);
      await tester.tap(link);
      await tester.pumpAndSettle();

      expect(
        setup.analytics.adEvents.map((e) => e.event),
        contains(AdEvent.removeAdsTapped),
      );
      expect(
        setup.analytics.adEvents
            .firstWhere((e) => e.event == AdEvent.removeAdsTapped)
            .parameters,
        {'placement': 'home_native'},
      );
    });

    testWidgets('semantics and 200% text on 360 wide: no overflow', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final setup = _Setup(removeAds: true);
      final (router, _) = await _pump(
        tester,
        setup,
        textScale: 2,
        size: compactSize,
      );
      await _visitAgain(tester, router, back: '/home');

      final card = find.byType(AdNativeCard);
      expect(card, findsOneWidget);
      expect(find.bySemanticsLabel(vi.adNativeSemanticsLabel), findsOneWidget);
      expect(vi.adNativeSemanticsLabel, 'Quảng cáo');
      expect(find.byTooltip(vi.adDismissLabel), findsOneWidget);
      expect(vi.adDismissLabel, 'Ẩn quảng cáo');
      expect(vi.adLabel, 'QC');
      expect(en.adLabel, 'Ad');
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  });

  group('Book', () {
    testWidgets('a card after the 8th day block, none with 8 days', (
      tester,
    ) async {
      final setup = _Setup();
      final (router, _) = await _pump(
        tester,
        setup,
        location: '/book',
        size: _bookSize,
        ledger: _ledgerOfDays(9),
      );
      await _visitAgain(tester, router, back: '/book');

      expect(find.byType(AdNativeCard, skipOffstage: false), findsOneWidget);
      final card = find.byKey(const ValueKey('book-ad-0'), skipOffstage: false);
      expect(card, findsOneWidget);
      final eighth = tester.getRect(
        find.byKey(_dayKey(7), skipOffstage: false),
      );
      final ninth = tester.getRect(find.byKey(_dayKey(8), skipOffstage: false));
      final rect = tester.getRect(card);
      expect(rect.top, greaterThanOrEqualTo(eighth.bottom));
      expect(rect.bottom, lessThanOrEqualTo(ninth.top));
    });

    testWidgets('8 day blocks have no card between', (tester) async {
      final setup = _Setup();
      final (router, _) = await _pump(
        tester,
        setup,
        location: '/book',
        size: _bookSize,
        ledger: _ledgerOfDays(8),
      );
      await _visitAgain(tester, router, back: '/book');

      expect(find.byType(AdNativeCard, skipOffstage: false), findsNothing);
    });

    testWidgets('a search has no card', (tester) async {
      final setup = _Setup();
      final (router, _) = await _pump(
        tester,
        setup,
        location: '/book',
        size: _bookSize,
        ledger: _ledgerOfDays(9),
      );
      await _visitAgain(tester, router, back: '/book');
      expect(find.byType(AdNativeCard, skipOffstage: false), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('book-search-button')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('book-search')), 'zzz');
      await tester.pumpAndSettle();

      expect(find.byType(AdNativeCard, skipOffstage: false), findsNothing);
    });

    testWidgets('the Book switch off: no card', (tester) async {
      final setup = _Setup(moreFlags: {'ads_book_native_enabled': 'false'});
      final (router, _) = await _pump(
        tester,
        setup,
        location: '/book',
        size: _bookSize,
        ledger: _ledgerOfDays(9),
      );
      await _visitAgain(tester, router, back: '/book');

      expect(find.byType(AdNativeCard, skipOffstage: false), findsNothing);
      expect(
        setup.service.nativeLoads,
        isNot(contains(AdPlacement.bookNative)),
      );
    });

    testWidgets('a paid plan has no card', (tester) async {
      final setup = _Setup(plan: HouseholdPlanTier.paid);
      final (router, _) = await _pump(
        tester,
        setup,
        location: '/book',
        size: _bookSize,
        ledger: _ledgerOfDays(9),
      );
      await _visitAgain(tester, router, back: '/book');

      expect(find.byType(AdNativeCard, skipOffstage: false), findsNothing);
    });
  });

  group('goldens', () {
    for (final (name, brightness) in [
      ('home_with_ad_compact_light', Brightness.light),
      ('home_with_ad_compact_dark', Brightness.dark),
    ]) {
      testWidgets('$name golden', (tester) async {
        final (router, _) = await _pump(
          tester,
          _Setup(removeAds: true),
          brightness: brightness,
          size: compactSize,
        );
        await _visitAgain(tester, router, back: '/home');
        await tester.ensureVisible(find.byType(AdNativeCard));
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
        );
      });
    }

    for (final (name, brightness) in [
      ('ad_native_card_compact_light', Brightness.light),
      ('ad_native_card_compact_dark', Brightness.dark),
    ]) {
      testWidgets('$name golden', (tester) async {
        final (router, _) = await _pump(
          tester,
          _Setup(removeAds: true),
          brightness: brightness,
          size: compactSize,
        );
        await _visitAgain(tester, router, back: '/home');
        await tester.ensureVisible(find.byType(AdNativeCard));
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(AdNativeCard),
          matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
        );
      });
    }
  });

  group('DESIGN and contrast', () {
    final components = readDesignFrontmatter()['components'] as YamlMap;

    test('the frontmatter has ad-label and ad-native-card', () {
      final label = components['ad-label'] as YamlMap;
      final card = components['ad-native-card'] as YamlMap;
      expect(label['text'], 'QC');
      expect(label['textEn'], 'Ad');
      expect(card['borderStyle'], 'dashed');
      expect(card['minHeight'], '64px');
      expect(card['closeIconSize'], '20px');
    });

    for (final theme in colorThemes.where((theme) => !theme.paid)) {
      for (final brightness in Brightness.values) {
        test('${theme.name} ${brightness.name}: the label and the dashed '
            'border can be seen', () {
          final base = brightness == Brightness.dark
              ? AppColors.dark
              : AppColors.light;
          final colors = base.withColorScheme(
            colorSchemeFor(theme.scheme, brightness),
          );
          expect(
            contrastRatio(colors.onSurface, colors.surfaceContainerHighest),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            contrastRatio(colors.outline, colors.surfaceContainerLowest),
            greaterThanOrEqualTo(3),
          );
        });
      }
    }
  });
}
