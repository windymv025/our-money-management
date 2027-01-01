import 'package:flex_color_scheme/flex_color_scheme.dart' show FlexScheme;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/domain/accounts/collapsed_groups_repository.dart';
import 'package:our_money/domain/auth/account_repository.dart';
import 'package:our_money/domain/household/household_repository.dart';
import 'package:our_money/domain/household/household_settings_repository.dart';
import 'package:our_money/domain/household/members_repository.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/shell/full_screen_page.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/color_themes.dart'
    show defaultColorScheme;
import 'package:our_money/services/connectivity_service.dart';
import 'package:our_money/services/file_sharer.dart';
import 'package:our_money/services/home_screen_hint_service.dart';

import 'fake_account_repository.dart';
import 'fake_auth_service.dart';
import 'fake_file_sharer.dart';
import 'fake_household_repository.dart';
import 'fake_household_settings_repository.dart';
import 'fake_local_data_repository.dart';
import 'fake_members_repository.dart';
import 'fake_user_settings_repository.dart';
import 'theme_harness.dart';

/// Path of a root route outside the shell that shows a [FullScreenPage],
/// standing in for a full-screen edit screen.
const String testEditPath = '/test-edit';

/// Title of the [FullScreenPage] at [testEditPath].
const String testEditTitle = 'Giao dịch mới';

/// Compact phone size used by most tests.
const Size compactSize = Size(360, 800);

/// Expanded desktop size used by most tests.
const Size expandedSize = Size(1280, 800);

/// Pumps the app's routes ([appRoutes]) plus [testEditPath] in a
/// [GoRouter] that starts at [location], with the OurMoney themes and
/// [locale], on a view of [size], signed in as [testUser] with
/// [pendingChanges] (by default 0) changes waiting to sync and the device
/// data of [localData] (by default a [FakeLocalDataRepository]), in the
/// households of [households] (by default the owner of [testHousehold]),
/// on [testNow], with the household's members and invites in [members] (by
/// default a [FakeMembersRepository]), sharing through [sharer] (by default
/// one that opens) and invite links at [inviteOrigin] (by default
/// [testInviteOrigin]; none unless [withInviteOrigin]), with the user
/// settings of [settings] (by default a [FakeUserSettingsRepository]),
/// online or not as [connectivity] says (by default always online), in
/// the browser [homeScreenHint] describes (by default none), with the
/// ledger of [ledger] (by default none) and the collapsed account groups
/// of [collapsedGroups] (by default kept in memory), the household
/// settings written through [householdSettings] (by default a
/// [FakeHouseholdSettingsRepository] on [households] when it is a fake),
/// exported files handed to [fileSharer] (by default a [FakeFileSharer]),
/// the sign-in of [auth] (by default [FakeAuthService.signedIn]), the
/// user's own account [account] (by default a [FakeAccountRepository]
/// without the tombstone), and [overrides] on top of them. Lets
/// the frames settle unless [settle] is false (a progress ring never
/// settles), then only pumps two frames. Returns the router.
Future<GoRouter> pumpShell(
  WidgetTester tester, {
  String location = '/book',
  Size size = compactSize,
  Locale locale = fallbackLocale,
  double textScale = 1,
  bool highContrast = false,
  Brightness brightness = Brightness.light,
  FlexScheme colorTheme = defaultColorScheme,
  MemoryPendingChangesRepository? pendingChanges,
  FakeLocalDataRepository? localData,
  HouseholdRepository? households,
  HouseholdMembersRepository? members,
  FakeUserSettingsRepository? settings,
  TextSharer? sharer,
  Uri? inviteOrigin,
  bool withInviteOrigin = true,
  ConnectivityService? connectivity,
  HomeScreenHintService? homeScreenHint,
  LedgerBackend? ledger,
  CollapsedGroupsRepository? collapsedGroups,
  HouseholdSettingsRepository? householdSettings,
  FileSharer? fileSharer,
  FakeAuthService? auth,
  AccountRepository? account,
  List<Override> overrides = const [],
  AppClock? clock,
  bool settle = true,
}) async {
  final householdRepository = households ?? FakeHouseholdRepository.owner();
  setUpTestView(
    tester,
    size: size,
    textScale: textScale,
    highContrast: highContrast,
    brightness: brightness,
    locales: [locale],
  );
  final rootNavigatorKey = GlobalKey<NavigatorState>();
  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: location,
    routes: [
      ...appRoutes(rootNavigatorKey),
      GoRoute(
        path: testEditPath,
        builder: (_, _) => const FullScreenPage(
          title: testEditTitle,
          child: SizedBox.expand(),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authServiceProvider.overrideWithValue(
          auth ?? FakeAuthService.signedIn(),
        ),
        userSettingsRepositoryProvider.overrideWithValue(
          settings ?? FakeUserSettingsRepository(),
        ),
        localDataRepositoryProvider.overrideWithValue(
          localData ?? FakeLocalDataRepository(),
        ),
        pendingChangesRepositoryProvider.overrideWithValue(
          pendingChanges ?? MemoryPendingChangesRepository(),
        ),
        pageReloaderProvider.overrideWithValue(FakePageReloader().call),
        householdRepositoryProvider.overrideWithValue(householdRepository),
        householdSettingsRepositoryProvider.overrideWithValue(
          householdSettings ??
              FakeHouseholdSettingsRepository(
                householdRepository is FakeHouseholdRepository
                    ? householdRepository
                    : null,
              ),
        ),
        appClockProvider.overrideWithValue(clock ?? testClock),
        membersRepositoryProvider.overrideWithValue(
          members ?? FakeMembersRepository(),
        ),
        accountRepositoryProvider.overrideWithValue(
          account ?? FakeAccountRepository(),
        ),
        textSharerProvider.overrideWithValue(sharer ?? FakeTextSharer().call),
        fileSharerProvider.overrideWithValue(fileSharer ?? FakeFileSharer()),
        inviteLinkOriginProvider.overrideWithValue(
          withInviteOrigin ? inviteOrigin ?? testInviteOrigin : null,
        ),
        if (connectivity != null)
          connectivityServiceProvider.overrideWithValue(connectivity),
        if (homeScreenHint != null)
          homeScreenHintServiceProvider.overrideWithValue(homeScreenHint),
        if (ledger != null) ledgerBackendProvider.overrideWithValue(ledger),
        if (collapsedGroups != null)
          collapsedGroupsRepositoryProvider.overrideWithValue(collapsedGroups),
        ...overrides,
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: buildAppTheme(Brightness.light, colorTheme: colorTheme),
        darkTheme: buildAppTheme(Brightness.dark, colorTheme: colorTheme),
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        debugShowCheckedModeBanner: false,
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump();
  }
  return router;
}

/// The current path of [router].
String currentPath(GoRouter router) => router.state.uri.path;

/// Changes the logical size of the test view and lets the frame settle.
Future<void> resizeView(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  await tester.pumpAndSettle();
}
