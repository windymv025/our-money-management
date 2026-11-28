import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:go_router/go_router.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/presentation/auth/create_account_screen.dart';
import 'package:our_money/presentation/auth/email_sign_in_screen.dart';
import 'package:our_money/presentation/auth/reset_password_screen.dart';
import 'package:our_money/presentation/auth/sign_in_screen.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_shell.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'router.g.dart';

/// Route paths of the app.
abstract final class AppRoutes {
  /// The splash screen, shown while the sign-in state loads. Its `from`
  /// query parameter keeps the location that was asked for.
  static const String splash = '/';

  /// Query parameter of [splash] holding the location to open once the
  /// sign-in state is known.
  static const String fromParameter = 'from';

  /// S1: sign in with Google or email, or create an account.
  static const String signIn = '/sign-in';

  /// Sign in with email and password.
  static const String signInEmail = '$signIn/$signInEmailSegment';

  /// Create an account with email and password.
  static const String signInCreate = '$signIn/$signInCreateSegment';

  /// Send a password reset link.
  static const String signInReset = '$signIn/$signInResetSegment';

  /// Path segment of [signInEmail] under [signIn].
  static const String signInEmailSegment = 'email';

  /// Path segment of [signInCreate] under [signIn].
  static const String signInCreateSegment = 'create';

  /// Path segment of [signInReset] under [signIn].
  static const String signInResetSegment = 'reset';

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

/// The app's routes: the splash screen, the sign-in screens, and the
/// navigation shell with one branch per bottom-bar tab (Trang chủ, Sổ, Báo
/// cáo, Hộ); the other destinations are child routes of Hộ.
///
/// The email screens take an email to fill in as the route's `extra`, never
/// in the URL.
///
/// Builds new routes on every call (each shell route owns global keys), so
/// tests can build their own [GoRouter] with extra routes.
List<RouteBase> appRoutes() => [
  GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
  GoRoute(
    path: AppRoutes.signIn,
    builder: (_, _) => const SignInScreen(),
    routes: [
      GoRoute(
        path: AppRoutes.signInEmailSegment,
        builder: (_, state) =>
            EmailSignInScreen(initialEmail: _emailExtra(state)),
      ),
      GoRoute(
        path: AppRoutes.signInCreateSegment,
        builder: (_, state) =>
            CreateAccountScreen(initialEmail: _emailExtra(state)),
      ),
      GoRoute(
        path: AppRoutes.signInResetSegment,
        builder: (_, state) =>
            ResetPasswordScreen(initialEmail: _emailExtra(state)),
      ),
    ],
  ),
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

String? _emailExtra(GoRouterState state) => switch (state.extra) {
  final String email => email,
  _ => null,
};

/// Where the router goes for the sign-in state [auth] at [location], or
/// `null` to stay.
///
/// - Loading: the splash screen, keeping [location] in its `from` parameter.
/// - Signed out, or the state failed: S1 (or the sign-in screen already
///   open).
/// - Signed in: away from the splash screen to its `from` location when it
///   is a path of this app, otherwise Home; away from the sign-in screens to
///   Home.
///
/// Idempotent: the location it returns needs no further redirect, so
/// redirects never loop.
String? authRedirect({
  required AsyncValue<AuthUser?> auth,
  required Uri location,
}) {
  final path = location.path;
  final onSplash = path == AppRoutes.splash;
  final onSignIn = _isSignInPath(path);
  if (!auth.hasValue && !auth.hasError) {
    if (onSplash) return null;
    return Uri(
      path: AppRoutes.splash,
      queryParameters: {AppRoutes.fromParameter: location.toString()},
    ).toString();
  }
  // A failed state stream counts as signed out.
  final user = auth.hasValue ? auth.value : null;
  if (user == null) return onSignIn ? null : AppRoutes.signIn;
  if (onSplash) {
    return _safeFrom(location.queryParameters[AppRoutes.fromParameter]) ??
        AppRoutes.home;
  }
  if (onSignIn) return AppRoutes.home;
  return null;
}

bool _isSignInPath(String path) =>
    path == AppRoutes.signIn || path.startsWith('${AppRoutes.signIn}/');

/// [from] when it is a path inside the app (one leading `/`, no scheme or
/// host) other than the splash or sign-in screens; otherwise `null`.
String? _safeFrom(String? from) {
  if (from == null || !from.startsWith('/') || from.startsWith('//')) {
    return null;
  }
  // Some browsers read `/\host` as `//host`.
  if (from.contains(r'\')) return null;
  final uri = Uri.tryParse(from);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  if (uri.path == AppRoutes.splash || _isSignInPath(uri.path)) return null;
  return from;
}

/// Sends an unknown location (a stale or mistyped web link) to
/// [AppRoutes.home] instead of go_router's untranslated error page.
void goHomeOnUnknownRoute(BuildContext _, GoRouterState _, GoRouter router) =>
    router.go(AppRoutes.home);

/// The app's single [GoRouter]. It opens on [AppRoutes.home] (a deep link,
/// such as `/reports` on the web, opens its own route instead), and
/// [authRedirect] sends it to the splash or sign-in screen as the sign-in
/// state requires.
///
/// The sign-in state is listened to, not watched, so the router is built
/// once and only re-runs its redirect when the state changes.
@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  final auth = ValueNotifier<AsyncValue<AuthUser?>>(const AsyncLoading());
  ref.listen(
    authStateProvider,
    (_, next) => auth.value = next,
    fireImmediately: true,
  );
  final router = GoRouter(
    initialLocation: AppRoutes.home,
    routes: appRoutes(),
    onException: goHomeOnUnknownRoute,
    refreshListenable: auth,
    redirect: (_, state) => authRedirect(auth: auth.value, location: state.uri),
  );
  ref.onDispose(() {
    router.dispose();
    auth.dispose();
  });
  return router;
}
