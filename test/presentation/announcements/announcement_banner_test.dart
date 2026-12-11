import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_announcement_stores.dart';
import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/announcements/announcement_controller.dart';
import 'package:our_money/presentation/home/announcement_banner.dart';
import 'package:our_money/presentation/home/period_card.dart';
import 'package:our_money/presentation/home/quick_record.dart';
import 'package:our_money/services/analytics_service.dart';
import 'package:our_money/services/feature_flags.dart';

import '../../support/fake_analytics_service.dart';
import '../../support/fake_error_reporter.dart';
import '../../support/fake_feature_flags.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';

FeatureFlagValues _flags([Map<String, String> overrides = const {}]) =>
    FeatureFlagValues.fromRaw({
      'announcement_id': 'news_1',
      'announcement_title_vi': 'Có bản mới',
      'announcement_title_en': 'New version',
      'announcement_body_vi': 'Mở OurMoney để xem điều mới.',
      'announcement_body_en': 'Open OurMoney to see what is new.',
      'announcement_cta_label_vi': 'Xem Sổ',
      'announcement_cta_label_en': 'Open the book',
      'announcement_route': '/book',
      ...overrides,
    });

/// The platforms with golden files; Linux ones come from the QA step.
const Set<String> goldenPlatforms = {'linux', 'windows'};

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;
  late MemoryDismissedAnnouncementStore store;
  late FakeAnalyticsService analytics;
  late RecordingErrorReporter reporter;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  setUp(() {
    store = MemoryDismissedAnnouncementStore();
    analytics = FakeAnalyticsService();
    reporter = RecordingErrorReporter();
  });

  Future<GoRouter> pumpHome(
    WidgetTester tester, {
    FeatureFlagValues? flags,
    Size size = compactSize,
    Locale locale = const Locale('vi'),
    double textScale = 1,
    Brightness brightness = Brightness.light,
    HouseholdRole role = HouseholdRole.owner,
    HouseholdPlanTier plan = HouseholdPlanTier.free,
    DateTime? now,
    MemoryDismissedAnnouncementStore? dismissed,
  }) => pumpShell(
    tester,
    size: size,
    locale: locale,
    textScale: textScale,
    brightness: brightness,
    households: FakeHouseholdRepository.owner(testHousehold(role: role)),
    clock: now == null ? null : () => now,
    overrides: [
      featureFlagsProvider.overrideWithValue(
        FakeFeatureFlags(initial: flags ?? _flags()),
      ),
      dismissedAnnouncementStoreProvider.overrideWithValue(dismissed ?? store),
      analyticsServiceProvider.overrideWithValue(analytics),
      errorReporterProvider.overrideWithValue(reporter),
      householdPlanReaderProvider.overrideWithValue(
        MemoryHouseholdPlanReader(plan),
      ),
    ],
  );

  final banner = find.byKey(const ValueKey('announcement-banner'));
  final dismiss = find.byKey(const ValueKey('announcement-banner-dismiss'));
  final cta = find.byKey(const ValueKey('announcement-banner-cta'));

  group('announcement-banner on Home', () {
    testWidgets('sits below the Period card and above "Ghi nhanh", with its '
        'icon, title, body, button and ✕', (tester) async {
      await pumpHome(tester);

      expect(banner, findsOneWidget);
      expect(find.text('Có bản mới'), findsOneWidget);
      expect(find.text('Mở OurMoney để xem điều mới.'), findsOneWidget);
      expect(cta, findsOneWidget);
      expect(find.text('Xem Sổ'), findsOneWidget);
      expect(dismiss, findsOneWidget);
      final periodBottom = tester.getBottomLeft(find.byType(PeriodCard)).dy;
      final bannerRect = tester.getRect(banner);
      final quickTop = tester.getTopLeft(find.byType(QuickRecordPanel)).dy;
      expect(bannerRect.top, greaterThanOrEqualTo(periodBottom));
      expect(bannerRect.bottom, lessThanOrEqualTo(quickTop));
    });

    testWidgets('keeps the quick-record buttons on the first screen at 360 x '
        '800 and 100% text', (tester) async {
      await pumpHome(tester);
      final quick = tester.getRect(find.byType(QuickRecordPanel));
      expect(quick.bottom, lessThanOrEqualTo(800));
    });

    testWidgets('has nothing without an announcement', (tester) async {
      await pumpHome(tester, flags: FeatureFlagValues.defaults);
      expect(banner, findsNothing);
      expect(reporter.recorded, isEmpty);
    });

    testWidgets('follows the language of the app and falls back to Vietnamese '
        'when the English set is empty', (tester) async {
      await pumpHome(tester, locale: const Locale('en'));
      expect(find.text('New version'), findsOneWidget);
      expect(find.text('Open the book'), findsOneWidget);
      expect(find.text(en.announcementDismiss), findsNothing);

      await pumpHome(
        tester,
        locale: const Locale('en'),
        flags: _flags({
          'announcement_title_en': '',
          'announcement_body_en': '',
          'announcement_cta_label_en': '',
        }),
      );
      expect(find.text('Có bản mới'), findsOneWidget);
      expect(find.text('Xem Sổ'), findsOneWidget);
    });

    testWidgets('a viewer, who has no quick record, sees it too', (
      tester,
    ) async {
      await pumpHome(tester, role: HouseholdRole.viewer);
      expect(banner, findsOneWidget);
      expect(find.byType(QuickRecordPanel), findsNothing);
    });

    testWidgets('shows only inside its window: before, in, after', (
      tester,
    ) async {
      final flags = _flags({
        'announcement_start': '2026-12-20T00:00:00+07:00',
        'announcement_end': '2026-12-25T00:00:00+07:00',
      });
      await pumpHome(tester, flags: flags, now: DateTime.utc(2026, 12, 19, 16));
      expect(banner, findsNothing);
      await pumpHome(tester, flags: flags, now: DateTime.utc(2026, 12, 19, 17));
      expect(banner, findsOneWidget);
      await pumpHome(tester, flags: flags, now: DateTime.utc(2026, 12, 24, 17));
      expect(banner, findsNothing);
    });

    testWidgets('audience: free shows on the Free plan, paid shows nobody '
        'before a paid plan exists', (tester) async {
      await pumpHome(tester, flags: _flags({'announcement_audience': 'free'}));
      expect(banner, findsOneWidget);
      await pumpHome(tester, flags: _flags({'announcement_audience': 'paid'}));
      expect(banner, findsNothing);
      await pumpHome(
        tester,
        flags: _flags({'announcement_audience': 'paid'}),
        plan: HouseholdPlanTier.paid,
      );
      expect(banner, findsOneWidget);
      await pumpHome(
        tester,
        flags: _flags({'announcement_audience': 'free'}),
        plan: HouseholdPlanTier.paid,
      );
      expect(banner, findsNothing);
    });

    testWidgets('a wrong audience, wrong values: no banner, no crash, one '
        'report with no content', (tester) async {
      for (final overrides in [
        {'announcement_id': 'Not A Valid Id'},
        {'announcement_title_vi': 'x' * 61},
        {'announcement_body_vi': 'y' * 161},
        {'announcement_cta_label_vi': 'z' * 25},
        {'announcement_start': '2026-12-20T00:00:00'},
        {
          'announcement_start': '2026-12-25T00:00:00Z',
          'announcement_end': '2026-12-20T00:00:00Z',
        },
        {'announcement_audience': 'vip'},
        {'announcement_title_vi': '', 'announcement_title_en': ''},
      ]) {
        reporter.recorded.clear();
        await pumpHome(tester, flags: _flags(overrides));
        expect(banner, findsNothing, reason: '$overrides');
        expect(tester.takeException(), isNull, reason: '$overrides');
        expect(reporter.recorded, isNotEmpty, reason: '$overrides');
        final report = reporter.recorded.first;
        expect(report.error, isA<InvalidAnnouncementError>());
        expect(report.reason, invalidAnnouncementReason);
        for (final value in overrides.values) {
          if (value.length > 8) {
            expect('${report.error}${report.reason}', isNot(contains(value)));
          }
        }
      }
    });

    testWidgets('the same wrong values are reported once, however often they '
        'are read again', (tester) async {
      await pumpHome(
        tester,
        flags: _flags({'announcement_title_vi': 'x' * 61}),
      );
      expect(reporter.recorded, hasLength(1));
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp)))
        ..invalidate(announcementReadingProvider)
        ..read(announcementReadingProvider);
      await tester.pumpAndSettle();
      expect(reporter.recorded, hasLength(1));
    });

    testWidgets('a wrong route hides only the button', (tester) async {
      await pumpHome(
        tester,
        flags: _flags({'announcement_route': 'https://evil.test'}),
      );
      expect(banner, findsOneWidget);
      expect(cta, findsNothing);
    });

    testWidgets('the text is plain: no markup is interpreted', (tester) async {
      await pumpHome(
        tester,
        flags: _flags({'announcement_body_vi': '<b>đậm</b> **x** a.vn'}),
      );
      expect(find.text('<b>đậm</b> **x** a.vn'), findsOneWidget);
    });

    testWidgets('✕ hides it at once, keeps the id on the device and logs the '
        'two events with the id only', (tester) async {
      await pumpHome(tester);
      expect(banner, findsOneWidget);

      await tester.tap(dismiss);
      await tester.pumpAndSettle();

      expect(banner, findsNothing);
      expect(store.stored, ['news_1']);
      expect(analytics.announcementEvents.map((e) => e.event), [
        AnnouncementEvent.bannerShown,
        AnnouncementEvent.bannerDismissed,
      ]);
      for (final event in analytics.announcementEvents) {
        expect(event.parameters, {'announcement_id': 'news_1'});
      }
    });

    testWidgets('a hidden id stays hidden on the next start, a new id shows', (
      tester,
    ) async {
      final hidden = MemoryDismissedAnnouncementStore(['news_1']);
      await pumpHome(tester, dismissed: hidden);
      expect(banner, findsNothing);
      await pumpHome(
        tester,
        dismissed: hidden,
        flags: _flags({'announcement_id': 'news_2'}),
      );
      expect(banner, findsOneWidget);
    });

    testWidgets('the button opens the route through the check, logs the '
        'event and leaves the banner', (tester) async {
      final router = await pumpHome(tester);

      await tester.tap(cta);
      await tester.pumpAndSettle();

      expect(currentPath(router), '/book');
      expect(
        analytics.announcementEvents.map((e) => e.event),
        contains(AnnouncementEvent.ctaTapped),
      );
      expect(store.stored, isEmpty);
    });

    testWidgets('the button of /plan opens Home until the plan screen '
        'exists', (tester) async {
      final router = await pumpHome(
        tester,
        flags: _flags({'announcement_route': '/plan?offering=flash_test'}),
      );
      await tester.tap(cta);
      await tester.pumpAndSettle();
      expect(currentPath(router), '/home');
    });

    testWidgets('is logged once per id per session, however often Home '
        'builds', (tester) async {
      await pumpHome(tester);
      await pumpHome(tester);
      expect(
        analytics.announcementEvents.where(
          (e) => e.event == AnnouncementEvent.bannerShown,
        ),
        hasLength(1),
      );
    });

    testWidgets('a screen reader hears one region, then the button, then ✕', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpHome(tester);

      expect(
        find.bySemanticsLabel(
          'Thông báo từ OurMoney. Có bản mới. Mở OurMoney để xem điều mới.',
        ),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(cta),
        matchesSemantics(
          label: 'Xem Sổ',
          isButton: true,
          hasTapAction: true,
          hasFocusAction: true,
          isEnabled: true,
          hasEnabledState: true,
          isFocusable: true,
        ),
      );
      expect(find.byTooltip(vi.announcementDismiss), findsOneWidget);
      final close = tester.getSemantics(dismiss);
      expect(close.flagsCollection.isButton, isTrue);
      expect(
        '${close.label}${close.tooltip}',
        contains(vi.announcementDismiss),
      );
      expect(
        tester.getSemantics(banner).flagsCollection.isLiveRegion,
        isFalse,
        reason: 'not a live region',
      );
      semantics.dispose();
    });

    testWidgets('touch targets of ✕ and the button are at least 48', (
      tester,
    ) async {
      await pumpHome(tester);
      expect(tester.getSize(dismiss).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(dismiss).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(cta).height, greaterThanOrEqualTo(48));
    });

    testWidgets('wraps at 200% text without overflow, in both themes and both '
        'languages', (tester) async {
      for (final brightness in Brightness.values) {
        for (final locale in const [Locale('vi'), Locale('en')]) {
          await pumpHome(
            tester,
            textScale: 2,
            brightness: brightness,
            locale: locale,
            flags: _flags({
              'announcement_title_vi': 'T' * 60,
              'announcement_body_vi': 'nội dung dài ${'b' * 140}',
              'announcement_cta_label_vi': 'c' * 24,
              'announcement_title_en': '',
              'announcement_body_en': '',
              'announcement_cta_label_en': '',
            }),
          );
          expect(tester.takeException(), isNull);
          expect(banner, findsOneWidget);
        }
      }
    });

    testWidgets('expanded: in the left column, at the same place', (
      tester,
    ) async {
      await pumpHome(tester, size: expandedSize);
      final left = find.byKey(const ValueKey('home-left-column'));
      expect(left, findsOneWidget);
      expect(
        find.descendant(of: left, matching: find.byType(AnnouncementBanner)),
        findsOneWidget,
      );
      final bannerTop = tester.getTopLeft(banner).dy;
      expect(
        bannerTop,
        greaterThanOrEqualTo(tester.getBottomLeft(find.byType(PeriodCard)).dy),
      );
    });

    testWidgets('has no banner on other screens', (tester) async {
      await pumpShell(
        tester,
        location: '/book',
        overrides: [
          featureFlagsProvider.overrideWithValue(
            FakeFeatureFlags(initial: _flags()),
          ),
        ],
      );
      expect(banner, findsNothing);
    });

    testWidgets('goes when the end passes and the app comes back to the '
        'foreground', (tester) async {
      var now = DateTime.utc(2026, 12, 24, 16);
      await pumpShell(
        tester,
        households: FakeHouseholdRepository.owner(),
        overrides: [
          featureFlagsProvider.overrideWithValue(
            FakeFeatureFlags(
              initial: _flags({
                'announcement_end': '2026-12-25T00:00:00+07:00',
              }),
            ),
          ),
          dismissedAnnouncementStoreProvider.overrideWithValue(store),
          analyticsServiceProvider.overrideWithValue(analytics),
        ],
        clock: () => now,
      );
      expect(banner, findsOneWidget);

      now = DateTime.utc(2026, 12, 24, 17);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(banner, findsNothing);
    });
  });

  group('goldens (Windows)', () {
    final enabled = goldenPlatforms.contains(Platform.operatingSystem);

    for (final brightness in Brightness.values) {
      testWidgets('Home with the announcement, compact ${brightness.name}', (
        tester,
      ) async {
        await pumpHome(tester, brightness: brightness);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
            'goldens/${Platform.operatingSystem}/'
            'home_announcement_compact_${brightness.name}.png',
          ),
        );
      }, skip: !enabled);
    }
  });
}
