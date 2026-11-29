import 'package:flutter/foundation.dart' show Listenable, ValueNotifier;
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:go_router/go_router.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/presentation/auth/create_account_screen.dart';
import 'package:our_money/presentation/auth/email_sign_in_screen.dart';
import 'package:our_money/presentation/auth/reset_password_screen.dart';
import 'package:our_money/presentation/auth/sign_in_screen.dart';
import 'package:our_money/presentation/auth/sign_out_controller.dart';
import 'package:our_money/presentation/consent/consent_screen.dart';
import 'package:our_money/presentation/home_screen_hint/home_screen_hint_gate.dart';
import 'package:our_money/presentation/settings/settings_screen.dart';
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

  /// S2: consent to the processing of personal data, after sign-in and
  /// whenever the terms change.
  static const String consent = '/consent';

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

/// The app's routes: the splash screen, the sign-in screens, the consent
/// screen, and the navigation shell with one branch per bottom-bar tab
/// (Trang chủ, Sổ, Báo cáo, Hộ); the other destinations are child routes of
/// Hộ. Settings (S34) has its screen; the other destinations show their
/// empty state until their feature exists. The shell opens S5 once, in a
/// Safari tab on an iPhone ([HomeScreenHintGate]).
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
  GoRoute(path: AppRoutes.consent, builder: (_, _) => const ConsentScreen()),
  StatefulShellRoute.indexedStack(
    builder: (_, _, navigationShell) =>
        HomeScreenHintGate(child: AppShell(navigationShell: navigationShell)),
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
                      builder: (_, _) => child == AppDestination.settings
                          ? const SettingsScreen()
                          : DestinationPage(destination: child),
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

/// Where the router goes for the sign-in state [auth] and the consent state
/// [consent] at [location], or `null` to stay.
///
/// - While [signingOut] (sign-out is clearing the device): stay, whatever the
///   states, so nobody reaches S1 and signs in again before the cache is
///   cleared.
/// - Sign-in state loading: the splash screen, keeping [location] in its
///   `from` parameter.
/// - Signed out, or the state failed: S1 (or the sign-in screen already
///   open); the consent screen too goes to S1.
/// - Signed in, consent state loading (or not read yet): the splash screen,
///   keeping [location] in `from`.
/// - Signed in without core consent for the current terms ([requireConsent]
///   fails), or the consent state failed: S2, whatever was asked for.
/// - Signed in with consent: away from the splash screen to its `from`
///   location when it is a path of this app, otherwise Home; away from the
///   sign-in and consent screens to Home.
///
/// Idempotent: the location it returns needs no further redirect, so
/// redirects never loop.
String? authRedirect({
  required AsyncValue<AuthUser?> auth,
  required AsyncValue<ConsentState?> consent,
  required Uri location,
  bool signingOut = false,
}) {
  if (signingOut) return null;
  final path = location.path;
  final onSplash = path == AppRoutes.splash;
  final onSignIn = _isSignInPath(path);
  final onConsent = path == AppRoutes.consent;
  if (!auth.hasValue && !auth.hasError) return _toSplash(location);
  // A failed state stream counts as signed out.
  final user = auth.hasValue ? auth.value : null;
  if (user == null) return onSignIn ? null : AppRoutes.signIn;
  // A failed consent stream counts as no consent.
  if (!consent.hasError &&
      (consent.isLoading || !consent.hasValue || consent.value == null)) {
    return _toSplash(location);
  }
  final state = consent.hasError ? null : consent.value;
  if (requireConsent(state).isErr) return onConsent ? null : AppRoutes.consent;
  if (onSplash) {
    return _safeFrom(location.queryParameters[AppRoutes.fromParameter]) ??
        AppRoutes.home;
  }
  if (onSignIn || onConsent) return AppRoutes.home;
  return null;
}

/// The splash screen keeping [location] in its `from` parameter, or `null`
/// when [location] is the splash screen already.
String? _toSplash(Uri location) {
  if (location.path == AppRoutes.splash) return null;
  return Uri(
    path: AppRoutes.splash,
    queryParameters: {AppRoutes.fromParameter: location.toString()},
  ).toString();
}

bool _isSignInPath(String path) =>
    path == AppRoutes.signIn || path.startsWith('${AppRoutes.signIn}/');

/// [from] when it is a path inside the app (one leading `/`, no scheme or
/// host) other than the splash, sign-in or consent screens; otherwise
/// `null`.
String? _safeFrom(String? from) {
  if (from == null || !from.startsWith('/') || from.startsWith('//')) {
    return null;
  }
  // Some browsers read `/\host` as `//host`.
  if (from.contains(r'\')) return null;
  final uri = Uri.tryParse(from);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  if (uri.path == AppRoutes.splash ||
      uri.path == AppRoutes.consent ||
      _isSignInPath(uri.path)) {
    return null;
  }
  return from;
}

/// Sends an unknown location (a stale or mistyped web link) to
/// [AppRoutes.home] instead of go_router's untranslated error page.
void goHomeOnUnknownRoute(BuildContext _, GoRouterState _, GoRouter router) =>
    router.go(AppRoutes.home);

/// The app's single [GoRouter]. It opens on [AppRoutes.home] (a deep link,
/// such as `/reports` on the web, opens its own route instead), and
/// [authRedirect] sends it to the splash, sign-in or consent screen as the
/// sign-in and consent states require.
///
/// Both states and the sign-out phase are listened to, not watched, so the
/// router is built once and only re-runs its redirect when one of them
/// changes. While sign-out clears the device ([SignOutPhase.signingOut]),
/// the router stays where it is.
@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  final auth = ValueNotifier<AsyncValue<AuthUser?>>(const AsyncLoading());
  final consent = ValueNotifier<AsyncValue<ConsentState?>>(
    const AsyncLoading(),
  );
  final signingOut = ValueNotifier<bool>(false);
  ref
    ..listen(
      authStateProvider,
      (_, next) => auth.value = next,
      fireImmediately: true,
    )
    ..listen(
      consentStateProvider,
      (_, next) => consent.value = next,
      fireImmediately: true,
    )
    ..listen(
      signOutControllerProvider,
      (_, next) => signingOut.value = next == SignOutPhase.signingOut,
      fireImmediately: true,
    );
  final router = GoRouter(
    initialLocation: AppRoutes.home,
    routes: appRoutes(),
    onException: goHomeOnUnknownRoute,
    refreshListenable: Listenable.merge([auth, consent, signingOut]),
    redirect: (_, state) => authRedirect(
      auth: auth.value,
      consent: consent.value,
      location: state.uri,
      signingOut: signingOut.value,
    ),
  );
  ref.onDispose(() {
    router.dispose();
    auth.dispose();
    consent.dispose();
    signingOut.dispose();
  });
  return router;
}
