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

const AsyncValue<String?> _inHousehold = AsyncData('h1');

String? _redirect(
  AsyncValue<AuthUser?> auth,
  String location, {
  AsyncValue<ConsentState?> consent = _accepted,
  AsyncValue<String?> household = _inHousehold,
  String? pending,
  String? pendingMcp,
  bool? signingOut,
  bool? canRecord = true,
  bool? isAdmin = false,
  bool adminEnabled = false,
}) => signingOut == null
    ? authRedirect(
        auth: auth,
        consent: consent,
        household: household,
        location: Uri.parse(location),
        pendingInviteCode: pending,
        pendingMcpRequest: pendingMcp,
        canRecord: canRecord,
        isAdmin: isAdmin,
        adminEnabled: adminEnabled,
      )
    : authRedirect(
        auth: auth,
        consent: consent,
        household: household,
        location: Uri.parse(location),
        pendingInviteCode: pending,
        pendingMcpRequest: pendingMcp,
        signingOut: signingOut,
        canRecord: canRecord,
        isAdmin: isAdmin,
        adminEnabled: adminEnabled,
      );

const String _code = 'ABCDEFGH23456789JKMNPQRSTVWX';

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
      for (final location in [
        '/',
        '/home',
        '/reports',
        '/?from=/reports',
        AppRoutes.createHousehold,
      ]) {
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
        '/create-household',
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
      for (final location in ['/home', '/reports', '/accounts/funds']) {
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

  group('signed in with consent, households', () {
    const signedIn = AsyncData<AuthUser?>(_user);
    const none = AsyncData<String?>(null);
    final failed = AsyncError<String?>(StateError('x'), StackTrace.empty);

    for (final (name, state) in [
      ('while they load', const AsyncLoading<String?>()),
      ('when they fail to load', failed),
    ]) {
      test('$name, the splash screen keeps the location', () {
        for (final location in [
          '/home',
          '/reports',
          '/accounts',
          AppRoutes.signIn,
          AppRoutes.consent,
        ]) {
          final target = _redirect(signedIn, location, household: state);
          final uri = Uri.parse(target!);
          expect(uri.path, AppRoutes.splash, reason: location);
          expect(
            uri.queryParameters[AppRoutes.fromParameter],
            location,
            reason: location,
          );
        }
        expect(
          _redirect(signedIn, '/?from=/reports', household: state),
          isNull,
        );
        expect(_redirect(signedIn, '/', household: state), isNull);
      });

      test('$name, S3 stays where it is', () {
        expect(
          _redirect(signedIn, AppRoutes.createHousehold, household: state),
          isNull,
        );
      });
    }

    test('without a household, every screen goes to S3', () {
      for (final location in [
        '/',
        '/?from=/reports',
        '/home',
        '/reports',
        '/accounts',
        '/abc',
        AppRoutes.signIn,
        AppRoutes.signInEmail,
        AppRoutes.consent,
      ]) {
        expect(
          _redirect(signedIn, location, household: none),
          AppRoutes.createHousehold,
          reason: location,
        );
      }
      expect(
        _redirect(signedIn, AppRoutes.createHousehold, household: none),
        isNull,
      );
    });

    test('a failed household stream never leads to S3', () {
      for (final location in ['/', '/home', '/reports', AppRoutes.consent]) {
        expect(
          _redirect(signedIn, location, household: failed),
          isNot(AppRoutes.createHousehold),
          reason: location,
        );
      }
    });

    test('consent comes before the household', () {
      const noConsent = AsyncData<ConsentState?>(
        ConsentState(policy: PolicyInfo()),
      );
      expect(
        _redirect(
          signedIn,
          AppRoutes.createHousehold,
          consent: noConsent,
          household: none,
        ),
        AppRoutes.consent,
      );
      expect(
        _redirect(
          signedIn,
          AppRoutes.createHousehold,
          consent: const AsyncLoading(),
          household: none,
        ),
        startsWith(AppRoutes.splash),
      );
    });

    test('with a household, S3 stays (opened from S9 to create another '
        'household)', () {
      expect(_redirect(signedIn, AppRoutes.createHousehold), isNull);
    });

    test('with a household, the sign-in and consent screens still go to '
        'Home', () {
      expect(_redirect(signedIn, AppRoutes.signIn), AppRoutes.home);
      expect(_redirect(signedIn, AppRoutes.signInEmail), AppRoutes.home);
      expect(_redirect(signedIn, AppRoutes.consent), AppRoutes.home);
    });

    test('with a household, the splash screen opens from, never S3', () {
      expect(_redirect(signedIn, '/?from=/reports'), '/reports');
      expect(
        _redirect(
          signedIn,
          '/?from=${Uri.encodeQueryComponent(AppRoutes.createHousehold)}',
        ),
        AppRoutes.home,
      );
    });

    test('with a household, app screens stay', () {
      for (final location in ['/home', '/reports', '/accounts/funds']) {
        expect(_redirect(signedIn, location), isNull, reason: location);
      }
    });
  });

  group('invite links (S4)', () {
    const signedIn = AsyncData<AuthUser?>(_user);
    const signedOut = AsyncData<AuthUser?>(null);
    const none = AsyncData<String?>(null);
    final failed = AsyncError<String?>(StateError('x'), StackTrace.empty);
    final householdStates = <AsyncValue<String?>>[
      const AsyncLoading(),
      none,
      _inHousehold,
      failed,
    ];

    test('joinCodeOf reads the code of /join/<code> only', () {
      expect(joinCodeOf(Uri.parse('/join/$_code')), _code);
      expect(joinCodeOf(Uri.parse('/join/a%20b')), 'a b');
      expect(joinCodeOf(Uri.parse('/join/$_code?x=1')), _code);
      for (final location in [
        '/join',
        '/join/',
        '/join/$_code/x',
        '/joins/$_code',
        '/x/join/$_code',
        '/home',
        '/',
      ]) {
        expect(joinCodeOf(Uri.parse(location)), isNull, reason: location);
      }
    });

    test('joinCodeOf keeps at most 64 characters', () {
      final long = 'A' * 100;
      expect(joinCodeOf(Uri.parse('/join/$long')), 'A' * joinCodeMaxLength);
    });

    test('joinWith encodes the code', () {
      expect(AppRoutes.joinWith(_code), '/join/$_code');
      expect(AppRoutes.joinWith('a/b c'), '/join/a%2Fb%20c');
    });

    test('signed out, an invite link goes to S1', () {
      expect(_redirect(signedOut, '/join/$_code'), AppRoutes.signIn);
      expect(
        _redirect(signedOut, '/join/$_code', pending: _code),
        AppRoutes.signIn,
      );
      expect(_redirect(signedOut, AppRoutes.join), AppRoutes.signIn);
      expect(_redirect(signedOut, AppRoutes.signIn, pending: _code), isNull);
    });

    test('while the sign-in state loads, the splash screen keeps the link', () {
      final target = _redirect(const AsyncLoading(), '/join/$_code');
      final uri = Uri.parse(target!);
      expect(uri.path, AppRoutes.splash);
      expect(uri.queryParameters[AppRoutes.fromParameter], '/join/$_code');
    });

    test('signed in without consent, S2 comes first', () {
      const noConsent = AsyncData<ConsentState?>(
        ConsentState(policy: PolicyInfo()),
      );
      expect(
        _redirect(signedIn, '/join/$_code', consent: noConsent),
        AppRoutes.consent,
      );
      expect(
        _redirect(
          signedIn,
          AppRoutes.consent,
          consent: noConsent,
          pending: _code,
        ),
        isNull,
      );
      expect(
        _redirect(
          signedIn,
          '/join/$_code',
          consent: const AsyncLoading(),
          pending: _code,
        ),
        startsWith(AppRoutes.splash),
      );
    });

    test('signed in with consent, S4 stays whatever the households', () {
      for (final household in householdStates) {
        for (final location in [AppRoutes.join, '/join/$_code', '/join/x']) {
          expect(
            _redirect(signedIn, location, household: household),
            isNull,
            reason: '$household at $location',
          );
          expect(
            _redirect(signedIn, location, household: household, pending: _code),
            isNull,
            reason: '$household at $location with a pending code',
          );
        }
      }
    });

    test('with a pending code, every other screen goes to S4 with it, '
        'whatever the households', () {
      for (final household in householdStates) {
        for (final location in [
          '/',
          '/?from=/join/$_code',
          '/?from=/reports',
          '/home',
          '/reports',
          AppRoutes.signIn,
          AppRoutes.signInEmail,
          AppRoutes.consent,
          AppRoutes.createHousehold,
        ]) {
          expect(
            _redirect(signedIn, location, household: household, pending: _code),
            '/join/$_code',
            reason: '$household at $location',
          );
        }
      }
    });

    test('on S3 with a pending code: S4', () {
      expect(
        _redirect(
          signedIn,
          AppRoutes.createHousehold,
          household: none,
          pending: _code,
        ),
        '/join/$_code',
      );
    });

    test('without a pending code, the usual rules', () {
      expect(_redirect(signedIn, '/home'), isNull);
      expect(
        _redirect(signedIn, '/home', household: none),
        AppRoutes.createHousehold,
      );
    });

    test('the splash screen opens S4 kept in from, whatever the '
        'households', () {
      for (final household in householdStates) {
        expect(
          _redirect(signedIn, '/?from=/join/$_code', household: household),
          '/join/$_code',
          reason: '$household',
        );
        expect(
          _redirect(signedIn, '/?from=/join', household: household),
          AppRoutes.join,
          reason: '$household',
        );
      }
    });

    test('while sign-out clears the device, the router stays', () {
      expect(
        _redirect(signedIn, '/home', pending: _code, signingOut: true),
        isNull,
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
    final households = <AsyncValue<String?>>[
      const AsyncLoading(),
      const AsyncData(null),
      _inHousehold,
      AsyncError(StateError('x'), StackTrace.empty),
    ];
    for (final auth in states) {
      for (final consent in consents) {
        for (final household in households) {
          for (final location in [
            '/',
            '/?from=/reports',
            '/home',
            '/reports',
            '/abc',
            AppRoutes.signIn,
            AppRoutes.signInEmail,
            AppRoutes.consent,
            AppRoutes.createHousehold,
            AppRoutes.join,
            '/join/$_code',
          ]) {
            for (final pending in [null, _code]) {
              final target = _redirect(
                auth,
                location,
                consent: consent,
                household: household,
                pending: pending,
              );
              if (target == null) continue;
              expect(
                _redirect(
                  auth,
                  target,
                  consent: consent,
                  household: household,
                  pending: pending,
                ),
                isNull,
                reason:
                    '$auth, $consent, $household, $pending: '
                    '$location -> $target',
              );
            }
          }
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

  group('S8, the public account deletion page (Story 5.5)', () {
    const signedOut = AsyncData<AuthUser?>(null);
    const loading = AsyncLoading<AuthUser?>();
    const signedIn = AsyncData<AuthUser?>(_user);
    final failed = AsyncError<AuthUser?>(StateError('x'), StackTrace.empty);
    const consentLoading = AsyncLoading<ConsentState?>();
    final consentFailed = AsyncError<ConsentState?>(
      StateError('x'),
      StackTrace.empty,
    );
    const noConsent = AsyncData<ConsentState?>(
      ConsentState(policy: PolicyInfo()),
    );
    const householdsLoading = AsyncLoading<String?>();
    const noHousehold = AsyncData<String?>(null);

    test('isDeleteAccountPath: the page and below it only', () {
      expect(isDeleteAccountPath(AppRoutes.deleteAccount), isTrue);
      expect(isDeleteAccountPath(AppRoutes.deleteAccountDone), isTrue);
      expect(isDeleteAccountPath('/delete-accounts'), isFalse);
      expect(isDeleteAccountPath('/home'), isFalse);
      expect(isDeleteAccountPath('/'), isFalse);
    });

    test('stays on S8 whatever the states', () {
      for (final location in [
        AppRoutes.deleteAccount,
        AppRoutes.deleteAccountDone,
      ]) {
        for (final (name, auth) in [
          ('loading', loading),
          ('signed out', signedOut),
          ('failed', failed),
          ('signed in', signedIn),
        ]) {
          expect(_redirect(auth, location), isNull, reason: '$name $location');
          expect(
            _redirect(auth, location, pending: _code),
            isNull,
            reason: '$name $location with an invite',
          );
          expect(
            _redirect(auth, location, signingOut: true),
            isNull,
            reason: '$name $location while signing out',
          );
        }
        for (final (name, consent) in [
          ('consent loading', consentLoading),
          ('consent failed', consentFailed),
          ('no consent', noConsent),
        ]) {
          expect(
            _redirect(signedIn, location, consent: consent),
            isNull,
            reason: '$name $location',
          );
        }
        expect(
          _redirect(signedIn, location, household: householdsLoading),
          isNull,
          reason: 'households loading $location',
        );
        expect(
          _redirect(signedIn, location, household: noHousehold),
          isNull,
          reason: 'no household $location',
        );
      }
    });
  });

  group('the record form and the role (Story 12.2)', () {
    const signedIn = AsyncData<AuthUser?>(_user);
    const form = '/transaction/new/expense?source=reminder';

    test('a user who may record stays on S11', () {
      expect(_redirect(signedIn, form), isNull);
      expect(_redirect(signedIn, '/transaction/new/income'), isNull);
    });

    test('a viewer or locked Recorder goes Home', () {
      for (final location in [
        form,
        '/transaction/new/transfer',
        '/transaction/new/expense?template=t1',
      ]) {
        expect(
          _redirect(signedIn, location, canRecord: false),
          AppRoutes.home,
          reason: location,
        );
      }
    });

    test('the other routes are open to a viewer', () {
      expect(_redirect(signedIn, '/home', canRecord: false), isNull);
      expect(
        _redirect(signedIn, '/transaction/edit/abc', canRecord: false),
        isNull,
      );
    });

    test('an unknown role waits on the splash screen, keeping the form', () {
      final target = _redirect(signedIn, form, canRecord: null);
      final uri = Uri.parse(target!);
      expect(uri.path, AppRoutes.splash);
      expect(uri.queryParameters[AppRoutes.fromParameter], form);
      // On the splash screen with that `from`, it stays: no redirect loop.
      expect(_redirect(signedIn, target, canRecord: null), isNull);
    });

    test('from the splash screen the known role opens or refuses the form', () {
      final splash = '/?from=${Uri.encodeQueryComponent(form)}';
      expect(_redirect(signedIn, splash), form);
      expect(_redirect(signedIn, splash, canRecord: false), form);
      expect(_redirect(signedIn, form, canRecord: false), AppRoutes.home);
    });

    test('sign-in, consent and household gates come first', () {
      expect(
        _redirect(const AsyncData<AuthUser?>(null), form),
        AppRoutes.signIn,
      );
      expect(
        _redirect(signedIn, form, consent: const AsyncData(null)),
        isNotNull,
      );
      expect(
        Uri.parse(
          _redirect(
            signedIn,
            form,
            canRecord: false,
            consent: const AsyncLoading(),
          )!,
        ).path,
        AppRoutes.splash,
      );
      expect(
        _redirect(signedIn, form, household: const AsyncData(null)),
        AppRoutes.createHousehold,
      );
    });
  });

  group('S43, the OAuth consent page', () {
    const link = '/connect-ai?request=r1';
    const signedIn = AsyncData<AuthUser?>(_user);
    const signedOut = AsyncData<AuthUser?>(null);
    const declined = AsyncData<ConsentState?>(
      ConsentState(policy: PolicyInfo()),
    );

    test('signed in with consent: it stays, whatever the households', () {
      for (final household in [_inHousehold, const AsyncData<String?>(null)]) {
        expect(_redirect(signedIn, link, household: household), isNull);
      }
    });

    test('signed out: S1', () {
      expect(_redirect(signedOut, link, pendingMcp: 'r1'), AppRoutes.signIn);
    });

    test('with a pending request, other screens go to S43 with it', () {
      for (final location in ['/home', '/', '/consent', AppRoutes.signIn]) {
        expect(
          _redirect(signedIn, location, pendingMcp: 'r1'),
          link,
          reason: location,
        );
      }
    });

    test('a pending request still needs consent first', () {
      expect(
        _redirect(signedIn, '/home', pendingMcp: 'r1', consent: declined),
        AppRoutes.consent,
      );
    });

    test('mcpRequestOf reads only a sensible S43 link', () {
      expect(mcpRequestOf(Uri.parse(link)), 'r1');
      expect(mcpRequestOf(Uri.parse('/connect-ai')), isNull);
      expect(mcpRequestOf(Uri.parse('/connect-ai?request=')), isNull);
      expect(mcpRequestOf(Uri.parse('/home?request=r1')), isNull);
      expect(
        mcpRequestOf(Uri.parse('/connect-ai?request=${'a' * 129}')),
        isNull,
      );
    });

    test('mcpAuthorizeWith encodes the request', () {
      expect(
        AppRoutes.mcpAuthorizeWith('a b&c'),
        '/connect-ai?request=a+b%26c',
      );
    });
  });

  group('the admin console (Story 18.3)', () {
    const signedIn = AsyncData<AuthUser?>(_user);
    const paths = [
      AppRoutes.admin,
      AppRoutes.adminUsers,
      AppRoutes.adminPromo,
      AppRoutes.adminFraud,
    ];

    test('opens on the web with the claim', () {
      for (final path in paths) {
        expect(
          _redirect(signedIn, path, isAdmin: true, adminEnabled: true),
          isNull,
          reason: path,
        );
      }
    });

    test('without the claim it goes Home', () {
      for (final path in paths) {
        expect(
          _redirect(signedIn, path, adminEnabled: true),
          AppRoutes.home,
          reason: path,
        );
      }
    });

    test('on Android it goes Home, claim or not', () {
      expect(
        _redirect(signedIn, AppRoutes.admin, isAdmin: true),
        AppRoutes.home,
      );
    });

    test('while the claim is not known the splash screen waits', () {
      final target = _redirect(
        signedIn,
        AppRoutes.admin,
        isAdmin: null,
        adminEnabled: true,
      );
      expect(Uri.parse(target!).path, AppRoutes.splash);
      expect(
        Uri.parse(target).queryParameters[AppRoutes.fromParameter],
        AppRoutes.admin,
      );
      // The splash screen stays until the claim is known, then opens admin.
      expect(
        _redirect(signedIn, target, isAdmin: null, adminEnabled: true),
        isNull,
      );
      expect(
        _redirect(signedIn, target, isAdmin: true, adminEnabled: true),
        AppRoutes.admin,
      );
    });

    test('a path that only starts like /admin is not the console', () {
      expect(isAdminPath('/administrator'), isFalse);
      expect(isAdminPath('/admin/users'), isTrue);
      expect(_redirect(signedIn, '/administrator', adminEnabled: true), isNull);
    });

    test('signed out it goes to sign-in first', () {
      expect(
        _redirect(
          const AsyncData<AuthUser?>(null),
          AppRoutes.admin,
          isAdmin: true,
          adminEnabled: true,
        ),
        AppRoutes.signIn,
      );
    });
  });
}
