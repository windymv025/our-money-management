import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/consent/consent.dart';

const AuthUser _user = AuthUser(uid: 'u1');

const ConsentState _consented = ConsentState(
  policy: PolicyInfo(),
  coreAccepted: true,
);

const AsyncValue<ConsentState?> _accepted = AsyncData(_consented);

String? _redirect(
  AsyncValue<AuthUser?> auth,
  String location, {
  AsyncValue<ConsentState?> consent = _accepted,
  bool? signingOut,
}) => signingOut == null
    ? authRedirect(auth: auth, consent: consent, location: Uri.parse(location))
    : authRedirect(
        auth: auth,
        consent: consent,
        location: Uri.parse(location),
        signingOut: signingOut,
      );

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

    test('the consent screen goes to S1', () {
      expect(_redirect(signedOut, AppRoutes.consent), AppRoutes.signIn);
      expect(
        _redirect(signedOut, AppRoutes.consent, consent: const AsyncData(null)),
        AppRoutes.signIn,
      );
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
        '/consent',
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

    test('the consent screen goes to Home once consent is given', () {
      expect(_redirect(signedIn, AppRoutes.consent), AppRoutes.home);
    });
  });

  group('signed in, consent', () {
    const signedIn = AsyncData<AuthUser?>(_user);

    test('while it loads, the splash screen keeps the location', () {
      for (final consent in <AsyncValue<ConsentState?>>[
        const AsyncLoading(),
        // Not read yet: the sign-in state changed just before.
        const AsyncData(null),
      ]) {
        final target = _redirect(signedIn, '/reports', consent: consent);
        final uri = Uri.parse(target!);
        expect(uri.path, AppRoutes.splash, reason: '$consent');
        expect(uri.queryParameters[AppRoutes.fromParameter], '/reports');
        expect(
          _redirect(signedIn, '/?from=/reports', consent: consent),
          isNull,
          reason: '$consent',
        );
      }
    });

    test('without consent, every screen goes to S2', () {
      const none = AsyncData<ConsentState?>(ConsentState(policy: PolicyInfo()));
      for (final location in [
        '/',
        '/?from=/reports',
        '/home',
        '/reports',
        '/abc',
        AppRoutes.signIn,
        AppRoutes.signInEmail,
      ]) {
        expect(
          _redirect(signedIn, location, consent: none),
          AppRoutes.consent,
          reason: location,
        );
      }
      expect(_redirect(signedIn, AppRoutes.consent, consent: none), isNull);
    });

    test('consent to older terms goes to S2', () {
      final old = AsyncData<ConsentState?>(
        consentStateOf([
          ConsentRecord(
            id: 'c1',
            purpose: ConsentPurpose.core,
            accepted: true,
            policyVersion: 1,
            serverTime: DateTime.utc(2026, 11, 29),
          ),
        ], const PolicyInfo(version: 2)),
      );
      expect(_redirect(signedIn, '/home', consent: old), AppRoutes.consent);
      expect(_redirect(signedIn, AppRoutes.consent, consent: old), isNull);
    });

    test('a failed consent stream counts as no consent', () {
      final failed = AsyncError<ConsentState?>(
        StateError('x'),
        StackTrace.empty,
      );
      expect(_redirect(signedIn, '/home', consent: failed), AppRoutes.consent);
      expect(_redirect(signedIn, '/', consent: failed), AppRoutes.consent);
      expect(_redirect(signedIn, AppRoutes.consent, consent: failed), isNull);
    });

    test('with consent, the splash screen opens from, or Home', () {
      expect(_redirect(signedIn, '/?from=/reports'), '/reports');
      expect(_redirect(signedIn, '/'), AppRoutes.home);
      expect(
        _redirect(
          signedIn,
          '/?from=${Uri.encodeQueryComponent(AppRoutes.consent)}',
        ),
        AppRoutes.home,
      );
    });
  });

  test('every target needs no further redirect', () {
    const states = <AsyncValue<AuthUser?>>[
      AsyncLoading(),
      AsyncData(null),
      AsyncData(_user),
    ];
    final consents = <AsyncValue<ConsentState?>>[
      const AsyncLoading(),
      const AsyncData(null),
      const AsyncData(ConsentState(policy: PolicyInfo())),
      _accepted,
      AsyncError(StateError('x'), StackTrace.empty),
    ];
    for (final auth in states) {
      for (final consent in consents) {
        for (final location in [
          '/',
          '/?from=/reports',
          '/home',
          '/reports',
          '/abc',
          AppRoutes.signIn,
          AppRoutes.signInEmail,
          AppRoutes.consent,
        ]) {
          final target = _redirect(auth, location, consent: consent);
          if (target == null) continue;
          expect(
            _redirect(auth, target, consent: consent),
            isNull,
            reason: '$auth, $consent: $location -> $target',
          );
        }
      }
    }
  });

  group('while sign-out clears the device', () {
    const signedOut = AsyncData<AuthUser?>(null);
    const loading = AsyncLoading<AuthUser?>();
    final failed = AsyncError<AuthUser?>(StateError('x'), StackTrace.empty);
    final consentFailed = AsyncError<ConsentState?>(
      StateError('x'),
      StackTrace.empty,
    );

    test('the router stays, whatever the states', () {
      for (final location in ['/household/settings', '/home', '/']) {
        expect(
          _redirect(signedOut, location, signingOut: true),
          isNull,
          reason: 'signed out at $location',
        );
        expect(
          _redirect(loading, location, signingOut: true),
          isNull,
          reason: 'loading at $location',
        );
        expect(
          _redirect(failed, location, signingOut: true),
          isNull,
          reason: 'failed at $location',
        );
        expect(
          _redirect(
            const AsyncData(_user),
            location,
            consent: consentFailed,
            signingOut: true,
          ),
          isNull,
          reason: 'consent failed at $location',
        );
      }
    });

    test('signingOut false keeps the usual rules', () {
      expect(
        _redirect(signedOut, '/household/settings', signingOut: false),
        AppRoutes.signIn,
      );
      expect(
        _redirect(
          const AsyncData(_user),
          '/home',
          consent: consentFailed,
          signingOut: false,
        ),
        AppRoutes.consent,
      );
      expect(_redirect(signedOut, '/household/settings'), AppRoutes.signIn);
    });
  });
}
