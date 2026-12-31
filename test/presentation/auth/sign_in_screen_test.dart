import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/presentation/auth/sign_in_controller.dart';
import 'package:our_money/presentation/auth/sign_in_screen.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_shell.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';
import 'package:our_money/services/impl/firebase/firebase_auth_service.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_error_reporter.dart';
import '../../support/fake_household_repository.dart';

/// Expects Home of the user's household inside the navigation frame of
/// Story 1.4.
Future<void> _expectHome(WidgetTester tester) async {
  expect(pathOf(tester), AppRoutes.home);
  expect(find.byType(AppShell), findsOneWidget);
  final page = tester.widget<DestinationPage>(find.byType(DestinationPage));
  expect(page.destination, AppDestination.book);
  expect(find.byType(BookBody), findsOneWidget);
  expect(find.text(testHouseholdName), findsOneWidget);
}

ButtonStyleButton _button(WidgetTester tester, String text) =>
    tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text(text),
        matching: find.bySubtype<ButtonStyleButton>(),
      ),
    );

/// Whether the button with [text] is enabled, a filled or a tonal one.
bool _enabled(WidgetTester tester, String text) {
  final tonal = find.ancestor(
    of: find.text(text),
    matching: find.byType(TonalButton),
  );
  if (tonal.evaluate().isNotEmpty) {
    return tester.widget<TonalButton>(tonal).onPressed != null;
  }
  return _button(tester, text).enabled;
}

void main() {
  group('SignInController.createdAccount (Story 5.5)', () {
    late FakeAuthService auth;
    late ProviderContainer container;

    setUp(() {
      auth = FakeAuthService.signedOut();
      container = ProviderContainer(
        overrides: [authServiceProvider.overrideWithValue(auth)],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        signInControllerProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);
    });

    SignInController controller() =>
        container.read(signInControllerProvider.notifier);
    SignInState state() => container.read(signInControllerProvider);

    test('false before any sign-in', () {
      expect(state().createdAccount, isFalse);
    });

    test('a Google sign-in that created the account sets it; the state '
        'stream still says false', () async {
      auth.createsAccount = (call) => call.method == FakeAuthMethod.google;

      expect(await controller().signInWithGoogle(), isTrue);

      expect(state().createdAccount, isTrue);
      expect(auth.user?.isNewAccount, isFalse);
    });

    test('kept by the shared-computer choice, clearing the error and a '
        'failure; the next successful sign-in sets it again', () async {
      auth.createsAccount = (call) => call.method == FakeAuthMethod.google;
      await controller().signInWithGoogle();

      controller()
        ..setSharedDevice(value: true)
        ..clearError();
      expect(state().createdAccount, isTrue);
      expect(state().sharedDevice, isTrue);

      auth.errorFor = (_) => AuthError.networkRequired;
      expect(
        await controller().signInWithEmail(
          email: 'lan@example.com',
          password: 'secret-1',
        ),
        isFalse,
      );
      expect(state().createdAccount, isTrue);

      auth.errorFor = (_) => null;
      expect(
        await controller().signInWithEmail(
          email: 'lan@example.com',
          password: 'secret-1',
        ),
        isTrue,
      );
      expect(state().createdAccount, isFalse);
    });

    test('a password reset signs nobody in and leaves it', () async {
      auth.createsAccount = (_) => true;
      await controller().signInWithGoogle();

      expect(await controller().sendPasswordReset('lan@example.com'), isTrue);

      expect(state().createdAccount, isTrue);
    });
  });

  group('S1', () {
    for (final (name, locale) in [
      ('vi', const Locale('vi')),
      ('en', const Locale('en')),
    ]) {
      testWidgets('shows the app name and three ways in, in order ($name)', (
        tester,
      ) async {
        final l10n = name == 'vi' ? await vi() : await en();
        await pumpAuthApp(tester, locale: locale);

        expect(find.byType(SignInScreen), findsOneWidget);
        expect(find.text(l10n.appTitle), findsOneWidget);
        expect(find.text(l10n.authTagline), findsOneWidget);
        final labels = [
          l10n.authContinueWithGoogle,
          l10n.authSignInWithEmail,
          l10n.authCreateAccountWithEmail,
        ];
        final tops = [
          for (final label in labels) tester.getTopLeft(find.text(label)).dy,
        ];
        expect(tops, orderedEquals([...tops]..sort()));
        expect(find.byType(FilledButton), findsOneWidget);
        expect(
          find.ancestor(
            of: find.text(labels[0]),
            matching: find.byType(FilledButton),
          ),
          findsOneWidget,
        );
        // Android: no shared-computer choice.
        expect(find.byType(CheckboxListTile), findsNothing);
        expect(find.text(l10n.authSharedDevice), findsNothing);
      });
    }

    testWidgets('web shows "Máy dùng chung", off by default', (tester) async {
      final l10n = await vi();
      await pumpAuthApp(tester, isWeb: true);

      final tile = tester.widget<CheckboxListTile>(
        find.byType(CheckboxListTile),
      );
      expect(tile.value, isFalse);
      expect(find.text(l10n.authSharedDevice), findsOneWidget);
      expect(find.text(l10n.authSharedDeviceDescription), findsOneWidget);
    });

    testWidgets('the shared-computer choice applies to all three ways', (
      tester,
    ) async {
      final l10n = await vi();
      final auth = FakeAuthService.signedOut()
        ..errorFor = (_) => AuthError.cancelled;
      await pumpAuthApp(tester, auth: auth, isWeb: true);

      await tapText(tester, l10n.authSharedDevice);
      await tapText(tester, l10n.authContinueWithGoogle);

      await tapText(tester, l10n.authSignInWithEmail);
      await enterField(tester, l10n.authEmailLabel, 'lan@example.com');
      await enterField(tester, l10n.authPasswordLabel, 'secret-1');
      await tapText(tester, l10n.authSignIn);

      routerOf(tester).go(AppRoutes.signInCreate);
      await tester.pumpAndSettle();
      await enterField(tester, l10n.authEmailLabel, 'new@example.com');
      await enterField(tester, l10n.authPasswordLabel, '12345678');
      await tapText(tester, l10n.authCreateAccount);

      expect(auth.calls.map((c) => c.method), [
        FakeAuthMethod.google,
        FakeAuthMethod.email,
        FakeAuthMethod.create,
      ]);
      expect(auth.calls.map((c) => c.sharedDevice), everyElement(isTrue));
    });

    testWidgets('without ticking, sign-in is not for a shared computer', (
      tester,
    ) async {
      final l10n = await vi();
      final auth = FakeAuthService.signedOut();
      await pumpAuthApp(tester, auth: auth, isWeb: true);

      await tapText(tester, l10n.authContinueWithGoogle);

      expect(auth.calls.single.sharedDevice, isFalse);
    });

    testWidgets('Google success opens Home', (tester) async {
      final l10n = await vi();
      final auth = FakeAuthService.signedOut();
      await pumpAuthApp(tester, auth: auth);

      await tapText(tester, l10n.authContinueWithGoogle);

      expect(auth.calls.single.method, FakeAuthMethod.google);
      await _expectHome(tester);
    });

    testWidgets('a cancelled Google sign-in stays on S1 without a message', (
      tester,
    ) async {
      final l10n = await vi();
      final auth = FakeAuthService.signedOut()
        ..errorFor = (_) => AuthError.cancelled;
      final reporter = RecordingErrorReporter();
      await pumpAuthApp(tester, auth: auth, reporter: reporter);

      await tapText(tester, l10n.authContinueWithGoogle);

      expect(pathOf(tester), AppRoutes.signIn);
      for (final message in [
        l10n.authUnknownError,
        l10n.authNetworkRequired,
        l10n.authWrongCredentials,
      ]) {
        expect(find.text(message), findsNothing);
      }
      expect(_button(tester, l10n.authContinueWithGoogle).enabled, isTrue);
      expect(reporter.recorded, isEmpty);
    });

    testWidgets('while Google runs, every button is off and it shows '
        'progress', (tester) async {
      final l10n = await vi();
      final auth = FakeAuthService.signedOut()..hold = Completer<void>();
      await pumpAuthApp(tester, auth: auth, isWeb: true);

      await tester.tap(find.text(l10n.authContinueWithGoogle));
      await tester.pump();

      expect(
        find.descendant(
          of: find.byType(FilledButton),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      for (final label in [
        l10n.authContinueWithGoogle,
        l10n.authSignInWithEmail,
        l10n.authCreateAccountWithEmail,
      ]) {
        expect(_enabled(tester, label), isFalse, reason: label);
      }
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).enabled,
        isNot(isTrue),
      );
      await tester.tap(find.text(l10n.authContinueWithGoogle));
      await tester.pump();
      expect(auth.calls, hasLength(1));

      auth.hold!.complete();
      await tester.pumpAndSettle();
      await _expectHome(tester);
    });

    testWidgets('offline: "Cần mạng để đăng nhập", and "Thử lại" runs Google '
        'again', (tester) async {
      final l10n = await vi();
      var offline = true;
      final auth = FakeAuthService.signedOut()
        ..errorFor = (_) => offline ? AuthError.networkRequired : null;
      await pumpAuthApp(tester, auth: auth);

      await tapText(tester, l10n.authContinueWithGoogle);

      expect(find.text(l10n.authNetworkRequired), findsOneWidget);
      expect(pathOf(tester), AppRoutes.signIn);

      offline = false;
      await tapText(tester, l10n.authTryAgain);

      expect(auth.calls.map((c) => c.method), [
        FakeAuthMethod.google,
        FakeAuthMethod.google,
      ]);
      await _expectHome(tester);
    });

    testWidgets('too many attempts: "Thử lại sau ít phút"', (tester) async {
      final l10n = await vi();
      final auth = FakeAuthService.signedOut()
        ..errorFor = (_) => AuthError.tooManyRequests;
      await pumpAuthApp(tester, auth: auth);

      await tapText(tester, l10n.authContinueWithGoogle);

      expect(find.text(l10n.authTooManyRequests), findsOneWidget);
    });

    testWidgets('an unknown error shows a plain message; the screen does '
        'not report it again (the adapter reports it with its code)', (
      tester,
    ) async {
      final l10n = await vi();
      final auth = FakeAuthService.signedOut()
        ..errorFor = (_) => AuthError.unknown;
      final reporter = RecordingErrorReporter();
      await pumpAuthApp(tester, auth: auth, reporter: reporter);

      await tapText(tester, l10n.authContinueWithGoogle);

      expect(find.text(l10n.authUnknownError), findsOneWidget);
      expect(reporter.recorded, isEmpty);
    });

    testWidgets('when Firebase did not start, S1 still shows and every way '
        'in fails plainly', (tester) async {
      final l10n = await vi();
      // No Firebase app exists in widget tests: the real adapter sees
      // `no-app`.
      final reporter = RecordingErrorReporter();
      await pumpAuthApp(
        tester,
        auth: FirebaseAuthService(reporter: reporter, isWeb: false),
        reporter: reporter,
      );

      expect(find.byType(SignInScreen), findsOneWidget);
      await tapText(tester, l10n.authContinueWithGoogle);

      expect(find.text(l10n.authUnknownError), findsOneWidget);
      expect(pathOf(tester), AppRoutes.signIn);
      // Reported once, by the adapter, with the code.
      final report = reporter.recorded.single;
      expect(report.reason, signInFailedReason);
      expect('${report.error}', 'SignInFailedError(google, no-app)');
    });
  });

  group('routing by sign-in state', () {
    testWidgets('the splash screen shows while the state loads', (
      tester,
    ) async {
      final auth = FakeAuthService.loading();
      await pumpAuthApp(tester, auth: auth, location: '/reports');

      expect(find.byType(SplashScreen), findsOneWidget);
      expect(routerOf(tester).state.uri.queryParameters['from'], '/reports');

      auth.emit(null);
      await tester.pumpAndSettle();

      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('a deep link while signed out opens S1, then Home after '
        'sign-in', (tester) async {
      final l10n = await vi();
      await pumpAuthApp(tester, location: '/reports');

      expect(pathOf(tester), AppRoutes.signIn);
      await tapText(tester, l10n.authContinueWithGoogle);

      await _expectHome(tester);
    });

    testWidgets('signed in at start, a deep link opens its screen', (
      tester,
    ) async {
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        location: '/reports',
      );

      expect(pathOf(tester), '/reports');
      final page = tester.widget<DestinationPage>(find.byType(DestinationPage));
      expect(page.destination, AppDestination.reports);
    });

    testWidgets('signed out elsewhere while on Sổ: back to S1', (tester) async {
      final auth = FakeAuthService.signedIn();
      await pumpAuthApp(tester, auth: auth, location: '/book');
      expect(pathOf(tester), '/book');

      auth.emit(null);
      await tester.pumpAndSettle();

      expect(pathOf(tester), AppRoutes.signIn);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('an unknown path while signed out opens S1 without a loop', (
      tester,
    ) async {
      await pumpAuthApp(tester, location: '/abc');

      expect(pathOf(tester), AppRoutes.signIn);
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a signed-in user opening a sign-in screen gets Home', (
      tester,
    ) async {
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        location: AppRoutes.signInEmail,
      );

      await _expectHome(tester);
    });
  });

  group('accessibility', () {
    testWidgets('S1 meets the tap target guidelines', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpAuthApp(tester, isWeb: true);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });

    for (final (name, locale) in [
      ('vi', const Locale('vi')),
      ('en', const Locale('en')),
    ]) {
      testWidgets('200% text at 360 does not overflow, with an error ($name)', (
        tester,
      ) async {
        final l10n = name == 'vi' ? await vi() : await en();
        final auth = FakeAuthService.signedOut()
          ..errorFor = (_) => AuthError.networkRequired;
        await pumpAuthApp(
          tester,
          auth: auth,
          isWeb: true,
          locale: locale,
          textScale: 2,
        );

        await tapText(tester, l10n.authContinueWithGoogle);

        expect(tester.takeException(), isNull);
        expect(find.text(l10n.authNetworkRequired), findsOneWidget);
      });
    }

    testWidgets('content is at most 480 wide and centred on a wide window', (
      tester,
    ) async {
      final l10n = await vi();
      await pumpAuthApp(tester, size: const Size(1280, 800));

      final button = tester.getRect(
        find.ancestor(
          of: find.text(l10n.authContinueWithGoogle),
          matching: find.byType(FilledButton),
        ),
      );
      expect(button.width, lessThanOrEqualTo(480));
      expect(button.center.dx, closeTo(640, 1));
    });
  });
}
