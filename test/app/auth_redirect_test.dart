import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/auth/auth_user.dart';

const AuthUser _user = AuthUser(uid: 'u1');

String? _redirect(AsyncValue<AuthUser?> auth, String location) =>
    authRedirect(auth: auth, location: Uri.parse(location));

void main() {
  group('while the sign-in state loads', () {
    const loading = AsyncLoading<AuthUser?>();

    test('the splash screen stays', () {
      expect(_redirect(loading, '/'), isNull);
      expect(_redirect(loading, '/?from=/reports'), isNull);
    });

    test('a deep link goes to the splash screen and is kept in from', () {
      final target = _redirect(loading, '/reports');
      final uri = Uri.parse(target!);
      expect(uri.path, AppRoutes.splash);
      expect(uri.queryParameters[AppRoutes.fromParameter], '/reports');
    });

    test('the query of the deep link is kept too', () {
      final target = _redirect(loading, '/book?month=2026-11');
      expect(
        Uri.parse(target!).queryParameters[AppRoutes.fromParameter],
        '/book?month=2026-11',
      );
    });
  });

  group('signed out', () {
    const signedOut = AsyncData<AuthUser?>(null);

    test('every app screen goes to S1', () {
      for (final location in ['/', '/home', '/reports', '/?from=/reports']) {
        expect(
          _redirect(signedOut, location),
          AppRoutes.signIn,
          reason: location,
        );
      }
    });

    test('the sign-in screens stay', () {
      for (final location in [
        AppRoutes.signIn,
        AppRoutes.signInEmail,
        AppRoutes.signInCreate,
        AppRoutes.signInReset,
      ]) {
        expect(_redirect(signedOut, location), isNull, reason: location);
      }
    });

    test('an unknown path goes to S1', () {
      expect(_redirect(signedOut, '/abc'), AppRoutes.signIn);
    });

    test('a path that only starts like the sign-in path goes to S1', () {
      expect(_redirect(signedOut, '/sign-inx'), AppRoutes.signIn);
    });

    test('a failed state stream counts as signed out', () {
      final failed = AsyncError<AuthUser?>(StateError('x'), StackTrace.empty);
      expect(_redirect(failed, '/home'), AppRoutes.signIn);
    });
  });

  group('signed in', () {
    const signedIn = AsyncData<AuthUser?>(_user);

    test('the splash screen opens its from location', () {
      expect(_redirect(signedIn, '/?from=/reports'), '/reports');
      expect(
        _redirect(signedIn, '/?from=${Uri.encodeQueryComponent('/book?m=1')}'),
        '/book?m=1',
      );
    });

    test('the splash screen without a usable from opens Home', () {
      for (final from in [
        null,
        '',
        '//evil.example',
        'https://x',
        'reports',
        r'/\evil.example',
        '/',
        '/?from=/reports',
        '/sign-in',
        '/sign-in/email',
      ]) {
        final location = from == null
            ? '/'
            : '/?from=${Uri.encodeQueryComponent(from)}';
        expect(_redirect(signedIn, location), AppRoutes.home, reason: from);
      }
    });

    test('the sign-in screens go to Home', () {
      for (final location in [
        AppRoutes.signIn,
        AppRoutes.signInEmail,
        AppRoutes.signInCreate,
        AppRoutes.signInReset,
      ]) {
        expect(_redirect(signedIn, location), AppRoutes.home, reason: location);
      }
    });

    test('app screens stay', () {
      for (final location in ['/home', '/reports', '/household/funds']) {
        expect(_redirect(signedIn, location), isNull, reason: location);
      }
    });

    test('an unknown path is left to the router', () {
      expect(_redirect(signedIn, '/abc'), isNull);
    });
  });

  test('every target needs no further redirect', () {
    const states = <AsyncValue<AuthUser?>>[
      AsyncLoading(),
      AsyncData(null),
      AsyncData(_user),
    ];
    for (final auth in states) {
      for (final location in [
        '/',
        '/?from=/reports',
        '/home',
        '/reports',
        '/abc',
        AppRoutes.signIn,
        AppRoutes.signInEmail,
      ]) {
        final target = _redirect(auth, location);
        if (target == null) continue;
        expect(
          _redirect(auth, target),
          isNull,
          reason: '$auth: $location -> $target',
        );
      }
    }
  });
}
