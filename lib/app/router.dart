import 'package:flutter/widgets.dart' show BuildContext;
import 'package:go_router/go_router.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_shell.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'router.g.dart';

/// Route paths of the app.
abstract final class AppRoutes {
  /// The splash screen. Kept for Story 1.5, which shows it while the
  /// sign-in state loads.
  static const String splash = '/';

  /// Home, where the app opens.
  static final String home = AppDestination.home.path;

  /// The book.
  static final String book = AppDestination.book.path;

  /// Reports.
  static final String reports = AppDestination.reports.path;

  /// The household hub.
  static final String household = AppDestination.household.path;

  /// Money accounts, under the household.
  static final String moneyAccounts = AppDestination.moneyAccounts.path;

  /// Funds, under the household.
  static final String funds = AppDestination.funds.path;

  /// Categories, under the household.
  static final String categories = AppDestination.categories.path;

  /// Household and members, under the household.
  static final String householdMembers = AppDestination.householdMembers.path;

  /// Settings, under the household.
  static final String settings = AppDestination.settings.path;
}

/// The app's routes: the splash screen and the navigation shell with one
/// branch per bottom-bar tab (Trang chủ, Sổ, Báo cáo, Hộ); the other
/// destinations are child routes of Hộ.
///
/// Builds new routes on every call (each shell route owns global keys), so
/// tests can build their own [GoRouter] with extra routes.
List<RouteBase> appRoutes() => [
  GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
  StatefulShellRoute.indexedStack(
    builder: (_, _, navigationShell) =>
        AppShell(navigationShell: navigationShell),
    branches: [
      for (final tab in AppDestination.bottomTabs)
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: tab.path,
              builder: (_, _) => DestinationPage(destination: tab),
              routes: [
                for (final child in AppDestination.values)
                  if (!child.isTabRoot && child.tab == tab)
                    GoRoute(
                      path: child.childSegment,
                      builder: (_, _) => DestinationPage(destination: child),
                    ),
              ],
            ),
          ],
        ),
    ],
  ),
];

/// Sends an unknown location (a stale or mistyped web link) to
/// [AppRoutes.home] instead of go_router's untranslated error page.
void goHomeOnUnknownRoute(BuildContext _, GoRouterState _, GoRouter router) =>
    router.go(AppRoutes.home);

/// The app's single [GoRouter]. It opens on [AppRoutes.home] (a deep link,
/// such as `/reports` on the web, opens its own route instead).
@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  final router = GoRouter(
    initialLocation: AppRoutes.home,
    routes: appRoutes(),
    onException: goHomeOnUnknownRoute,
  );
  ref.onDispose(router.dispose);
  return router;
}
