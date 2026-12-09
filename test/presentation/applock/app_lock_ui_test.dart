import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/data/memory/memory_app_lock_repository.dart';
import 'package:our_money/domain/applock/app_lock.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/presentation/applock/lock_screen.dart';
import 'package:our_money/presentation/applock/pin_pad.dart';
import 'package:our_money/presentation/settings/settings_choice_row.dart';
import 'package:our_money/presentation/settings/settings_screen.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_app_lock.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_local_data_repository.dart';

final Finder _lockScreen = find.byKey(const ValueKey('lock-screen'));
final Finder _settings = find.byType(SettingsScreen, skipOffstage: false);

Future<void> _type(WidgetTester tester, String digits) async {
  for (final digit in digits.split('')) {
    await tester.tap(find.byKey(ValueKey('pin-key-$digit')));
    await tester.pump();
  }
}

Future<void> _confirm(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('pin-pad-confirm')));
  await tester.pumpAndSettle();
}

Future<void> _pump(
  WidgetTester tester, {
  AppLockConfig? appLock,
  FakeBiometricAuthenticator? biometrics,
  MemoryAppLockRepository? repository,
  FakeAuthService? auth,
  FakeLocalDataRepository? localData,
  FakeSecureWindow? window,
}) => pumpAuthApp(
  tester,
  auth: auth ?? FakeAuthService.signedIn(),
  location: '/household/settings',
  appLock: appLock,
  biometrics: biometrics ?? FakeBiometricAuthenticator(available: false),
  appLockRepository: repository ?? MemoryAppLockRepository(appLock),
  localData: localData,
  secureWindow: window ?? FakeSecureWindow(),
);

void main() {
  group('S6, the lock screen', () {
    testWidgets('covers the app at start and shows nothing below', (
      tester,
    ) async {
      await _pump(tester, appLock: lockedConfig());
      expect(_lockScreen, findsOneWidget);
      expect(find.text('Nhập PIN để mở OurMoney'), findsOneWidget);
      // The screen below stays built but hidden.
      expect(_settings, findsOneWidget);
      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.text('Quên PIN?'), findsOneWidget);
    });

    testWidgets('a wrong PIN says so; the right one opens the app', (
      tester,
    ) async {
      await _pump(tester, appLock: lockedConfig());
      await _type(tester, '111111');
      await _confirm(tester);
      expect(find.text('PIN không đúng'), findsOneWidget);
      expect(_lockScreen, findsOneWidget);

      await _type(tester, testPin);
      await _confirm(tester);
      expect(_lockScreen, findsNothing);
      expect(find.byType(SettingsScreen), findsOneWidget);
    });

    testWidgets('confirm waits for 4 digits', (tester) async {
      await _pump(tester, appLock: lockedConfig());
      FilledButton button() => tester.widget<FilledButton>(
        find.byKey(const ValueKey('pin-pad-confirm')),
      );
      await _type(tester, '123');
      expect(button().onPressed, isNull);
      await _type(tester, '4');
      expect(button().onPressed, isNotNull);
    });

    testWidgets('five wrong PINs make it wait, and say so', (tester) async {
      await _pump(tester, appLock: lockedConfig());
      for (var i = 0; i < pinAttemptsBeforeWait; i++) {
        await _type(tester, '111111');
        await _confirm(tester);
      }
      expect(find.textContaining('Thử lại sau'), findsOneWidget);
      final confirm = tester.widget<FilledButton>(
        find.byKey(const ValueKey('pin-pad-confirm')),
      );
      expect(confirm.onPressed, isNull);
      // Stops the timer of the countdown.
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('asks for biometrics by itself when they are on', (
      tester,
    ) async {
      final biometrics = FakeBiometricAuthenticator();
      await _pump(
        tester,
        appLock: lockedConfig(biometric: true),
        biometrics: biometrics,
      );
      expect(biometrics.prompts, 1);
      // The device confirmed: the app is open without a PIN.
      expect(_lockScreen, findsNothing);
    });

    testWidgets('a refused biometric prompt leaves the PIN pad', (
      tester,
    ) async {
      final biometrics = FakeBiometricAuthenticator(confirms: false);
      await _pump(
        tester,
        appLock: lockedConfig(biometric: true),
        biometrics: biometrics,
      );
      expect(_lockScreen, findsOneWidget);
      expect(find.byKey(const ValueKey('pin-key-biometric')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pin-key-biometric')));
      await tester.pump();
      expect(biometrics.prompts, 2);
    });

    testWidgets('no biometric key when biometrics are off', (tester) async {
      await _pump(tester, appLock: lockedConfig());
      expect(find.byKey(const ValueKey('pin-key-biometric')), findsNothing);
    });

    testWidgets('"Quên PIN?" signs out and keeps the data on the device', (
      tester,
    ) async {
      final auth = FakeAuthService.signedIn();
      final localData = FakeLocalDataRepository();
      final repository = MemoryAppLockRepository(lockedConfig());
      await _pump(
        tester,
        appLock: repository.config,
        repository: repository,
        auth: auth,
        localData: localData,
      );
      await tester.tap(find.byKey(const ValueKey('lock-forgot-pin')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Giao dịch chưa đồng bộ'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('lock-forgot-confirm')));
      await tester.pumpAndSettle();

      expect(
        auth.calls.map((call) => call.method),
        contains(FakeAuthMethod.signOut),
      );
      expect(repository.config, isNull);
      expect(_lockScreen, findsNothing);
      expect(localData.clears, 0);
    });

    testWidgets(
      '"Quên PIN?" with a failing sign-out keeps the lock and says so',
      (tester) async {
        final auth = FakeAuthService.signedIn()
          ..errorFor = (_) => AuthError.networkRequired;
        final repository = MemoryAppLockRepository(lockedConfig());
        await _pump(
          tester,
          appLock: repository.config,
          repository: repository,
          auth: auth,
        );
        await tester.tap(find.byKey(const ValueKey('lock-forgot-pin')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('lock-forgot-confirm')));
        await tester.pumpAndSettle();
        expect(_lockScreen, findsOneWidget);
        expect(repository.config, isNotNull);
        expect(find.text('Không đăng xuất được. Hãy thử lại.'), findsOneWidget);
      },
    );

    testWidgets('the system Back key does nothing while S6 covers the app', (
      tester,
    ) async {
      await _pump(tester, appLock: lockedConfig());
      final handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(handled, isTrue);
      expect(_lockScreen, findsOneWidget);
      expect(_settings, findsOneWidget);
    });

    testWidgets('a wait that began before S6 was built still counts down', (
      tester,
    ) async {
      final repository = MemoryAppLockRepository(lockedConfig());
      await _pump(tester, appLock: repository.config, repository: repository);
      for (var i = 0; i < pinAttemptsBeforeWait; i++) {
        await _type(tester, '111111');
        await _confirm(tester);
      }
      // Leave and come back: S6 is built again with the wait running.
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.paused)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.textContaining('Thử lại sau'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('"Quay lại" returns to the PIN pad', (tester) async {
      await _pump(tester, appLock: lockedConfig());
      await tester.tap(find.byKey(const ValueKey('lock-forgot-pin')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lock-forgot-back')));
      await tester.pumpAndSettle();
      expect(find.byType(PinPad), findsOneWidget);
    });

    testWidgets('the app locks after leaving and keeps what was open', (
      tester,
    ) async {
      await _pump(
        tester,
        appLock: lockedConfig(),
        repository: MemoryAppLockRepository(lockedConfig()),
      );
      await _type(tester, testPin);
      await _confirm(tester);
      final settings = tester.element(find.byType(SettingsScreen));

      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.paused)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(_lockScreen, findsOneWidget);

      await _type(tester, testPin);
      await _confirm(tester);
      expect(_lockScreen, findsNothing);
      // The same screen, not rebuilt from scratch.
      expect(tester.element(find.byType(SettingsScreen)), same(settings));
    });

    testWidgets('an inactive app (a system prompt) does not lock', (
      tester,
    ) async {
      await _pump(tester, appLock: lockedConfig());
      await _type(tester, testPin);
      await _confirm(tester);
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(_lockScreen, findsNothing);
    });

    testWidgets('the locked app is out of reach of screen readers', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, appLock: lockedConfig());
      expect(find.bySemanticsLabel('Khoá app bằng PIN'), findsNothing);
      expect(find.bySemanticsLabel('Nhập PIN để mở OurMoney'), findsWidgets);
      handle.dispose();
    });
  });

  group('the PIN pad', () {
    testWidgets('announces the count, never the digits', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, appLock: lockedConfig());
      expect(find.bySemanticsLabel('Đã nhập 0 trên 6'), findsOneWidget);
      await _type(tester, '314');
      expect(find.bySemanticsLabel('Đã nhập 3 trên 6'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('314')), findsNothing);
      handle.dispose();
    });

    testWidgets('keys have digit labels', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, appLock: lockedConfig());
      for (final digit in '0123456789'.split('')) {
        expect(find.bySemanticsLabel(digit), findsWidgets, reason: digit);
      }
      handle.dispose();
    });

    testWidgets('delete takes the last digit back', (tester) async {
      await _pump(tester, appLock: lockedConfig());
      await _type(tester, '12');
      await tester.tap(find.byKey(const ValueKey('pin-key-delete')));
      await tester.pump();
      expect(find.bySemanticsLabel('Đã nhập 1 trên 6'), findsOneWidget);
    });

    testWidgets('stops at 6 digits', (tester) async {
      await _pump(tester, appLock: lockedConfig());
      await _type(tester, '1234567');
      expect(find.bySemanticsLabel('Đã nhập 6 trên 6'), findsOneWidget);
    });

    testWidgets('the lock screen is a LockScreen', (tester) async {
      await _pump(tester, appLock: lockedConfig());
      expect(find.byType(LockScreen), findsOneWidget);
    });
  });

  group('S34, Bảo mật', () {
    final lockRow = find.byKey(const ValueKey('settings-app-lock'));

    testWidgets('the lock is off at first, with no timeout row', (
      tester,
    ) async {
      await _pump(tester);
      expect(find.text('Bảo mật'), findsOneWidget);
      expect(lockRow, findsOneWidget);
      expect(find.byKey(const ValueKey('settings-lock-timeout')), findsNothing);
      expect(
        find.byKey(const ValueKey('settings-lock-biometric')),
        findsNothing,
      );
    });

    testWidgets('turns the lock on: PIN, again, timeout', (tester) async {
      final repository = MemoryAppLockRepository();
      final window = FakeSecureWindow();
      await _pump(tester, repository: repository, window: window);
      await tester.tap(lockRow);
      await tester.pumpAndSettle();
      expect(find.text('Đặt PIN từ 4 đến 6 chữ số'), findsOneWidget);

      await _type(tester, '4821');
      await _confirm(tester);
      expect(find.text('Nhập lại PIN'), findsOneWidget);
      await _type(tester, '4821');
      await _confirm(tester);

      expect(find.text('Hỏi lại PIN sau bao lâu?'), findsOneWidget);
      // Long choices and "only when leaving" are offered.
      expect(find.text('Sau 4 giờ'), findsOneWidget);
      expect(find.text('Chỉ khi rời app'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('setup-timeout-oneHour')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('setup-turn-on')));
      await tester.pumpAndSettle();

      expect(repository.config, isNotNull);
      expect(repository.config!.accepts('4821'), isTrue);
      expect(repository.config!.timeout, AppLockTimeout.oneHour);
      expect(repository.config!.biometric, isFalse);
      expect(window.secure, isTrue);
      // Back on S34, the lock on, not covering the app.
      expect(_lockScreen, findsNothing);
      expect(
        find.byKey(const ValueKey('settings-lock-timeout')),
        findsOneWidget,
      );
      expect(find.text('Sau 1 giờ'), findsOneWidget);
    });

    testWidgets('two different PINs start again', (tester) async {
      final repository = MemoryAppLockRepository();
      await _pump(tester, repository: repository);
      await tester.tap(lockRow);
      await tester.pumpAndSettle();
      await _type(tester, '4821');
      await _confirm(tester);
      await _type(tester, '4822');
      await _confirm(tester);
      expect(
        find.text('Hai lần nhập không giống nhau. Hãy đặt lại.'),
        findsOneWidget,
      );
      expect(find.text('Đặt PIN từ 4 đến 6 chữ số'), findsOneWidget);
      expect(repository.config, isNull);
    });

    testWidgets('offers biometrics when the device has them', (tester) async {
      final repository = MemoryAppLockRepository();
      final biometrics = FakeBiometricAuthenticator();
      await _pump(tester, repository: repository, biometrics: biometrics);
      await tester.tap(lockRow);
      await tester.pumpAndSettle();
      await _type(tester, '4821');
      await _confirm(tester);
      await _type(tester, '4821');
      await _confirm(tester);
      await tester.tap(find.byKey(const ValueKey('setup-timeout-continue')));
      await tester.pumpAndSettle();
      expect(find.text('Dùng sinh trắc để mở khoá?'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('setup-use-biometric')));
      await tester.pumpAndSettle();
      expect(biometrics.enrollments, 1);
      expect(repository.config!.biometric, isTrue);
    });

    testWidgets('keeps the lock without biometrics when the device refuses', (
      tester,
    ) async {
      final repository = MemoryAppLockRepository();
      final biometrics = FakeBiometricAuthenticator(enrolls: false);
      await _pump(tester, repository: repository, biometrics: biometrics);
      await tester.tap(lockRow);
      await tester.pumpAndSettle();
      await _type(tester, '4821');
      await _confirm(tester);
      await _type(tester, '4821');
      await _confirm(tester);
      await tester.tap(find.byKey(const ValueKey('setup-timeout-continue')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('setup-use-biometric')));
      await tester.pumpAndSettle();
      expect(repository.config, isNotNull);
      expect(repository.config!.biometric, isFalse);
    });

    testWidgets('the skip button turns the lock on without biometrics', (
      tester,
    ) async {
      final repository = MemoryAppLockRepository();
      final biometrics = FakeBiometricAuthenticator();
      await _pump(tester, repository: repository, biometrics: biometrics);
      await tester.tap(lockRow);
      await tester.pumpAndSettle();
      await _type(tester, '4821');
      await _confirm(tester);
      await _type(tester, '4821');
      await _confirm(tester);
      await tester.tap(find.byKey(const ValueKey('setup-timeout-continue')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('setup-skip-biometric')));
      await tester.pumpAndSettle();
      expect(biometrics.enrollments, 0);
      expect(repository.config!.biometric, isFalse);
    });

    testWidgets('changes the timeout in a sheet', (tester) async {
      final repository = MemoryAppLockRepository(
        lockedConfig(timeout: AppLockTimeout.fiveMinutes),
      );
      await _pump(tester, appLock: repository.config, repository: repository);
      await _type(tester, testPin);
      await _confirm(tester);
      final row = find.byKey(const ValueKey('settings-lock-timeout'));
      // Centred, so the row is never under the translucent top bar.
      await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      final choice = find.ancestor(
        of: find.text('Sau 4 giờ'),
        matching: find.byType(SettingsChoiceRow),
      );
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(repository.config!.timeout, AppLockTimeout.fourHours);
    });

    testWidgets('turning the lock off asks for the PIN', (tester) async {
      final repository = MemoryAppLockRepository(lockedConfig());
      final window = FakeSecureWindow();
      await _pump(
        tester,
        appLock: repository.config,
        repository: repository,
        window: window,
      );
      await _type(tester, testPin);
      await _confirm(tester);

      await tester.tap(lockRow);
      await tester.pumpAndSettle();
      expect(find.text('Nhập PIN để tắt khoá'), findsOneWidget);
      await _type(tester, '111111');
      await _confirm(tester);
      expect(find.text('PIN không đúng'), findsOneWidget);
      expect(repository.config, isNotNull);

      await _type(tester, testPin);
      await _confirm(tester);
      expect(repository.config, isNull);
      expect(window.secure, isFalse);
      expect(find.byKey(const ValueKey('settings-lock-timeout')), findsNothing);
    });

    testWidgets('the biometric row shows only where the device has them', (
      tester,
    ) async {
      await _pump(
        tester,
        appLock: lockedConfig(),
        biometrics: FakeBiometricAuthenticator(),
      );
      await _type(tester, testPin);
      await _confirm(tester);
      final row = find.byKey(const ValueKey('settings-lock-biometric'));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      expect(row, findsOneWidget);
    });
  });

  testWidgets('English strings', (tester) async {
    await pumpAuthApp(
      tester,
      auth: FakeAuthService.signedIn(),
      location: '/household/settings',
      locale: const Locale('en'),
      appLock: lockedConfig(),
      appLockRepository: MemoryAppLockRepository(lockedConfig()),
    );
    expect(find.text('Enter your PIN to open OurMoney'), findsOneWidget);
    await _type(tester, '111111');
    await _confirm(tester);
    expect(find.text('Wrong PIN'), findsOneWidget);
    expect(find.text('Forgot PIN?'), findsOneWidget);
  });
}
