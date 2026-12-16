import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/admin/admin_overview_page.dart';
import 'package:our_money/presentation/admin/admin_stat_tile.dart';

import '../../support/admin_stats_fixtures.dart';
import '../../support/fake_admin_api.dart';
import '../../support/shell_harness.dart';

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  Future<FakeAdminApi> pump(
    WidgetTester tester, {
    FakeAdminApi? api,
    Size size = compactSize,
    double textScale = 1,
    Brightness brightness = Brightness.light,
    List<Uri>? opened,
  }) async {
    final fake = api ?? FakeAdminApi(stats: Ok(sampleAdminStats()));
    await pumpShell(
      tester,
      location: AppRoutes.admin,
      size: size,
      textScale: textScale,
      brightness: brightness,
      overrides: [
        adminApiProvider.overrideWithValue(fake),
        adminEnabledProvider.overrideWithValue(true),
        flavorProvider.overrideWithValue(Flavor.dev),
        if (opened != null)
          linkOpenerProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
      ],
    );
    return fake;
  }

  String textOf(WidgetTester tester, Key key) =>
      tester.widget<Text>(find.byKey(key)).data!;

  group('with figures', () {
    testWidgets('shows the eight tiles with the figures of the newest day', (
      tester,
    ) async {
      await pump(tester);

      expect(find.byKey(adminOverviewPageKey), findsOneWidget);
      for (final (id, label, value) in [
        ('users', vi.adminTileUsers, '1.234'),
        ('households', vi.adminTileHouseholds, '410'),
        ('signups', vi.adminTileSignups, '6'),
        ('dau', vi.adminTileDau, '87'),
        ('wau', vi.adminTileWau, '210'),
        ('mau', vi.adminTileMau, '348'),
        ('stickiness', vi.adminTileStickiness, '25,0%'),
        ('recorders', vi.adminTileRecorders, '41'),
      ]) {
        final tile = find.byKey(adminTileKey(id));
        await tester.ensureVisible(tile);
        expect(tile, findsOneWidget, reason: id);
        expect(
          find.descendant(of: tile, matching: find.text(label)),
          findsOneWidget,
          reason: id,
        );
        expect(
          find.descendant(of: tile, matching: find.text(value)),
          findsOneWidget,
          reason: id,
        );
      }
      expect(find.byType(AdminStatTile), findsNWidgets(8));
    });

    testWidgets('asks for the days up to yesterday, from 30 days back', (
      tester,
    ) async {
      final api = await pump(tester);

      expect(api.statsCalls, hasLength(1));
      final (from, to) = api.statsCalls.single;
      expect(RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(from), isTrue);
      expect(RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(to), isTrue);
      expect(from.compareTo(to), lessThan(0));
    });

    testWidgets('says up to which day the figures are and when updated', (
      tester,
    ) async {
      await pump(tester);

      expect(
        textOf(tester, adminUpdatedKey),
        vi.adminOverviewUpdated('15/12/2026'),
      );
      expect(textOf(tester, adminUpdatedKey), contains('01:00'));
    });

    testWidgets('compact: two tiles a row; expanded: four', (tester) async {
      await pump(tester);
      Offset at(String id) => tester.getTopLeft(find.byKey(adminTileKey(id)));
      expect(at('users').dy, at('households').dy);
      expect(at('signups').dy, greaterThan(at('users').dy));
      expect(at('signups').dy, at('dau').dy);

      await pump(tester, size: expandedSize);
      expect(at('users').dy, at('dau').dy);
      expect(at('wau').dy, greaterThan(at('users').dy));
      expect(at('wau').dy, at('recorders').dy);
    });

    testWidgets('the chart has a title, a text summary and a table form', (
      tester,
    ) async {
      await pump(tester);
      await tester.ensureVisible(find.byKey(adminChartKey));

      expect(find.text(vi.adminChartTitle), findsOneWidget);
      // The signups of the 30 days: 29 days of i % 5 (sum 56) and 6 for the
      // last day.
      expect(find.text(vi.adminChartSummary('62')), findsOneWidget);
      expect(find.byKey(adminChartBarsKey), findsOneWidget);
      expect(find.byKey(adminChartTableKey), findsNothing);

      await tester.ensureVisible(find.byKey(adminChartToggleKey));
      await tester.tap(find.byKey(adminChartToggleKey));
      await tester.pumpAndSettle();

      expect(find.byKey(adminChartTableKey), findsOneWidget);
      expect(find.byKey(adminChartBarsKey), findsNothing);
      expect(find.text(vi.adminTableSignups), findsOneWidget);
      expect(
        find.byKey(const ValueKey('admin-chart-row-2026-12-15')),
        findsOneWidget,
      );
      expect(find.text(vi.reportsShowChart), findsOneWidget);
    });

    testWidgets('shows the groups of users and of Premium sources', (
      tester,
    ) async {
      await pump(tester);
      for (final (id, title, rows) in [
        (
          'frequency',
          vi.adminGroupFrequency,
          [
            (vi.adminBucketOne, '120'),
            (vi.adminBucketTwoToSeven, '98'),
            (vi.adminBucketEightToTwenty, '80'),
            (vi.adminBucketTwentyOnePlus, '50'),
          ],
        ),
        (
          'recording',
          vi.adminGroupRecording,
          [(vi.adminBucketOne, '70'), (vi.adminBucketTwentyOnePlus, '15')],
        ),
        (
          'platforms',
          vi.adminGroupPlatforms,
          [
            (vi.adminPlatformAndroid, '250'),
            (vi.adminPlatformWeb, '90'),
            (vi.adminPlatformIos, '8'),
          ],
        ),
        (
          'premium',
          vi.adminGroupPremium,
          [
            (vi.adminSourceStore, '12'),
            (vi.adminSourceGrant, '5'),
            (vi.adminSourcePromo, '9'),
          ],
        ),
      ]) {
        final group = find.byKey(adminGroupKey(id));
        await tester.ensureVisible(group);
        expect(group, findsOneWidget, reason: id);
        expect(
          find.descendant(of: group, matching: find.text(title)),
          findsOneWidget,
        );
        for (final (label, value) in rows) {
          expect(
            find.descendant(of: group, matching: find.text(label)),
            findsOneWidget,
            reason: '$id $label',
          );
          expect(
            find.descendant(of: group, matching: find.text(value)),
            findsWidgets,
            reason: '$id $value',
          );
        }
      }
    });

    testWidgets(
      'the duration card: a sentence and the GA4 link, opened outside',
      (tester) async {
        final opened = <Uri>[];
        await pump(tester, opened: opened);
        await tester.ensureVisible(find.byKey(adminDurationCardKey));

        expect(find.text(vi.adminDurationTitle), findsOneWidget);
        expect(find.text(vi.adminDurationBody), findsOneWidget);
        expect(vi.adminDurationBody, contains('Google Analytics'));

        await tester.tap(find.byKey(adminDurationOpenKey));
        await tester.pump();

        expect(opened, [ga4HomeUrl]);
      },
    );

    testWidgets('200% text does not overflow in either layout', (tester) async {
      await pump(tester, textScale: 2);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.byKey(adminDurationCardKey),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(tester.takeException(), isNull);

      await pump(tester, size: expandedSize, textScale: 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a tile reads as one item, "label: value", then the caption', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(tester);

      final users = tester.getSemantics(find.byKey(adminTileKey('users')));
      expect(users.label, vi.adminTileSpoken(vi.adminTileUsers, '1.234'));
      final dau = tester.getSemantics(find.byKey(adminTileKey('dau')));
      expect(
        dau.label,
        '${vi.adminTileSpoken(vi.adminTileDau, '87')}, '
        '${vi.adminTileDauCaption}',
      );
      semantics.dispose();
    });

    testWidgets('the chart is out of the semantics tree, the summary is in', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(tester);
      await tester.ensureVisible(find.byKey(adminChartKey));

      expect(find.bySemanticsLabel(vi.adminChartSummary('62')), findsOneWidget);
      expect(
        find.semantics.byLabel(RegExp(r'^\d{2}/\d{2}$')),
        findsNothing,
        reason: 'the axis labels of the painted chart are hidden',
      );
      semantics.dispose();
    });

    testWidgets('English uses its own separators', (tester) async {
      final api = FakeAdminApi(stats: Ok(sampleAdminStats()));
      await pumpShell(
        tester,
        location: AppRoutes.admin,
        locale: const Locale('en'),
        overrides: [
          adminApiProvider.overrideWithValue(api),
          adminEnabledProvider.overrideWithValue(true),
          flavorProvider.overrideWithValue(Flavor.dev),
          appLanguageProvider.overrideWithValue(AppLanguage.en),
        ],
      );

      expect(
        find.descendant(
          of: find.byKey(adminTileKey('users')),
          matching: find.text('1,234'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(adminTileKey('stickiness')),
          matching: find.text('25.0%'),
        ),
        findsOneWidget,
      );
    });
  });

  group('without figures', () {
    testWidgets('an empty-state, no tiles', (tester) async {
      await pump(tester, api: FakeAdminApi());

      expect(find.byKey(adminStatsEmptyKey), findsOneWidget);
      expect(find.text(vi.adminStatsEmptyTitle), findsOneWidget);
      expect(find.byType(AdminStatTile), findsNothing);
      expect(find.byKey(adminChartKey), findsNothing);
    });

    testWidgets('an error message, and "Thử lại" loads again', (tester) async {
      final api = FakeAdminApi(stats: const Err(AdminFailure.unknown));
      await pump(tester, api: api);

      expect(find.byKey(adminStatsFailedKey), findsOneWidget);
      expect(find.text(vi.adminStatsFailed), findsOneWidget);
      expect(api.statsCalls, hasLength(1));

      api.stats = Ok(sampleAdminStats());
      await tester.tap(find.byKey(adminStatsRetryKey));
      await tester.pumpAndSettle();

      expect(api.statsCalls, hasLength(2));
      expect(find.byType(AdminStatTile), findsNWidgets(8));
    });

    testWidgets('200% text does not overflow the empty-state', (tester) async {
      await pump(tester, api: FakeAdminApi(), textScale: 2);
      expect(tester.takeException(), isNull);
    });
  });

  for (final (name, brightness) in [
    ('', Brightness.light),
    ('_dark', Brightness.dark),
  ]) {
    testWidgets('admin overview expanded golden$name', (tester) async {
      await pump(tester, size: expandedSize, brightness: brightness);

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/admin_overview_expanded$name.png',
        ),
      );
    });
  }
}
