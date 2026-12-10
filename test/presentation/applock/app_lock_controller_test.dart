import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_app_lock_repository.dart';
import 'package:our_money/domain/applock/app_lock.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/presentation/applock/app_lock_controller.dart';

import '../../support/fake_app_lock.dart';
import '../../support/fake_auth_service.dart';

void main() {
  late DateTime now;
  late MemoryAppLockRepository repository;
  late FakeBiometricAuthenticator biometrics;
  late FakeSecureWindow window;
  late FakeAuthService auth;

  setUp(() {
    now = DateTime(2026, 12, 9, 9);
    biometrics = FakeBiometricAuthenticator();
    window = FakeSecureWindow();
    auth = FakeAuthService.signedIn();
  });

  /// A container whose lock starts as [config] (off by default).
  ProviderContainer container([AppLockConfig? config]) {
    repository = MemoryAppLockRepository(config);
    final container = ProviderContainer(
      overrides: [
        appLockRepositoryProvider.overrideWithValue(repository),
        initialAppLockProvider.overrideWithValue(config),
        biometricAuthenticatorProvider.overrideWithValue(biometrics),
        secureWindowProvider.overrideWithValue(window),
        authServiceProvider.overrideWithValue(auth),
        appClockProvider.overrideWithValue(() => now),
        appLockRandomProvider.overrideWithValue(Random(3)),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  AppLockState stateOf(ProviderContainer c) =>
      c.read(appLockControllerProvider);
  AppLockController notifier(ProviderContainer c) =>
      c.read(appLockControllerProvider.notifier);

  group('start', () {
    test('without a saved lock the app starts open and unprotected', () {
      final c = container();
      expect(stateOf(c).enabled, isFalse);
      expect(stateOf(c).locked, isFalse);
      expect(window.secure, isFalse);
    });

    test('with a saved lock the app starts locked and protected', () {
      final c = container(lockedConfig());
      expect(stateOf(c).enabled, isTrue);
      expect(stateOf(c).locked, isTrue);
      expect(window.secure, isTrue);
    });
  });

  group('enable', () {
    test('saves the lock, unlocked, and protects the window', () async {
      final c = container();
      final ok = await notifier(c)
          .enable('4821', timeout: AppLockTimeout.oneHour, biometric: true);
      expect(ok, isTrue);
      expect(stateOf(c).locked, isFalse);
      expect(stateOf(c).config!.timeout, AppLockTimeout.oneHour);
      expect(stateOf(c).config!.biometric, isTrue);
      expect(repository.config, stateOf(c).config);
      expect(repository.config!.accepts('4821'), isTrue);
      expect(window.secure, isTrue);
    });

    test('refuses a PIN that is not 4 to 6 digits', () async {
      final c = container();
      expect(
        await notifier(c).enable('12', timeout: AppLockTimeout.oneHour),
        isFalse,
      );
      expect(stateOf(c).enabled, isFalse);
      expect(repository.config, isNull);
    });
  });

  group('verify', () {
    test('a right PIN unlocks', () {
      final c = container(lockedConfig());
      expect(notifier(c).verify(testPin), PinCheck.correct);
      expect(stateOf(c).locked, isFalse);
    });

    test('a wrong PIN keeps the lock', () {
      final c = container(lockedConfig());
      expect(notifier(c).verify('000000'), PinCheck.wrong);
      expect(stateOf(c).locked, isTrue);
      expect(stateOf(c).failedAttempts, 1);
    });

    test('five wrong PINs in a row make the lock wait 30 seconds', () {
      final c = container(lockedConfig());
      for (var i = 0; i < pinAttemptsBeforeWait; i++) {
        expect(notifier(c).verify('000000'), PinCheck.wrong);
      }
      expect(stateOf(c).blockedUntil, now.add(pinWaitAfterFailures));
      // Even the right PIN waits.
      expect(notifier(c).verify(testPin), PinCheck.waiting);
      expect(stateOf(c).locked, isTrue);

      now = now.add(pinWaitAfterFailures);
      expect(notifier(c).verify(testPin), PinCheck.correct);
      expect(stateOf(c).locked, isFalse);
      expect(stateOf(c).failedAttempts, 0);
    });

    test('a right PIN resets the count of wrong ones', () {
      final c = container(lockedConfig());
      notifier(c)
        ..verify('000000')
        ..verify('000000')
        ..verify(testPin);
      expect(stateOf(c).failedAttempts, 0);
    });
  });

  group('timeout', () {
    test('coming back before the timeout keeps the app open', () {
      final c = container(lockedConfig(timeout: AppLockTimeout.fiveMinutes));
      notifier(c)
        ..verify(testPin)
        ..appLeft();
      now = now.add(const Duration(minutes: 4));
      notifier(c).appReturned();
      expect(stateOf(c).locked, isFalse);
    });

    test('coming back after the timeout locks again', () {
      final c = container(lockedConfig(timeout: AppLockTimeout.fiveMinutes));
      notifier(c)
        ..verify(testPin)
        ..appLeft();
      now = now.add(const Duration(minutes: 5));
      notifier(c).appReturned();
      expect(stateOf(c).locked, isTrue);
    });

    test('only the first leave of a stay away counts', () {
      final c = container(lockedConfig(timeout: AppLockTimeout.oneMinute));
      notifier(c).verify(testPin);
      notifier(c).appLeft();
      now = now.add(const Duration(seconds: 50));
      notifier(c).appLeft();
      now = now.add(const Duration(seconds: 20));
      notifier(c).appReturned();
      expect(stateOf(c).locked, isTrue);
    });

    test('"only when leaving" never locks a running app', () {
      final c = container(
        lockedConfig(timeout: AppLockTimeout.onlyWhenLeaving),
      );
      notifier(c)
        ..verify(testPin)
        ..appLeft();
      now = now.add(const Duration(days: 2));
      notifier(c).appReturned();
      expect(stateOf(c).locked, isFalse);
    });

    test('a clock set back while away locks', () {
      final c = container(
        lockedConfig(timeout: AppLockTimeout.onlyWhenLeaving),
      );
      notifier(c)
        ..verify(testPin)
        ..appLeft();
      now = now.subtract(const Duration(hours: 1));
      notifier(c).appReturned();
      expect(stateOf(c).locked, isTrue);
    });

    test('a return without a leave changes nothing', () {
      final c = container(lockedConfig());
      notifier(c)
        ..verify(testPin)
        ..appReturned();
      expect(stateOf(c).locked, isFalse);
    });

    test('with no lock nothing locks', () {
      final c = container();
      notifier(c).appLeft();
      now = now.add(const Duration(days: 1));
      notifier(c).appReturned();
      expect(stateOf(c).locked, isFalse);
    });

    test('setTimeout saves the new timeout', () async {
      final c = container(lockedConfig());
      await notifier(c).setTimeout(AppLockTimeout.fourHours);
      expect(stateOf(c).config!.timeout, AppLockTimeout.fourHours);
      expect(repository.config!.timeout, AppLockTimeout.fourHours);
      expect(repository.config!.accepts(testPin), isTrue);
    });
  });

  group('biometrics', () {
    test('unlocks when the device confirms', () async {
      final c = container(lockedConfig(biometric: true));
      expect(await notifier(c).unlockWithBiometric('Mở khoá'), isTrue);
      expect(stateOf(c).locked, isFalse);
      expect(biometrics.reasons, ['Mở khoá']);
    });

    test('stays locked when the device refuses', () async {
      biometrics.confirms = false;
      final c = container(lockedConfig(biometric: true));
      expect(await notifier(c).unlockWithBiometric('x'), isFalse);
      expect(stateOf(c).locked, isTrue);
    });

    test('is not asked when biometrics are off', () async {
      final c = container(lockedConfig());
      expect(await notifier(c).unlockWithBiometric('x'), isFalse);
      expect(biometrics.prompts, 0);
      expect(stateOf(c).locked, isTrue);
    });

    test('setBiometric enrolls the device, then saves', () async {
      final c = container(lockedConfig());
      expect(await notifier(c).setBiometric(enabled: true), isTrue);
      expect(biometrics.enrollments, 1);
      expect(stateOf(c).config!.biometric, isTrue);
      expect(repository.config!.biometric, isTrue);
    });

    test('setBiometric changes nothing when the device refuses', () async {
      biometrics.enrolls = false;
      final c = container(lockedConfig());
      expect(await notifier(c).setBiometric(enabled: true), isFalse);
      expect(stateOf(c).config!.biometric, isFalse);
    });

    test('turning biometrics off forgets the device setup', () async {
      final c = container(lockedConfig(biometric: true));
      await notifier(c).setBiometric(enabled: false);
      expect(biometrics.forgets, 1);
      expect(stateOf(c).config!.biometric, isFalse);
    });
  });

  group('disable', () {
    test('turns the lock off with the right PIN', () async {
      final c = container(lockedConfig(biometric: true));
      expect(await notifier(c).disable(testPin), PinCheck.correct);
      expect(stateOf(c).enabled, isFalse);
      expect(repository.config, isNull);
      expect(window.secure, isFalse);
      expect(biometrics.forgets, 1);
    });

    test('keeps the lock with a wrong PIN', () async {
      final c = container(lockedConfig());
      expect(await notifier(c).disable('000000'), PinCheck.wrong);
      expect(stateOf(c).enabled, isTrue);
      expect(repository.config, isNotNull);
    });

    test('wrong PINs here make the lock wait like on S6', () async {
      final c = container(lockedConfig());
      for (var i = 0; i < pinAttemptsBeforeWait; i++) {
        await notifier(c).disable('000000');
      }
      expect(await notifier(c).disable(testPin), PinCheck.waiting);
      expect(stateOf(c).enabled, isTrue);
      now = now.add(pinWaitAfterFailures);
      expect(await notifier(c).disable(testPin), PinCheck.correct);
    });
  });

  group('a device that cannot keep the lock', () {
    test('enable says so and leaves the lock off', () async {
      final c = container();
      repository.saves = false;
      expect(
        await notifier(c).enable('4821', timeout: AppLockTimeout.oneHour),
        isFalse,
      );
      expect(stateOf(c).enabled, isFalse);
      expect(window.secure, isFalse);
    });

    test('setTimeout and setBiometric keep the old lock', () async {
      final c = container(lockedConfig());
      repository.saves = false;
      expect(await notifier(c).setTimeout(AppLockTimeout.fourHours), isFalse);
      expect(await notifier(c).setBiometric(enabled: true), isFalse);
      expect(stateOf(c).config!.timeout, AppLockTimeout.immediately);
      expect(stateOf(c).config!.biometric, isFalse);
    });
  });

  group('forgotPin', () {
    test('signs out, then forgets the lock, touching nothing else', () async {
      final c = container(lockedConfig());
      expect(await notifier(c).forgotPin(), isTrue);
      expect(stateOf(c).enabled, isFalse);
      expect(stateOf(c).locked, isFalse);
      expect(repository.config, isNull);
      expect(window.secure, isFalse);
      expect(auth.calls.map((call) => call.method), [FakeAuthMethod.signOut]);
    });

    test('keeps the lock when signing out fails', () async {
      auth.errorFor = (_) => AuthError.networkRequired;
      final c = container(lockedConfig());
      expect(await notifier(c).forgotPin(), isFalse);
      expect(stateOf(c).enabled, isTrue);
      expect(stateOf(c).locked, isTrue);
      expect(repository.config, isNotNull);
    });
  });
}
