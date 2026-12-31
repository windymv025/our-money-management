import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/create_account_screen.dart';
import 'package:our_money/presentation/auth/email_sign_in_screen.dart';
import 'package:our_money/presentation/auth/reset_password_screen.dart';
import 'package:our_money/presentation/auth/sign_in_screen.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/shell/app_shell.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_error_reporter.dart';

const String _email = 'lan@example.com';
const String _password = 'secret-pass-1';

TextField _field(WidgetTester tester, String label) =>
    tester.widget<TextField>(fieldLabelled(label));

void main() {
  group('email sign-in', () {
    Future<(FakeAuthService, AppLocalizations)> open(
      WidgetTester tester, {
      AuthError? Function(FakeAuthCall)? errorFor,
      RecordingErrorReporter? reporter,
      Locale locale = const Locale('vi'),
      double textScale = 1,
    }) async {
      final l10n = locale.languageCode == 'vi' ? await vi() : await en();
      final auth = FakeAuthService.signedOut();
      if (errorFor != null) auth.errorFor = errorFor;
      await pumpAuthApp(
        tester,
        auth: auth,
        reporter: reporter,
        locale: locale,
        textScale: textScale,
      );
      await tapText(tester, l10n.authSignInWithEmail);
      return (auth, l10n);
    }

    Future<void> submit(WidgetTester tester, AppLocalizations l10n) async {
      await enterField(tester, l10n.authEmailLabel, ' $_email ');
      await enterField(tester, l10n.authPasswordLabel, _password);
      await tapText(tester, l10n.authSignIn);
    }

    testWidgets('opens from S1 with a back button that returns to S1', (
      tester,
    ) async {
      final (_, l10n) = await open(tester);

      expect(pathOf(tester), AppRoutes.signInEmail);
      expect(find.byType(EmailSignInScreen), findsOneWidget);
      expect(find.text(l10n.authSignInWithEmail), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(pathOf(tester), AppRoutes.signIn);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('right email and password open Home', (tester) async {
      final (auth, l10n) = await open(tester);

      await submit(tester, l10n);

      final call = auth.calls.single;
      expect(call.method, FakeAuthMethod.email);
      expect(call.email, _email);
      expect(call.password, _password);
      expect(pathOf(tester), AppRoutes.home);
      expect(find.byType(AppShell), findsOneWidget);
    });

    testWidgets('a wrong password or an unknown email: one message, the '
        'email stays, the password is cleared', (tester) async {
      final (auth, l10n) = await open(
        tester,
        errorFor: (_) => AuthError.wrongCredentials,
      );

      await submit(tester, l10n);

      expect(find.text(l10n.authWrongCredentials), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text(l10n.authWrongCredentials),
          matching: find.byType(FieldError),
        ),
        findsOneWidget,
      );
      expect(_field(tester, l10n.authEmailLabel).controller!.text, ' $_email ');
      expect(_field(tester, l10n.authPasswordLabel).controller!.text, isEmpty);
      expect(pathOf(tester), AppRoutes.signInEmail);
      expect(auth.calls, hasLength(1));
    });

    testWidgets('too many attempts: "Thử lại sau ít phút"', (tester) async {
      final (_, l10n) = await open(
        tester,
        errorFor: (_) => AuthError.tooManyRequests,
      );

      await submit(tester, l10n);

      expect(find.text(l10n.authTooManyRequests), findsOneWidget);
    });

    testWidgets('empty fields are checked on the device', (tester) async {
      final (auth, l10n) = await open(tester);

      await tapText(tester, l10n.authSignIn);

      expect(find.text(l10n.authEmailInvalid), findsOneWidget);
      expect(find.text(l10n.authPasswordRequired), findsOneWidget);
      expect(auth.calls, isEmpty);
    });

    testWidgets('offline: "Thử lại" signs in again with the same input', (
      tester,
    ) async {
      var offline = true;
      final (auth, l10n) = await open(
        tester,
        errorFor: (_) => offline ? AuthError.networkRequired : null,
      );

      await submit(tester, l10n);
      expect(find.text(l10n.authNetworkRequired), findsOneWidget);

      offline = false;
      await tapText(tester, l10n.authTryAgain);

      expect(auth.calls, hasLength(2));
      expect(auth.calls.last.method, FakeAuthMethod.email);
      expect(auth.calls.last.email, _email);
      expect(auth.calls.last.password, _password);
      expect(pathOf(tester), AppRoutes.home);
    });

    testWidgets('an unknown error shows a plain message and the screen '
        'reports nothing itself', (tester) async {
      final reporter = RecordingErrorReporter();
      final (_, l10n) = await open(
        tester,
        errorFor: (_) => AuthError.unknown,
        reporter: reporter,
      );

      await submit(tester, l10n);

      expect(find.text(l10n.authUnknownError), findsOneWidget);
      // The adapter reports it with the Firebase code only (see
      // firebase_auth_service_test.dart); no second report from the screen.
      expect(reporter.recorded, isEmpty);
    });

    testWidgets('editing a field clears "Email hoặc mật khẩu không đúng"', (
      tester,
    ) async {
      var wrong = true;
      final (auth, l10n) = await open(
        tester,
        errorFor: (_) => wrong ? AuthError.wrongCredentials : null,
      );

      await submit(tester, l10n);
      expect(find.text(l10n.authWrongCredentials), findsOneWidget);

      await enterField(tester, l10n.authEmailLabel, 'lan2@example.com');
      await tester.pumpAndSettle();
      expect(find.text(l10n.authWrongCredentials), findsNothing);

      await submit(tester, l10n);
      expect(find.text(l10n.authWrongCredentials), findsOneWidget);

      await enterField(tester, l10n.authPasswordLabel, 'x');
      await tester.pumpAndSettle();
      expect(find.text(l10n.authWrongCredentials), findsNothing);

      wrong = false;
      await submit(tester, l10n);
      expect(auth.calls, hasLength(3));
      expect(pathOf(tester), AppRoutes.home);
    });

    testWidgets('the fields allow autofill and paste, without autocorrect', (
      tester,
    ) async {
      final (_, l10n) = await open(tester);

      expect(find.byType(AutofillGroup), findsOneWidget);
      final email = _field(tester, l10n.authEmailLabel);
      expect(email.autofillHints, [AutofillHints.email]);
      expect(email.keyboardType, TextInputType.emailAddress);
      final password = _field(tester, l10n.authPasswordLabel);
      expect(password.autofillHints, [AutofillHints.password]);
      for (final field in [email, password]) {
        expect(field.autocorrect, isFalse);
        expect(field.enableSuggestions, isFalse);
        expect(field.enableInteractiveSelection, isNot(isFalse));
      }
    });

    testWidgets('the password can be shown and hidden again', (tester) async {
      final (_, l10n) = await open(tester);
      final semantics = tester.ensureSemantics();

      final toggle = find.descendant(
        of: fieldLabelled(l10n.authPasswordLabel),
        matching: find.byType(IconButton),
      );
      expect(_field(tester, l10n.authPasswordLabel).obscureText, isTrue);
      expect(
        tester.getSemantics(toggle),
        isSemantics(tooltip: l10n.authShowPassword, isButton: true),
      );

      await tester.tap(find.byTooltip(l10n.authShowPassword));
      await tester.pumpAndSettle();

      expect(_field(tester, l10n.authPasswordLabel).obscureText, isFalse);
      expect(
        tester.getSemantics(toggle),
        isSemantics(tooltip: l10n.authHidePassword, isButton: true),
      );

      await tester.tap(find.byTooltip(l10n.authHidePassword));
      await tester.pumpAndSettle();

      expect(_field(tester, l10n.authPasswordLabel).obscureText, isTrue);
      semantics.dispose();
    });

    testWidgets('"Quên mật khẩu?" opens the reset screen with the email', (
      tester,
    ) async {
      final (_, l10n) = await open(tester);
      await enterField(tester, l10n.authEmailLabel, _email);

      await tapText(tester, l10n.authForgotPasswordLink);

      expect(pathOf(tester), AppRoutes.signInReset);
      expect(find.byType(ResetPasswordScreen), findsOneWidget);
      expect(_field(tester, l10n.authEmailLabel).controller!.text, _email);
      // The email never goes into the URL.
      expect(routerOf(tester).state.uri.toString(), isNot(contains('lan')));
    });

    for (final (name, locale) in [
      ('vi', const Locale('vi')),
      ('en', const Locale('en')),
    ]) {
      testWidgets('200% text at 360 does not overflow ($name)', (tester) async {
        final (_, l10n) = await open(
          tester,
          errorFor: (_) => AuthError.networkRequired,
          locale: locale,
          textScale: 2,
        );

        await submit(tester, l10n);

        expect(tester.takeException(), isNull);
        expect(find.text(l10n.authNetworkRequired), findsOneWidget);
      });
    }

    testWidgets('meets the tap target guidelines', (tester) async {
      await open(tester);
      final semantics = tester.ensureSemantics();

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });
  });

  group('create account', () {
    Future<(FakeAuthService, AppLocalizations)> open(
      WidgetTester tester, {
      AuthError? Function(FakeAuthCall)? errorFor,
      Locale locale = const Locale('vi'),
      double textScale = 1,
    }) async {
      final l10n = locale.languageCode == 'vi' ? await vi() : await en();
      final auth = FakeAuthService.signedOut();
      if (errorFor != null) auth.errorFor = errorFor;
      await pumpAuthApp(
        tester,
        auth: auth,
        locale: locale,
        textScale: textScale,
      );
      await tapText(tester, l10n.authCreateAccountWithEmail);
      return (auth, l10n);
    }

    Future<void> submit(
      WidgetTester tester,
      AppLocalizations l10n, {
      String email = _email,
      String password = '12345678',
    }) async {
      await enterField(tester, l10n.authEmailLabel, email);
      await enterField(tester, l10n.authPasswordLabel, password);
      await tapText(tester, l10n.authCreateAccount);
    }

    testWidgets('the length rule shows before typing; new-password '
        'autofill', (tester) async {
      final (_, l10n) = await open(tester);

      expect(pathOf(tester), AppRoutes.signInCreate);
      expect(find.byType(CreateAccountScreen), findsOneWidget);
      expect(find.text(l10n.authPasswordHelper), findsOneWidget);
      final password = _field(tester, l10n.authPasswordLabel);
      expect(password.autofillHints, [AutofillHints.newPassword]);
      expect(password.autocorrect, isFalse);
      expect(password.enableSuggestions, isFalse);
      expect(find.byType(BackButton), findsOneWidget);
    });

    testWidgets('a new email and an 8-character password create the account '
        'and open Home', (tester) async {
      final (auth, l10n) = await open(tester);

      await submit(tester, l10n);

      final call = auth.calls.single;
      expect(call.method, FakeAuthMethod.create);
      expect(call.email, _email);
      expect(call.password, '12345678');
      expect(pathOf(tester), AppRoutes.home);
      expect(find.byType(BookBody), findsOneWidget);
    });

    testWidgets('a 7-character password is refused on the device', (
      tester,
    ) async {
      final (auth, l10n) = await open(tester);

      await submit(tester, l10n, password: '1234567');

      expect(find.text(l10n.authPasswordTooShort), findsOneWidget);
      expect(auth.calls, isEmpty);
    });

    testWidgets('an email without @ is refused on the device', (tester) async {
      final (auth, l10n) = await open(tester);

      await submit(tester, l10n, email: 'lan.example.com');

      expect(find.text(l10n.authEmailInvalid), findsOneWidget);
      expect(auth.calls, isEmpty);
    });

    testWidgets('an email the server finds invalid shows at the email field', (
      tester,
    ) async {
      final (_, l10n) = await open(
        tester,
        errorFor: (_) => AuthError.invalidEmail,
      );

      await submit(tester, l10n, email: 'lan@example');

      final error = find.text(l10n.authEmailInvalid);
      expect(error, findsOneWidget);
      expect(
        find.ancestor(
          of: error,
          matching: find.byWidget(_field(tester, l10n.authEmailLabel)),
        ),
        findsOneWidget,
      );
    });

    for (final (error, field, fixedValue) in [
      (AuthError.invalidEmail, 'email', 'lan@example.com'),
      (AuthError.weakPassword, 'password', 'a-stronger-pass'),
    ]) {
      testWidgets('a server ${error.name} clears when the $field changes, '
          'then the account can be created', (tester) async {
        var serverError = true;
        final (auth, l10n) = await open(
          tester,
          errorFor: (_) => serverError ? error : null,
        );
        final message = error == AuthError.invalidEmail
            ? l10n.authEmailInvalid
            : l10n.authPasswordTooShort;
        final label = field == 'email'
            ? l10n.authEmailLabel
            : l10n.authPasswordLabel;

        await submit(tester, l10n, email: 'lan@example');
        expect(find.text(message), findsOneWidget);
        expect(auth.calls, hasLength(1));

        serverError = false;
        await enterField(tester, label, fixedValue);
        await tester.pumpAndSettle();
        expect(find.text(message), findsNothing);

        await tapText(tester, l10n.authCreateAccount);

        expect(auth.calls, hasLength(2));
        expect(auth.calls.last.method, FakeAuthMethod.create);
        expect(pathOf(tester), AppRoutes.home);
      });
    }

    testWidgets('an email that has an account offers sign-in and password '
        'reset, each with the email filled in', (tester) async {
      final (auth, l10n) = await open(
        tester,
        errorFor: (_) => AuthError.emailAlreadyInUse,
      );

      await submit(tester, l10n);

      expect(find.text(l10n.authEmailAlreadyInUse), findsOneWidget);
      await tapText(tester, l10n.authSignIn);
      expect(pathOf(tester), AppRoutes.signInEmail);
      expect(_field(tester, l10n.authEmailLabel).controller!.text, _email);
      expect(find.text(l10n.authEmailAlreadyInUse), findsNothing);

      routerOf(tester).go(AppRoutes.signInCreate);
      await tester.pumpAndSettle();
      await submit(tester, l10n);
      await tapText(tester, l10n.authForgotPasswordTitle);
      expect(pathOf(tester), AppRoutes.signInReset);
      expect(_field(tester, l10n.authEmailLabel).controller!.text, _email);
      expect(
        auth.calls.map((c) => c.method),
        everyElement(FakeAuthMethod.create),
      );
    });

    testWidgets('offline: "Thử lại" creates the account again', (tester) async {
      var offline = true;
      final (auth, l10n) = await open(
        tester,
        errorFor: (_) => offline ? AuthError.networkRequired : null,
      );

      await submit(tester, l10n);
      expect(find.text(l10n.authNetworkRequired), findsOneWidget);

      offline = false;
      await tapText(tester, l10n.authTryAgain);

      expect(auth.calls.map((c) => c.method), [
        FakeAuthMethod.create,
        FakeAuthMethod.create,
      ]);
      expect(pathOf(tester), AppRoutes.home);
    });

    for (final (name, locale) in [
      ('vi', const Locale('vi')),
      ('en', const Locale('en')),
    ]) {
      testWidgets('200% text at 360 does not overflow ($name)', (tester) async {
        final (_, l10n) = await open(
          tester,
          errorFor: (_) => AuthError.emailAlreadyInUse,
          locale: locale,
          textScale: 2,
        );

        await submit(tester, l10n);

        expect(tester.takeException(), isNull);
        expect(find.text(l10n.authEmailAlreadyInUse), findsOneWidget);
      });
    }

    testWidgets('meets the tap target guidelines', (tester) async {
      final (_, l10n) = await open(
        tester,
        errorFor: (_) => AuthError.emailAlreadyInUse,
      );
      await submit(tester, l10n);
      final semantics = tester.ensureSemantics();

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });
  });

  group('password reset', () {
    Future<(FakeAuthService, AppLocalizations)> open(
      WidgetTester tester, {
      AuthError? Function(FakeAuthCall)? errorFor,
      Locale locale = const Locale('vi'),
      double textScale = 1,
    }) async {
      final l10n = locale.languageCode == 'vi' ? await vi() : await en();
      final auth = FakeAuthService.signedOut();
      if (errorFor != null) auth.errorFor = errorFor;
      await pumpAuthApp(
        tester,
        auth: auth,
        locale: locale,
        textScale: textScale,
      );
      await tapText(tester, l10n.authSignInWithEmail);
      await tapText(tester, l10n.authForgotPasswordLink);
      return (auth, l10n);
    }

    testWidgets('any email gets the same answer and a way back to S1', (
      tester,
    ) async {
      final (auth, l10n) = await open(tester);

      expect(find.text(l10n.authForgotPasswordTitle), findsOneWidget);
      await enterField(tester, l10n.authEmailLabel, 'nobody@example.com ');
      await tapText(tester, l10n.authSendResetLink);

      expect(auth.calls.single.method, FakeAuthMethod.reset);
      expect(auth.calls.single.email, 'nobody@example.com');
      expect(find.text(l10n.authResetLinkSent), findsOneWidget);

      await tapText(tester, l10n.authBackToSignIn);

      expect(pathOf(tester), AppRoutes.signIn);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('an empty email is refused on the device', (tester) async {
      final (auth, l10n) = await open(tester);

      await tapText(tester, l10n.authSendResetLink);

      expect(find.text(l10n.authEmailInvalid), findsOneWidget);
      expect(auth.calls, isEmpty);
    });

    testWidgets('offline: "Thử lại" sends again', (tester) async {
      var offline = true;
      final (auth, l10n) = await open(
        tester,
        errorFor: (_) => offline ? AuthError.networkRequired : null,
      );
      await enterField(tester, l10n.authEmailLabel, _email);

      await tapText(tester, l10n.authSendResetLink);
      expect(find.text(l10n.authNetworkRequired), findsOneWidget);
      expect(find.text(l10n.authResetLinkSent), findsNothing);

      offline = false;
      await tapText(tester, l10n.authTryAgain);

      expect(auth.calls.map((c) => c.method), [
        FakeAuthMethod.reset,
        FakeAuthMethod.reset,
      ]);
      expect(find.text(l10n.authResetLinkSent), findsOneWidget);
    });

    testWidgets('offline, then editing the email clears the error and the '
        'next send goes to the new email', (tester) async {
      var offline = true;
      final (auth, l10n) = await open(
        tester,
        errorFor: (_) => offline ? AuthError.networkRequired : null,
      );
      await enterField(tester, l10n.authEmailLabel, _email);
      await tapText(tester, l10n.authSendResetLink);
      expect(find.text(l10n.authNetworkRequired), findsOneWidget);

      offline = false;
      await enterField(tester, l10n.authEmailLabel, 'lan2@example.com');
      await tester.pumpAndSettle();
      expect(find.text(l10n.authNetworkRequired), findsNothing);
      expect(find.text(l10n.authTryAgain), findsNothing);

      await tapText(tester, l10n.authSendResetLink);

      expect(auth.calls, hasLength(2));
      expect(auth.calls.last.method, FakeAuthMethod.reset);
      expect(auth.calls.last.email, 'lan2@example.com');
      expect(find.text(l10n.authResetLinkSent), findsOneWidget);
    });

    testWidgets('rate limited: "Thử lại sau ít phút"', (tester) async {
      final (_, l10n) = await open(
        tester,
        errorFor: (_) => AuthError.tooManyRequests,
      );
      await enterField(tester, l10n.authEmailLabel, _email);

      await tapText(tester, l10n.authSendResetLink);

      expect(find.text(l10n.authTooManyRequests), findsOneWidget);
    });

    for (final (name, locale) in [
      ('vi', const Locale('vi')),
      ('en', const Locale('en')),
    ]) {
      testWidgets('200% text at 360 does not overflow ($name)', (tester) async {
        final (_, l10n) = await open(tester, locale: locale, textScale: 2);
        await enterField(tester, l10n.authEmailLabel, _email);

        await tapText(tester, l10n.authSendResetLink);

        expect(tester.takeException(), isNull);
        expect(find.text(l10n.authResetLinkSent), findsOneWidget);
      });
    }

    testWidgets('meets the tap target guidelines', (tester) async {
      await open(tester);
      final semantics = tester.ensureSemantics();

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });
  });
}
