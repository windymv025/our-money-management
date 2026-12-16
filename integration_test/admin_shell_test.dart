import 'package:flutter/widgets.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/presentation/admin/admin_pages.dart';
import 'package:our_money/presentation/admin/admin_shell.dart';

import '../test/support/fake_admin_api.dart';
import '../test/support/shell_harness.dart';
import 'support/screenshots.dart';

/// Story 18.3 (web, Emulator-free: a fake `AdminApi` stands in for the
/// callable; the Command, the claim script and the Rules are tested on the
/// Emulator in `functions/test/` and `test/rules/`): an admin opens the
/// console from the sidebar, walks the four sections and goes back to the
/// app. Checked with `flutter analyze` in the batch; the epic QA step runs it.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('an admin opens the console, walks it and goes back', (
    tester,
  ) async {
    await pumpShell(
      tester,
      location: AppRoutes.home,
      size: expandedSize,
      overrides: [
        adminApiProvider.overrideWithValue(FakeAdminApi()),
        adminEnabledProvider.overrideWithValue(true),
        flavorProvider.overrideWithValue(Flavor.dev),
      ],
    );

    await tester.tap(find.byKey(const ValueKey('admin-entry-sidebar')));
    await tester.pumpAndSettle();
    expect(find.byKey(adminOverviewPageKey), findsOneWidget);
    expect(find.byKey(adminEnvChipKey), findsOneWidget);
    await takeScreenshot(binding, tester, 'admin_shell_overview');

    for (final (section, page) in [
      (AdminSection.users, adminUsersPageKey),
      (AdminSection.promo, adminPromoPageKey),
      (AdminSection.fraud, adminFraudPageKey),
    ]) {
      await tester.tap(find.byKey(adminNavKey(section)));
      await tester.pumpAndSettle();
      expect(find.byKey(page), findsOneWidget);
    }
    await takeScreenshot(binding, tester, 'admin_shell_fraud');

    await tester.tap(find.byKey(adminBackToAppKey));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('admin-entry-sidebar')), findsOneWidget);
  });
}
