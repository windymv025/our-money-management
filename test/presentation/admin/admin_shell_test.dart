import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart'
    show appLocalizationsDelegates, fallbackLocale;
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/admin/admin_overview_page.dart'
    show adminStatsEmptyKey;
import 'package:our_money/presentation/admin/admin_pages.dart';
import 'package:our_money/presentation/admin/admin_reauth.dart';
import 'package:our_money/presentation/admin/admin_shell.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

import '../../support/fake_admin_api.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';
import '../../support/theme_harness.dart';

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  Future<GoRouterHandle> pump(
    WidgetTester tester, {
    FakeAdminApi? api,
    String location = AppRoutes.admin,
    Size size = compactSize,
    double textScale = 1,
    Brightness brightness = Brightness.light,
    Flavor flavor = Flavor.dev,
    bool enabled = true,
  }) async {
    final fake = api ?? FakeAdminApi();
    final router = await pumpShell(
      tester,
      location: location,
      size: size,
      textScale: textScale,
      brightness: brightness,
      overrides: [
        adminApiProvider.overrideWithValue(fake),
        adminEnabledProvider.overrideWithValue(enabled),
        flavorProvider.overrideWithValue(flavor),
      ],
    );
    return GoRouterHandle(router, fake);
  }

  group('the frame', () {
    testWidgets('compact: title, chip, back button and the four sections', (
      tester,
    ) async {
      await pump(tester);

      expect(find.text(vi.adminConsoleTitle), findsOneWidget);
      expect(find.byKey(adminEnvChipKey), findsOneWidget);
      expect(find.text('dev'), findsOneWidget);
      expect(find.byKey(adminBackToAppKey), findsOneWidget);
      for (final section in AdminSection.values) {
        expect(find.byKey(adminNavKey(section)), findsOneWidget);
      }
      expect(find.byKey(adminOverviewPageKey), findsOneWidget);
      // The overview has no figures from the fake API: an empty-state.
      expect(find.byKey(adminStatsEmptyKey), findsOneWidget);
    });

    testWidgets('expanded: the same sections in a side list', (tester) async {
      await pump(tester, size: expandedSize);

      for (final section in AdminSection.values) {
        expect(find.byKey(adminNavKey(section)), findsOneWidget);
      }
      final nav = tester.getTopLeft(
        find.byKey(adminNavKey(AdminSection.users)),
      );
      final overview = tester.getTopLeft(
        find.byKey(adminNavKey(AdminSection.overview)),
      );
      // Stacked in one column, not side by side.
      expect(nav.dx, overview.dx);
      expect(nav.dy, greaterThan(overview.dy));
    });

    testWidgets('each navigation item opens its page', (tester) async {
      final handle = await pump(tester);
      for (final (section, page) in [
        (AdminSection.users, adminUsersPageKey),
        (AdminSection.promo, adminPromoPageKey),
        (AdminSection.fraud, adminFraudPageKey),
        (AdminSection.overview, adminOverviewPageKey),
      ]) {
        await tester.ensureVisible(find.byKey(adminNavKey(section)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(adminNavKey(section)));
        await tester.pumpAndSettle();
        expect(find.byKey(page), findsOneWidget);
        expect(currentPath(handle.router), section.path);
      }
    });

    testWidgets('the prod chip uses the error container, dev does not', (
      tester,
    ) async {
      await pump(tester, flavor: Flavor.prod);
      expect(find.text('prod'), findsOneWidget);
      final prod = tester.widget<DecoratedBox>(find.byKey(adminEnvChipKey));
      final prodColor = (prod.decoration as BoxDecoration).color;

      await pump(tester);
      final dev = tester.widget<DecoratedBox>(find.byKey(adminEnvChipKey));
      expect((dev.decoration as BoxDecoration).color, isNot(prodColor));
    });

    testWidgets('"Về app" goes Home', (tester) async {
      final handle = await pump(tester);

      await tester.tap(find.byKey(adminBackToAppKey));
      await tester.pumpAndSettle();

      expect(currentPath(handle.router), AppRoutes.home);
    });

    testWidgets('calls adminGetSession once; a refusal goes Home', (
      tester,
    ) async {
      final api = FakeAdminApi(
        sessionAnswers: [const Err(AdminFailure.permissionDenied)],
      );
      final handle = await pump(tester, api: api);

      expect(api.sessionCalls, 1);
      expect(currentPath(handle.router), AppRoutes.home);
    });

    testWidgets('200% text does not overflow in either layout', (tester) async {
      await pump(tester, textScale: 2);
      expect(tester.takeException(), isNull);
      await pump(tester, size: expandedSize, textScale: 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the navigation and its items are in the semantics tree', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(tester);

      expect(find.bySemanticsLabel(vi.adminNavLabel), findsOneWidget);
      final selected = tester.getSemantics(
        find.byKey(adminNavKey(AdminSection.overview)),
      );
      expect(selected.label, vi.adminNavOverview);
      expect(
        find.bySemanticsLabel(vi.adminEnvChipLabel('dev')),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });

  group("Android's back button", () {
    for (final (from, to) in [
      (AppRoutes.adminUserPath('uid-1'), AppRoutes.adminUsers),
      (AppRoutes.adminPromo, AppRoutes.admin),
      (AppRoutes.admin, AppRoutes.home),
    ]) {
      testWidgets('goes from $from to $to', (tester) async {
        final handle = await pump(tester, location: from);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        expect(currentPath(handle.router), to);
      });
    }
  });

  test('the console is on for Android and off for iOS', () {
    for (final (platform, on) in [
      (TargetPlatform.android, true),
      (TargetPlatform.iOS, false),
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(adminEnabledProvider), on);
    }
  });

  group('the entries (claim only)', () {
    Future<void> pumpHome(
      WidgetTester tester, {
      required bool admin,
      bool enabled = true,
      Size size = compactSize,
      String? location,
    }) async {
      await pumpShell(
        tester,
        size: size,
        location: location ?? AppDestination.settings.path,
        overrides: [
          adminApiProvider.overrideWithValue(FakeAdminApi(admin: admin)),
          adminEnabledProvider.overrideWithValue(enabled),
          flavorProvider.overrideWithValue(Flavor.dev),
        ],
      );
    }

    testWidgets('S34 shows the last row with the claim and opens the console', (
      tester,
    ) async {
      await pumpHome(tester, admin: true);
      const row = ValueKey('settings-admin');
      await tester.scrollUntilVisible(find.byKey(row), 300);

      expect(
        find.byKey(const ValueKey('admin-entry-settings')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(row));
      await tester.pumpAndSettle();

      expect(find.byKey(adminOverviewPageKey), findsOneWidget);
    });

    testWidgets('S34 has no row without the claim', (tester) async {
      await pumpHome(tester, admin: false);
      expect(find.byKey(const ValueKey('settings-admin')), findsNothing);
    });

    testWidgets('S34 has no row where the console is off', (tester) async {
      await pumpHome(tester, admin: true, enabled: false);
      expect(find.byKey(const ValueKey('settings-admin')), findsNothing);
    });

    testWidgets('the sidebar shows the last item with the claim', (
      tester,
    ) async {
      await pumpHome(
        tester,
        admin: true,
        size: expandedSize,
        location: AppRoutes.home,
      );
      expect(find.byKey(const ValueKey('admin-entry-sidebar')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('admin-entry-sidebar')));
      await tester.pumpAndSettle();

      expect(find.byKey(adminOverviewPageKey), findsOneWidget);
    });

    testWidgets('the sidebar has no item without the claim or off the web', (
      tester,
    ) async {
      await pumpHome(
        tester,
        admin: false,
        size: expandedSize,
        location: AppRoutes.home,
      );
      expect(find.byKey(const ValueKey('admin-entry-sidebar')), findsNothing);

      await pumpHome(
        tester,
        admin: true,
        enabled: false,
        size: expandedSize,
        location: AppRoutes.home,
      );
      expect(find.byKey(const ValueKey('admin-entry-sidebar')), findsNothing);
    });
  });

  group('runAdminWithReauth', () {
    Future<Result<String, AdminFailure>?> run(
      WidgetTester tester,
      FakeAdminApi api,
      List<Result<String, AdminFailure>> answers, {
      Future<void> Function()? afterDialog,
    }) async {
      var calls = 0;
      Result<String, AdminFailure>? outcome;
      setUpTestView(tester, size: compactSize, locales: [fallbackLocale]);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authServiceProvider.overrideWithValue(FakeAuthService.signedIn()),
            appClockProvider.overrideWithValue(testClock),
            adminApiProvider.overrideWithValue(api),
          ],
          child: MaterialApp(
            theme: buildAppTheme(Brightness.light),
            locale: fallbackLocale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: appLocalizationsDelegates,
            home: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () async {
                  outcome = await runAdminWithReauth<String>(
                    context,
                    ref,
                    () async {
                      final index = calls < answers.length
                          ? calls
                          : answers.length - 1;
                      calls++;
                      return answers[index];
                    },
                  );
                },
                child: const Text('run'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('run'));
      await tester.pumpAndSettle();
      if (afterDialog != null) await afterDialog();
      return outcome;
    }

    testWidgets('no reauth: the first answer is the result', (tester) async {
      final api = FakeAdminApi();
      final outcome = await run(tester, api, [const Ok('done')]);

      expect(outcome, const Ok<String, AdminFailure>('done'));
      expect(api.claimRefreshes, isEmpty);
    });

    testWidgets('reauth: the dialog opens, then the call runs once more', (
      tester,
    ) async {
      final api = FakeAdminApi();
      final outcome = await run(
        tester,
        api,
        [const Err(AdminFailure.reauth), const Ok('done')],
        afterDialog: () async {
          expect(find.text(vi.adminReauthTitle), findsOneWidget);
          await tester.tap(find.byKey(const ValueKey('admin-reauth-confirm')));
          await tester.pumpAndSettle();
        },
      );

      expect(outcome, const Ok<String, AdminFailure>('done'));
      // The token is renewed before the retry.
      expect(api.claimRefreshes, [true]);
    });

    testWidgets('closing the dialog keeps the reauth failure', (tester) async {
      final api = FakeAdminApi();
      final outcome = await run(
        tester,
        api,
        [const Err(AdminFailure.reauth), const Ok('done')],
        afterDialog: () async {
          await tester.tap(find.text(vi.commonCancel));
          await tester.pumpAndSettle();
        },
      );

      expect(outcome, const Err<String, AdminFailure>(AdminFailure.reauth));
      expect(api.claimRefreshes, isEmpty);
    });
  });

  for (final (name, brightness) in [
    ('', Brightness.light),
    ('_dark', Brightness.dark),
  ]) {
    testWidgets('admin shell expanded golden$name', (tester) async {
      await pump(tester, size: expandedSize, brightness: brightness);

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/admin_shell_expanded$name.png',
        ),
      );
    });
  }
}

/// The router of a pumped shell and the fake API behind it.
class GoRouterHandle {
  /// Bundles them.
  const new(this.router, this.api);

  /// The router.
  final GoRouter router;

  /// The fake API.
  final FakeAdminApi api;
}
