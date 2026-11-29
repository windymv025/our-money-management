import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/services/impl/firebase/firebase_auth_service.dart';

import '../../support/fake_error_reporter.dart';

class _FakeUser extends Fake implements User {
  new({this.failVerification = false, this.calls});

  final bool failVerification;
  int verificationsSent = 0;

  /// The call list of the auth fake, to check the order of calls.
  final List<String>? calls;

  @override
  String get uid => 'uid-1';

  @override
  String? get email => 'lan@example.com';

  @override
  String? get displayName => 'Lan';

  @override
  bool get emailVerified => false;

  @override
  Future<void> sendEmailVerification([ActionCodeSettings? settings]) async {
    calls?.add('sendEmailVerification');
    verificationsSent++;
    if (failVerification) {
      throw FirebaseAuthException(code: 'too-many-requests');
    }
  }
}

class _FakeCredential extends Fake implements UserCredential {
  new(this.user);

  @override
  final User? user;
}

/// Records which Firebase Auth methods were called, in order, and answers
/// with [user] or throws [error].
class _FakeFirebaseAuth extends Fake implements FirebaseAuth {
  final List<String> calls = [];
  final StreamController<User?> states = StreamController<User?>();
  User? user = _FakeUser();
  Exception? error;
  Persistence? persistence;
  String? lastLanguageCode;
  bool failLanguageCode = false;

  Future<UserCredential> _answer(String call) async {
    calls.add(call);
    final failure = error;
    if (failure != null) throw failure;
    return _FakeCredential(user);
  }

  @override
  Stream<User?> authStateChanges() => states.stream;

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    final failure = error;
    if (failure != null) throw failure;
  }

  @override
  Future<void> setLanguageCode(String? languageCode) async {
    calls.add('setLanguageCode');
    if (failLanguageCode) throw FirebaseAuthException(code: 'internal-error');
    lastLanguageCode = languageCode;
  }

  @override
  Future<void> setPersistence(Persistence persistence) async {
    calls.add('setPersistence');
    this.persistence = persistence;
  }

  @override
  Future<UserCredential> signInWithPopup(AuthProvider provider) {
    expect(provider, isA<GoogleAuthProvider>());
    return _answer('signInWithPopup');
  }

  @override
  Future<UserCredential> signInWithProvider(AuthProvider provider) {
    expect(provider, isA<GoogleAuthProvider>());
    return _answer('signInWithProvider');
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) => _answer('signInWithEmailAndPassword');

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) => _answer('createUserWithEmailAndPassword');

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) async {
    await _answer('sendPasswordResetEmail');
  }
}

class _FakeFirestore extends Fake implements FirebaseFirestore {
  Settings? lastSettings;

  @override
  set settings(Settings settings) => lastSettings = settings;
}

void main() {
  group('authErrorFromCode', () {
    const expected = {
      'invalid-credential': AuthError.wrongCredentials,
      'wrong-password': AuthError.wrongCredentials,
      'user-not-found': AuthError.wrongCredentials,
      'user-disabled': AuthError.wrongCredentials,
      'invalid-email': AuthError.invalidEmail,
      'too-many-requests': AuthError.tooManyRequests,
      'email-already-in-use': AuthError.emailAlreadyInUse,
      'weak-password': AuthError.weakPassword,
      'network-request-failed': AuthError.networkRequired,
      'web-network-request-failed': AuthError.networkRequired,
      'popup-closed-by-user': AuthError.cancelled,
      'cancelled-popup-request': AuthError.cancelled,
      'web-context-canceled': AuthError.cancelled,
      'popup-blocked': AuthError.unknown,
      'internal-error': AuthError.unknown,
      'no-app': AuthError.unknown,
      '': AuthError.unknown,
    };
    for (final MapEntry(key: code, value: error) in expected.entries) {
      test('"$code" is ${error.name}', () {
        expect(authErrorFromCode(code), error);
      });
    }
  });

  group('FirebaseAuthService', () {
    late _FakeFirebaseAuth auth;
    late _FakeFirestore firestore;
    late RecordingErrorReporter reporter;

    FirebaseAuthService service({required bool isWeb}) => FirebaseAuthService(
      reporter: reporter,
      auth: auth,
      firestore: firestore,
      isWeb: isWeb,
    );

    setUp(() {
      auth = _FakeFirebaseAuth();
      firestore = _FakeFirestore();
      reporter = RecordingErrorReporter();
    });

    test('Google on web uses only the popup', () async {
      final result = await service(isWeb: true)
          .signInWithGoogle(sharedDevice: false);

      expect(auth.calls, ['signInWithPopup']);
      expect(
        result,
        const Ok<AuthUser, AuthError>(
          AuthUser(uid: 'uid-1', email: 'lan@example.com', displayName: 'Lan'),
        ),
      );
    });

    test('Google on Android uses the provider flow', () async {
      await service(isWeb: false).signInWithGoogle(sharedDevice: false);

      expect(auth.calls, ['signInWithProvider']);
    });

    test('a closed popup is cancelled', () async {
      auth.error = FirebaseAuthException(code: 'popup-closed-by-user');

      final result = await service(isWeb: true)
          .signInWithGoogle(sharedDevice: false);

      expect(result, const Err<AuthUser, AuthError>(AuthError.cancelled));
    });

    group('shared computer', () {
      for (final (name, sharedDevice, isWeb) in [
        ('ticked on web', true, true),
        ('not ticked on web', false, true),
        ('ignored on Android', true, false),
      ]) {
        test(name, () async {
          final sut = service(isWeb: isWeb);
          await sut.signInWithGoogle(sharedDevice: sharedDevice);
          await sut.signInWithEmail(
            email: 'a@b.c',
            password: 'p',
            sharedDevice: sharedDevice,
          );
          await sut.createAccountWithEmail(
            email: 'a@b.c',
            password: 'password',
            sharedDevice: sharedDevice,
          );

          final applies = sharedDevice && isWeb;
          expect(
            auth.calls.where((c) => c == 'setPersistence'),
            hasLength(applies ? 3 : 0),
          );
          if (applies) {
            expect(auth.persistence, Persistence.NONE);
            expect(firestore.lastSettings?.persistenceEnabled, isFalse);
            // Persistence is set before each sign-in call.
            expect(auth.calls.first, 'setPersistence');
          } else {
            expect(firestore.lastSettings, isNull);
          }
        });
      }
    });

    test('email sign-in: a malformed email is a wrong credential', () async {
      for (final code in [
        'invalid-email',
        'invalid-credential',
        'wrong-password',
        'user-not-found',
        'user-disabled',
      ]) {
        auth.error = FirebaseAuthException(code: code);
        final result = await service(isWeb: false)
            .signInWithEmail(email: 'x', password: 'y', sharedDevice: false);
        expect(
          result,
          const Err<AuthUser, AuthError>(AuthError.wrongCredentials),
          reason: code,
        );
      }
    });

    test('creating an account sends a verification email in the app '
        'language', () async {
      final user = _FakeUser(calls: auth.calls);
      auth.user = user;

      final result = await service(isWeb: false).createAccountWithEmail(
        email: 'new@example.com',
        password: '12345678',
        sharedDevice: false,
      );
      await pumpEventQueue();

      expect(result.isOk, isTrue);
      expect(auth.calls, [
        'createUserWithEmailAndPassword',
        'setLanguageCode',
        'sendEmailVerification',
      ]);
      expect(auth.lastLanguageCode, 'vi');
      expect(user.verificationsSent, 1);
    });

    test('a failure to set the language still sends the verification '
        'email', () async {
      final user = _FakeUser();
      auth
        ..user = user
        ..failLanguageCode = true;

      final result = await service(isWeb: false).createAccountWithEmail(
        email: 'new@example.com',
        password: '12345678',
        sharedDevice: false,
      );
      await pumpEventQueue();

      expect(result.isOk, isTrue);
      expect(user.verificationsSent, 1);
      expect(reporter.recorded, isEmpty);
    });

    test('a failure to send the verification email is ignored', () async {
      final user = _FakeUser(failVerification: true);
      auth.user = user;

      final result = await service(isWeb: false).createAccountWithEmail(
        email: 'new@example.com',
        password: '12345678',
        sharedDevice: false,
      );
      await pumpEventQueue();

      expect(result.isOk, isTrue);
      expect(user.verificationsSent, 1);
    });

    test('creating an account maps its errors', () async {
      for (final (code, error) in [
        ('email-already-in-use', AuthError.emailAlreadyInUse),
        ('invalid-email', AuthError.invalidEmail),
        ('weak-password', AuthError.weakPassword),
        ('network-request-failed', AuthError.networkRequired),
      ]) {
        auth.error = FirebaseAuthException(code: code);
        final result = await service(isWeb: false).createAccountWithEmail(
          email: 'x',
          password: 'y',
          sharedDevice: false,
        );
        expect(result, Err<AuthUser, AuthError>(error), reason: code);
      }
    });

    test('a non-Firebase exception is unknown and does not escape', () async {
      auth.error = Exception('boom');

      final result = await service(isWeb: false)
          .signInWithEmail(email: 'x', password: 'y', sharedDevice: false);

      expect(result, const Err<AuthUser, AuthError>(AuthError.unknown));
    });

    test('a password reset email is sent in the app language', () async {
      final result = await service(isWeb: false).sendPasswordReset('a@b.c');

      expect(result.isOk, isTrue);
      expect(auth.calls, ['setLanguageCode', 'sendPasswordResetEmail']);
      expect(auth.lastLanguageCode, 'vi');
    });

    test('after useLanguage, emails follow the new language', () async {
      final sut = service(isWeb: false);
      expect(sut.languageCode, FirebaseAuthService.defaultLanguageCode);

      sut.useLanguage('en');
      await sut.sendPasswordReset('a@b.c');

      expect(sut.languageCode, 'en');
      expect(auth.lastLanguageCode, 'en');
    });

    test('a failure to set the language still sends the reset email', () async {
      auth.failLanguageCode = true;

      final result = await service(isWeb: false).sendPasswordReset('a@b.c');

      expect(result.isOk, isTrue);
      expect(auth.calls, ['setLanguageCode', 'sendPasswordResetEmail']);
    });

    test('Google sets no language before the popup', () async {
      await service(isWeb: true).signInWithGoogle(sharedDevice: false);

      expect(auth.calls, ['signInWithPopup']);
      expect(auth.lastLanguageCode, isNull);
    });

    group('unexpected failures are reported with the code only', () {
      const email = 'lan@example.com';
      const password = 'secret-pass-1';
      final actions = <String, Future<Object?> Function(FirebaseAuthService)>{
        'google': (s) => s.signInWithGoogle(sharedDevice: false),
        'email': (s) => s.signInWithEmail(
          email: email,
          password: password,
          sharedDevice: false,
        ),
        'create': (s) => s.createAccountWithEmail(
          email: email,
          password: password,
          sharedDevice: false,
        ),
      };

      for (final MapEntry(key: method, value: run) in actions.entries) {
        test('$method: a Firebase error gives its code, never the message, '
            'the email or the password', () async {
          auth.error = FirebaseAuthException(
            code: 'internal-error',
            message: 'An internal error for $email ($password)',
            email: email,
          );

          final result = await run(service(isWeb: true));
          await pumpEventQueue();

          expect(result, const Err<AuthUser, AuthError>(AuthError.unknown));
          final report = reporter.recorded.single;
          expect(report.reason, signInFailedReason);
          expect(report.fatal, isFalse);
          final error = report.error as SignInFailedError;
          expect(error.method, method);
          expect(error.code, 'internal-error');
          expect('$error', 'SignInFailedError($method, internal-error)');
          for (final text in ['$error', '${report.reason}']) {
            expect(text, isNot(contains(email)));
            expect(text, isNot(contains('lan@')));
            expect(text, isNot(contains(password)));
            expect(text, isNot(contains('An internal error')));
          }
        });

        test('$method: an error that is not from Firebase is '
            '"unexpected"', () async {
          auth.error = Exception('broken for $email');

          await run(service(isWeb: true));
          await pumpEventQueue();

          final error = reporter.recorded.single.error as SignInFailedError;
          expect(error.code, SignInFailedError.unexpectedCode);
          expect('$error', 'SignInFailedError($method, unexpected)');
        });
      }

      test('known failures are not reported', () async {
        for (final code in [
          'popup-closed-by-user',
          'cancelled-popup-request',
          'web-context-canceled',
          'invalid-credential',
          'wrong-password',
          'user-not-found',
          'user-disabled',
          'invalid-email',
          'network-request-failed',
          'too-many-requests',
          'email-already-in-use',
          'weak-password',
        ]) {
          auth.error = FirebaseAuthException(code: code);
          for (final run in actions.values) {
            await run(service(isWeb: true));
          }
        }
        await pumpEventQueue();

        expect(reporter.recorded, isEmpty);
      });

      test('a password reset is never reported', () async {
        for (final error in [
          FirebaseAuthException(code: 'internal-error'),
          FirebaseAuthException(code: 'network-request-failed'),
          Exception('broken'),
        ]) {
          auth.error = error;
          await service(isWeb: false).sendPasswordReset(email);
        }
        await pumpEventQueue();

        expect(reporter.recorded, isEmpty);
      });

      test('a reporter that throws does not break sign-in', () async {
        auth.error = FirebaseAuthException(code: 'internal-error');
        final sut = FirebaseAuthService(
          reporter: _ThrowingErrorReporter(),
          auth: auth,
          isWeb: false,
        );

        final result = await sut.signInWithEmail(
          email: email,
          password: password,
          sharedDevice: false,
        );
        await pumpEventQueue();

        expect(result, const Err<AuthUser, AuthError>(AuthError.unknown));
      });
    });

    group('password reset never tells whether an email has an account', () {
      for (final code in [
        null,
        'user-not-found',
        'invalid-email',
        'internal-error',
      ]) {
        test('${code ?? 'success'} is sent', () async {
          if (code != null) auth.error = FirebaseAuthException(code: code);

          final result = await service(isWeb: false).sendPasswordReset('a@b.c');

          expect(result.isOk, isTrue);
        });
      }

      for (final (code, error) in [
        ('network-request-failed', AuthError.networkRequired),
        ('too-many-requests', AuthError.tooManyRequests),
      ]) {
        test('$code is ${error.name}', () async {
          auth.error = FirebaseAuthException(code: code);

          final result = await service(isWeb: false).sendPasswordReset('a@b.c');

          expect(result, Err<void, AuthError>(error));
        });
      }
    });

    group('sign-out', () {
      test('signs out of Firebase Auth only', () async {
        final result = await service(isWeb: false).signOut();

        expect(result, const Ok<void, AuthError>(null));
        expect(auth.calls, ['signOut']);
        expect(firestore.lastSettings, isNull);
        expect(reporter.recorded, isEmpty);
      });

      test('no connection is networkRequired and is not reported', () async {
        auth.error = FirebaseAuthException(code: 'network-request-failed');

        final result = await service(isWeb: false).signOut();
        await pumpEventQueue();

        expect(result, const Err<void, AuthError>(AuthError.networkRequired));
        expect(reporter.recorded, isEmpty);
      });

      test('an unexpected Firebase error is unknown and reported with its '
          'code only', () async {
        auth.error = FirebaseAuthException(
          code: 'internal-error',
          message: 'lan@example.com could not be signed out',
        );

        final result = await service(isWeb: true).signOut();
        await pumpEventQueue();

        expect(result, const Err<void, AuthError>(AuthError.unknown));
        final report = reporter.recorded.single;
        expect(report.error, isA<SignOutFailedError>());
        expect((report.error as SignOutFailedError).code, 'internal-error');
        expect(report.reason, signOutFailedReason);
        expect(report.reason, 'sign-out failed');
        expect('${report.error}', 'SignOutFailedError(internal-error)');
        expect('${report.error}', isNot(contains('lan@example.com')));
      });

      test('an error that is not from Firebase is unknown, reported as '
          'unexpected, and does not escape', () async {
        auth.error = Exception('broken');

        final result = await service(isWeb: false).signOut();
        await pumpEventQueue();

        expect(result, const Err<void, AuthError>(AuthError.unknown));
        expect(
          (reporter.recorded.single.error as SignOutFailedError).code,
          SignOutFailedError.unexpectedCode,
        );
      });

      test('a reporter that throws does not break sign-out', () async {
        auth.error = FirebaseAuthException(code: 'internal-error');
        final broken = FirebaseAuthService(
          reporter: _ThrowingErrorReporter(),
          auth: auth,
          firestore: firestore,
          isWeb: false,
        );

        expect(
          await broken.signOut(),
          const Err<void, AuthError>(AuthError.unknown),
        );
      });
    });

    test('the state stream maps users and turns errors into null', () async {
      final states = <AuthUser?>[];
      final subscription = service(isWeb: false)
          .authStateChanges()
          .listen(states.add);
      auth.states
        ..add(_FakeUser())
        ..add(null)
        ..addError(StateError('broken'));
      await pumpEventQueue();
      await subscription.cancel();

      expect(states, [
        const AuthUser(
          uid: 'uid-1',
          email: 'lan@example.com',
          displayName: 'Lan',
        ),
        null,
        null,
      ]);
    });
  });

  group('without a Firebase app', () {
    test('the state stream gives null', () async {
      final service = FirebaseAuthService(isWeb: false);

      expect(await service.authStateChanges().first, isNull);
    });

    test('every action is unknown and nothing throws', () async {
      final reporter = RecordingErrorReporter();
      final service = FirebaseAuthService(reporter: reporter, isWeb: true);

      expect(
        await service.signInWithGoogle(sharedDevice: true),
        const Err<AuthUser, AuthError>(AuthError.unknown),
      );
      expect(
        await service.signInWithEmail(
          email: 'a@b.c',
          password: 'p',
          sharedDevice: false,
        ),
        const Err<AuthUser, AuthError>(AuthError.unknown),
      );
      expect(
        await service.createAccountWithEmail(
          email: 'a@b.c',
          password: '12345678',
          sharedDevice: false,
        ),
        const Err<AuthUser, AuthError>(AuthError.unknown),
      );
      expect(
        await service.sendPasswordReset('a@b.c'),
        const Err<void, AuthError>(AuthError.unknown),
      );
      await pumpEventQueue();

      expect(
        await service.signOut(),
        const Err<void, AuthError>(AuthError.unknown),
      );
      await pumpEventQueue();

      // Google, email sign-in, account creation and sign-out report
      // `no-app`.
      expect(reporter.recorded.map((r) => '${r.error}'), [
        'SignInFailedError(google, no-app)',
        'SignInFailedError(email, no-app)',
        'SignInFailedError(create, no-app)',
        'SignOutFailedError(no-app)',
      ]);
    });
  });
}

class _ThrowingErrorReporter extends RecordingErrorReporter {
  @override
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    bool fatal = false,
    String? reason,
  }) => throw StateError('reporter broken');
}
