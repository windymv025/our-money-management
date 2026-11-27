import 'package:go_router/go_router.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'router.g.dart';

/// Route paths of the app.
abstract final class AppRoutes {
  /// The splash screen, shown while the app starts.
  static const String splash = '/';
}

/// The app's single [GoRouter].
@Riverpod(keepAlive: true)
GoRouter router(Ref ref) {
  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}
