import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/presentation/admin/admin_overview_page.dart';

import '../test/support/admin_stats_fixtures.dart';
import '../test/support/fake_admin_api.dart';
import '../test/support/shell_harness.dart';
import 'support/screenshots.dart';

/// Story 18.4 (web, Emulator-free: a fake `AdminApi` returns sample figures;
/// `adminGetStats`, the job and the Rules are tested on the Emulator in
/// `functions/test/` and `test/rules/`; nothing calls Google Analytics, and
/// the link opener is a stand-in): an admin opens `/admin` and sees the
/// tiles, the chart of new users and its table form, and the card that links
/// to Google Analytics. Checked with `flutter analyze` in the batch; the epic
/// QA step runs it.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('an admin opens /admin and sees the figures', (tester) async {
    final opened = <Uri>[];
    await pumpShell(
      tester,
      location: AppRoutes.admin,
      size: expandedSize,
      overrides: [
        adminApiProvider.overrideWithValue(
          FakeAdminApi(stats: Ok(sampleAdminStats())),
        ),
        adminEnabledProvider.overrideWithValue(true),
        flavorProvider.overrideWithValue(Flavor.dev),
        linkOpenerProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return true;
        }),
      ],
    );

    expect(find.byKey(adminOverviewPageKey), findsOneWidget);
    for (final id in [
      'users',
      'households',
      'signups',
      'dau',
      'wau',
      'mau',
      'stickiness',
      'recorders',
    ]) {
      expect(find.byKey(adminTileKey(id)), findsOneWidget, reason: id);
    }
    expect(find.byKey(adminUpdatedKey), findsOneWidget);
    expect(find.byKey(adminChartBarsKey), findsOneWidget);
    await takeScreenshot(binding, tester, 'admin_overview_tiles');

    await tester.ensureVisible(find.byKey(adminChartToggleKey));
    await tester.tap(find.byKey(adminChartToggleKey));
    await tester.pumpAndSettle();
    expect(find.byKey(adminChartTableKey), findsOneWidget);
    await takeScreenshot(binding, tester, 'admin_overview_chart_table');

    await tester.ensureVisible(find.byKey(adminDurationOpenKey));
    await tester.tap(find.byKey(adminDurationOpenKey));
    await tester.pump();
    expect(opened, hasLength(1));
    await takeScreenshot(binding, tester, 'admin_overview_duration');
  });

  testWidgets('before the first night there is an empty-state', (tester) async {
    await pumpShell(
      tester,
      location: AppRoutes.admin,
      size: expandedSize,
      overrides: [
        adminApiProvider.overrideWithValue(FakeAdminApi()),
        adminEnabledProvider.overrideWithValue(true),
        flavorProvider.overrideWithValue(Flavor.dev),
      ],
    );

    expect(find.byKey(adminStatsEmptyKey), findsOneWidget);
    expect(find.byKey(adminTileKey('users')), findsNothing);
  });
}
