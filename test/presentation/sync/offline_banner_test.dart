import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/sign_in_screen.dart';
import 'package:our_money/presentation/household/create_household_screen.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';
import 'package:our_money/presentation/sync/offline_banner.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/services/connectivity_service.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';
import '../../support/theme_harness.dart';

/// A [ConnectivityService] that never answers: the state stays loading.
class _SilentConnectivity implements ConnectivityService {
  final StreamController<bool> _never = StreamController<bool>();

  @override
  Stream<bool> watchOnline() => _never.stream;

  @override
  Future<bool> isOnline() async => true;
}

final Finder _banner = find.byType(OfflineBanner);

final Finder _bannerBox = find.descendant(
  of: _banner,
  matching: find.byType(ColoredBox),
);

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  Finder bannerText(AppLocalizations l10n) =>
      find.descendant(of: _banner, matching: find.text(l10n.offlineBanner));

  testWidgets('offline: the text and the cloud_off icon under the top bar, '
      'on surface-container-highest', (tester) async {
    await pumpShell(tester, connectivity: FakeConnectivityService.offline());

    expect(bannerText(vi), findsOneWidget);
    expect(
      find.descendant(of: _banner, matching: find.byIcon(Icons.cloud_off)),
      findsOneWidget,
    );
    final topBar = find.byType(AppTopBar);
    expect(find.descendant(of: topBar, matching: _banner), findsOneWidget);
    // Under the bar's own row (the household switcher), as wide as the bar,
    // and the bar ends with it.
    final bannerRect = tester.getRect(_bannerBox);
    expect(bannerRect.top, greaterThanOrEqualTo(topAppBarMinHeight));
    expect(bannerRect.width, tester.getSize(topBar).width);
    expect(bannerRect.height, greaterThanOrEqualTo(offlineBannerMinHeight));
    expect(tester.getBottomLeft(topBar).dy, bannerRect.bottom);
    final box = tester.widget<ColoredBox>(_bannerBox);
    final colors = tester.element(_banner).appColors;
    expect(box.color, colors.surfaceContainerHighest);
    final text = tester.widget<Text>(bannerText(vi));
    expect(text.style?.color, colors.onSurface);
  });

  testWidgets('online there is no banner', (tester) async {
    await pumpShell(tester, connectivity: FakeConnectivityService());
    expect(find.text(vi.offlineBanner), findsNothing);
  });

  testWidgets('while not known yet there is no banner', (tester) async {
    await pumpShell(tester, connectivity: _SilentConnectivity());
    expect(find.text(vi.offlineBanner), findsNothing);
  });

  testWidgets('it shows when the connection goes and hides when it comes '
      'back', (tester) async {
    final connectivity = FakeConnectivityService();
    await pumpShell(tester, connectivity: connectivity);
    final heightOnline = tester.getSize(find.byType(AppTopBar)).height;

    connectivity.online = false;
    await tester.pumpAndSettle();
    expect(bannerText(vi), findsOneWidget);
    expect(
      tester.getSize(find.byType(AppTopBar)).height,
      greaterThan(heightOnline),
    );

    connectivity.online = true;
    await tester.pumpAndSettle();
    expect(find.text(vi.offlineBanner), findsNothing);
    expect(tester.getSize(find.byType(AppTopBar)).height, heightOnline);
  });

  testWidgets('expanded: above the page heading, the full width of the '
      'content', (tester) async {
    await pumpShell(
      tester,
      size: expandedSize,
      connectivity: FakeConnectivityService.offline(),
    );

    expect(bannerText(vi), findsOneWidget);
    expect(find.byType(AppTopBar), findsNothing);
    final page = find.ancestor(of: _banner, matching: find.byType(Scaffold));
    final heading = find.descendant(
      of: page.first,
      matching: find.text(vi.navHome),
    );
    expect(
      tester.getRect(_bannerBox).bottom,
      lessThanOrEqualTo(tester.getTopLeft(heading).dy),
    );
    expect(tester.getSize(_bannerBox).width, tester.getSize(page.first).width);
  });

  testWidgets('on a child screen, under its top bar', (tester) async {
    await pumpShell(
      tester,
      location: '/household/members',
      connectivity: FakeConnectivityService.offline(),
    );

    expect(
      find.descendant(of: find.byType(AppTopBar), matching: _banner),
      findsOneWidget,
    );
    expect(bannerText(vi), findsOneWidget);
  });

  testWidgets('screen readers find one labelled node, not a live region', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpShell(tester, connectivity: FakeConnectivityService.offline());

    expect(
      find.descendant(
        of: _banner,
        matching: find.bySemanticsLabel(vi.offlineBanner),
      ),
      findsOneWidget,
    );
    final node = tester.getSemantics(_bannerBox);
    expect(node.label, vi.offlineBanner);
    expect(node.flagsCollection.isLiveRegion, isFalse);
    semantics.dispose();
  });

  for (final english in [false, true]) {
    testWidgets('at 360 px and 200% text it wraps without overflowing '
        '(${english ? 'en' : 'vi'})', (tester) async {
      await pumpShell(
        tester,
        locale: english ? const Locale('en') : fallbackLocale,
        textScale: 2,
        connectivity: FakeConnectivityService.offline(),
      );

      expect(bannerText(english ? en : vi), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('S1, with no top bar: at the top of the screen', (tester) async {
    await pumpAuthApp(tester, connectivity: FakeConnectivityService.offline());

    expect(find.byType(SignInScreen), findsOneWidget);
    expect(bannerText(vi), findsOneWidget);
    expect(find.byType(AppTopBar), findsNothing);
    expect(tester.getRect(_bannerBox).top, 0);
  });

  testWidgets('S3 shows it under its top bar or at the top', (tester) async {
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      households: FakeHouseholdRepository.none(),
      connectivity: FakeConnectivityService.offline(),
    );

    expect(find.byType(CreateHouseholdScreen), findsOneWidget);
    expect(bannerText(vi), findsOneWidget);
  });

  testWidgets('the splash screen shows it at the top', (tester) async {
    setUpTestView(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectivityServiceProvider.overrideWithValue(
            FakeConnectivityService.offline(),
          ),
        ],
        child: themedApp(home: const SplashScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(bannerText(vi), findsOneWidget);
    expect(
      tester.getRect(_bannerBox).bottom,
      lessThanOrEqualTo(tester.getTopLeft(find.text(vi.appTitle)).dy),
    );
  });

  testWidgets('the screen of a membership that ended shows it at the top', (
    tester,
  ) async {
    final households = FakeHouseholdRepository.owner();
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      households: households,
      connectivity: FakeConnectivityService.offline(),
    );
    households
      ..statuses[testHouseholdId] = MemberStatus.removed
      ..emit(households.households!);
    await tester.pumpAndSettle();

    final title = find.text(vi.householdExitTitle(testHouseholdName));
    expect(title, findsOneWidget);
    expect(bannerText(vi), findsOneWidget);
    expect(
      tester.getRect(_bannerBox).bottom,
      lessThanOrEqualTo(tester.getTopLeft(title).dy),
    );
  });

  testWidgets('it never blocks: the bottom bar still navigates offline', (
    tester,
  ) async {
    final router = await pumpShell(
      tester,
      connectivity: FakeConnectivityService.offline(),
    );

    await tester.tap(find.text(vi.navBook).last);
    await tester.pumpAndSettle();
    expect(currentPath(router), '/book');
    expect(bannerText(vi), findsOneWidget);
  });
}
