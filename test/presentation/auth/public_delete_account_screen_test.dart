import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/public_delete_account_screen.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/presentation/shell/app_shell.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_account_repository.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_local_data_repository.dart';
import '../../support/fake_members_repository.dart';

Finder _page() => find.byKey(const ValueKey('public-delete-account'));
Finder _start() => find.byKey(const ValueKey('public-delete-account-start'));
Finder _other() => find.byKey(const ValueKey('public-delete-account-other'));
Finder _google() => find.byKey(const ValueKey('public-delete-account-google'));
Finder _signIn() => find.byKey(const ValueKey('public-delete-account-sign-in'));
Finder _done() => find.byKey(const ValueKey('public-delete-account-done'));
Finder _again() => find.byKey(const ValueKey('public-delete-account-again'));
Finder _policy() => find.byKey(const ValueKey('public-delete-account-policy'));
Finder _step1() => find.byKey(const ValueKey('delete-account-step-1'));
Finder _step2() => find.byKey(const ValueKey('delete-account-step-2'));
Finder _goOn() => find.byKey(const ValueKey('delete-account-continue'));
Finder _confirm() => find.byKey(const ValueKey('delete-account-confirm'));

/// Every call of `routeInformationUpdated` to the engine (the browser
/// address), in order, from the app's router and from S8.
List<Map<Object?, Object?>> _recordAddressUpdates(WidgetTester tester) {
  final updates = <Map<Object?, Object?>>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.navigation,
    (call) async {
      final arguments = call.arguments;
      if (call.method == 'routeInformationUpdated' && arguments is Map) {
        updates.add(arguments);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.navigation,
      null,
    ),
  );
  return updates;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _signInWithEmail(
  WidgetTester tester,
  AppLocalizations l10n, {
  String email = 'lan@example.com',
  String password = 'secret-1',
}) async {
  await enterField(tester, l10n.authEmailLabel, email);
  await enterField(tester, l10n.authPasswordLabel, password);
  await _tap(tester, _signIn());
}

/// Deletes from S8 through both steps of S37.
Future<void> _deleteThroughSteps(WidgetTester tester) async {
  await _tap(tester, _start());
  expect(_step1(), findsOneWidget);
  await _tap(tester, _goOn());
  expect(_step2(), findsOneWidget);
  await _tap(tester, _confirm());
}

void _expectSignedOutForm(AppLocalizations l10n) {
  expect(_google(), findsOneWidget);
  expect(find.text(l10n.authContinueWithGoogle), findsOneWidget);
  expect(find.text(l10n.authEmailLabel), findsOneWidget);
  expect(find.text(l10n.authPasswordLabel), findsOneWidget);
  expect(find.text(l10n.authForgotPasswordLink), findsOneWidget);
  expect(_signIn(), findsOneWidget);
  expect(_start(), findsNothing);
  expect(_done(), findsNothing);
}

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  group('opening S8', () {
    testWidgets('signed out: one page with Google and the email form, no '
        'account creation, no navigation, no redirect to S1', (tester) async {
      await pumpAuthApp(tester, location: AppRoutes.deleteAccount);

      expect(pathOf(tester), AppRoutes.deleteAccount);
      expect(_page(), findsOneWidget);
      expect(find.text(vi.deleteAccountPageTitle), findsOneWidget);
      expect(find.text(vi.deleteAccountPageIntro), findsOneWidget);
      // The steps, what is deleted and what is kept, before signing in.
      expect(find.text(vi.deleteAccountPageHowTo), findsOneWidget);
      expect(find.text(vi.deleteUserAccountDeletedBody), findsOneWidget);
      expect(find.text(vi.deleteUserAccountKeptBody), findsOneWidget);
      expect(find.text(vi.settingsAboutPrivacyPolicy), findsOneWidget);
      _expectSignedOutForm(vi);
      expect(find.text(vi.authCreateAccountWithEmail), findsNothing);
      expect(find.byType(AppShell), findsNothing);
      expect(find.byType(AppBottomNav), findsNothing);
    });

    testWidgets('signed in without consent: stays on S8, signed in', (
      tester,
    ) async {
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        consent: FakeConsentRepository.none(),
        location: AppRoutes.deleteAccount,
      );

      expect(pathOf(tester), AppRoutes.deleteAccount);
      expect(
        find.text(vi.deleteAccountPageSignedInAs(testUser.email!)),
        findsOneWidget,
      );
      expect(_start(), findsOneWidget);
      expect(_other(), findsOneWidget);
      expect(_google(), findsNothing);
    });

    testWidgets('signed in without a household: stays on S8, signed in', (
      tester,
    ) async {
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        households: FakeHouseholdRepository.none(),
        location: AppRoutes.deleteAccount,
      );

      expect(pathOf(tester), AppRoutes.deleteAccount);
      expect(_start(), findsOneWidget);
    });

    testWidgets('signed in with consent and a household: stays on S8, not '
        'Home', (tester) async {
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        location: AppRoutes.deleteAccount,
      );

      expect(pathOf(tester), AppRoutes.deleteAccount);
      expect(find.byType(AppShell), findsNothing);
      expect(_start(), findsOneWidget);
    });

    testWidgets('an account without an email shows its name; without either, '
        'no line', (tester) async {
      final auth = FakeAuthService.signedIn(
        const AuthUser(uid: 'u-name', displayName: 'Lan'),
      );
      await pumpAuthApp(tester, auth: auth, location: AppRoutes.deleteAccount);
      expect(find.text(vi.deleteAccountPageSignedInAs('Lan')), findsOneWidget);

      auth.emit(const AuthUser(uid: 'u-none'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(vi.deleteAccountPageSignedInAs('').trim()),
        findsNothing,
      );
      expect(_start(), findsOneWidget);
    });

    testWidgets('while the sign-in state loads: a progress ring only', (
      tester,
    ) async {
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.loading(),
        location: AppRoutes.deleteAccount,
        settle: false,
      );
      await tester.pump();

      expect(pathOf(tester), AppRoutes.deleteAccount);
      expect(
        find.descendant(
          of: _page(),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(_google(), findsNothing);
      expect(_start(), findsNothing);
    });

    testWidgets('/delete-account/done signed out: the account is deleted', (
      tester,
    ) async {
      await pumpAuthApp(tester, location: AppRoutes.deleteAccountDone);

      expect(pathOf(tester), AppRoutes.deleteAccountDone);
      expect(_done(), findsOneWidget);
      expect(find.text(vi.deleteAccountPageDeletedTitle), findsOneWidget);
      expect(find.text(vi.deleteAccountPageDeletedBody), findsOneWidget);
      expect(_start(), findsNothing);
      expect(_google(), findsNothing);
    });

    testWidgets('"Xoá một tài khoản khác" on /delete-account/done opens the '
        'sign-in on /delete-account', (tester) async {
      await pumpAuthApp(tester, location: AppRoutes.deleteAccountDone);
      expect(find.text(vi.deleteAccountPageDeleteAnother), findsOneWidget);

      await _tap(tester, _again());

      expect(pathOf(tester), AppRoutes.deleteAccount);
      expect(_done(), findsNothing);
      _expectSignedOutForm(vi);
    });

    testWidgets('/delete-account/done signed in: the signed-in page', (
      tester,
    ) async {
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        location: AppRoutes.deleteAccountDone,
      );

      expect(_done(), findsNothing);
      expect(_start(), findsOneWidget);
    });
  });

  group('signing in on S8', () {
    testWidgets('email: signs in on the page and stays; on web the session '
        'is for a shared computer', (tester) async {
      final auth = FakeAuthService.signedOut();
      await pumpAuthApp(
        tester,
        auth: auth,
        isWeb: true,
        location: AppRoutes.deleteAccount,
      );

      await _signInWithEmail(tester, vi);

      expect(auth.calls.single.method, FakeAuthMethod.email);
      expect(auth.calls.single.email, 'lan@example.com');
      expect(auth.calls.single.sharedDevice, isTrue);
      expect(pathOf(tester), AppRoutes.deleteAccount);
      expect(_start(), findsOneWidget);
    });

    testWidgets('on Android the session is not a shared-computer one', (
      tester,
    ) async {
      final auth = FakeAuthService.signedOut();
      await pumpAuthApp(tester, auth: auth, location: AppRoutes.deleteAccount);

      await _tap(tester, _google());

      expect(auth.calls.single.method, FakeAuthMethod.google);
      expect(auth.calls.single.sharedDevice, isFalse);
      expect(_start(), findsOneWidget);
    });

    testWidgets('wrong email or password (or a deleted email account): "Email '
        'hoặc mật khẩu không đúng", the password is cleared', (tester) async {
      final auth = FakeAuthService.signedOut()
        ..errorFor = (_) => AuthError.wrongCredentials;
      await pumpAuthApp(tester, auth: auth, location: AppRoutes.deleteAccount);

      await _signInWithEmail(tester, vi);

      expect(find.text(vi.authWrongCredentials), findsOneWidget);
      expect(find.text('lan@example.com'), findsOneWidget);
      expect(find.text('secret-1'), findsNothing);
      _expectSignedOutForm(vi);
    });

    testWidgets('offline: "Cần mạng để đăng nhập" with "Thử lại", which runs '
        'the same sign-in again', (tester) async {
      final auth = FakeAuthService.signedOut()
        ..errorFor = (_) => AuthError.networkRequired;
      await pumpAuthApp(tester, auth: auth, location: AppRoutes.deleteAccount);

      await _signInWithEmail(tester, vi);
      expect(find.text(vi.authNetworkRequired), findsOneWidget);
      expect(find.text(vi.authTryAgain), findsOneWidget);

      auth.errorFor = (_) => null;
      await tapText(tester, vi.authTryAgain);

      expect(auth.calls, hasLength(2));
      expect(auth.calls.last.method, FakeAuthMethod.email);
      expect(auth.calls.last.email, 'lan@example.com');
      expect(auth.calls.last.password, 'secret-1');
      expect(_start(), findsOneWidget);
    });

    testWidgets('Google offline: "Thử lại" runs Google again', (tester) async {
      final auth = FakeAuthService.signedOut()
        ..errorFor = (_) => AuthError.networkRequired;
      await pumpAuthApp(tester, auth: auth, location: AppRoutes.deleteAccount);

      await _tap(tester, _google());
      expect(find.text(vi.authNetworkRequired), findsOneWidget);

      auth.errorFor = (_) => null;
      await tapText(tester, vi.authTryAgain);

      expect(auth.calls.map((call) => call.method), [
        FakeAuthMethod.google,
        FakeAuthMethod.google,
      ]);
      expect(_start(), findsOneWidget);
    });

    testWidgets('"Quên mật khẩu?" opens the reset screen with the email', (
      tester,
    ) async {
      await pumpAuthApp(tester, location: AppRoutes.deleteAccount);

      await enterField(tester, vi.authEmailLabel, 'lan@example.com');
      await tapText(tester, vi.authForgotPasswordLink);

      expect(pathOf(tester), AppRoutes.signInReset);
      expect(find.text('lan@example.com'), findsOneWidget);
    });
  });

  group('deleting from S8', () {
    testWidgets('email sign-in, "Xoá tài khoản", both steps: deleteAccount '
        'once, then "Tài khoản này đã được xoá" on S8; the address is not '
        'touched off the web', (tester) async {
      final updates = _recordAddressUpdates(tester);
      final account = FakeAccountRepository();
      final localData = FakeLocalDataRepository();
      await pumpAuthApp(
        tester,
        account: account,
        localData: localData,
        location: AppRoutes.deleteAccount,
      );
      await _signInWithEmail(tester, vi);

      await _deleteThroughSteps(tester);

      expect(account.calls, [<String, String>{}]);
      expect(localData.clears, 1);
      expect(_step2(), findsNothing);
      expect(pathOf(tester), AppRoutes.deleteAccount);
      expect(_done(), findsOneWidget);
      expect(find.text(vi.deleteAccountPageDeletedTitle), findsOneWidget);
      expect(_start(), findsNothing);
      expect(_google(), findsNothing);
      expect(
        updates.map((update) => update['uri']),
        isNot(contains(AppRoutes.deleteAccountDone)),
      );

      // "Xoá một tài khoản khác" brings the sign-in back on the same page.
      await _tap(tester, _again());
      expect(pathOf(tester), AppRoutes.deleteAccount);
      expect(_done(), findsNothing);
      _expectSignedOutForm(vi);
    });

    testWidgets('on web, the address becomes /delete-account/done before the '
        'page reloads', (tester) async {
      final updates = _recordAddressUpdates(tester);
      final account = FakeAccountRepository();
      var reloads = 0;
      Map<Object?, Object?>? lastAtReload;
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        account: account,
        pageReloader: () {
          reloads++;
          lastAtReload = updates.lastOrNull;
        },
        isWeb: true,
        location: AppRoutes.deleteAccount,
      );

      await _deleteThroughSteps(tester);

      expect(account.calls, hasLength(1));
      expect(reloads, 1);
      expect(lastAtReload?['uri'], AppRoutes.deleteAccountDone);
      expect(lastAtReload?['replace'], isTrue);
      // Nothing reports another address afterwards either.
      expect(updates.last['uri'], AppRoutes.deleteAccountDone);
      expect(_done(), findsOneWidget);
    });

    testWidgets('offline: "Cần mạng để xoá tài khoản." with "Thử lại", still '
        'signed in; "Thử lại" deletes', (tester) async {
      final account = FakeAccountRepository()
        ..result = (call) =>
            call == 1 ? const Err(NetworkRequiredFailure()) : const Ok(null);
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        account: account,
        location: AppRoutes.deleteAccount,
      );

      await _deleteThroughSteps(tester);

      expect(find.text(vi.deleteUserAccountNetworkRequired), findsOneWidget);
      expect(_start(), findsOneWidget);
      expect(_done(), findsNothing);

      await tester.tap(find.text(vi.authTryAgain));
      await tester.pumpAndSettle();

      expect(account.calls, hasLength(2));
      expect(_done(), findsOneWidget);
      expect(pathOf(tester), AppRoutes.deleteAccount);
    });

    testWidgets('an account with the tombstone: the deletion continues by '
        'itself and S8 says the account is deleted', (tester) async {
      final account = FakeAccountRepository(deleted: true);
      await pumpAuthApp(
        tester,
        account: account,
        location: AppRoutes.deleteAccount,
      );

      await _signInWithEmail(tester, vi);

      expect(account.calls, [<String, String>{}]);
      expect(_step1(), findsNothing);
      expect(_done(), findsOneWidget);
      expect(pathOf(tester), AppRoutes.deleteAccount);
    });

    testWidgets('"Dùng tài khoản khác" signs out through S36 and stays on '
        'S8', (tester) async {
      final auth = FakeAuthService.signedIn();
      await pumpAuthApp(tester, auth: auth, location: AppRoutes.deleteAccount);

      await _tap(tester, _other());
      expect(find.text(vi.signOutTitle), findsOneWidget);
      await tapText(tester, vi.signOutAction);

      expect(auth.calls.single.method, FakeAuthMethod.signOut);
      expect(pathOf(tester), AppRoutes.deleteAccount);
      _expectSignedOutForm(vi);
    });

    testWidgets('the privacy policy link opens the page of the web app', (
      tester,
    ) async {
      final opened = <Uri>[];
      await pumpAuthApp(
        tester,
        location: AppRoutes.deleteAccount,
        linkOpener: (uri) async {
          opened.add(uri);
          return true;
        },
      );

      await _tap(tester, _policy());

      expect(opened, [testInviteOrigin.resolve('/privacy/')]);
    });
  });

  group('a Google sign-in that creates an account', () {
    testWidgets('is deleted at once, without the dialogs', (tester) async {
      final account = FakeAccountRepository();
      final auth = FakeAuthService.signedOut()
        ..createsAccount = ((call) => call.method == FakeAuthMethod.google);
      await pumpAuthApp(
        tester,
        auth: auth,
        account: account,
        location: AppRoutes.deleteAccount,
      );

      await _tap(tester, _google());

      expect(account.calls, [<String, String>{}]);
      expect(_step1(), findsNothing);
      expect(_step2(), findsNothing);
      expect(_done(), findsOneWidget);
      expect(pathOf(tester), AppRoutes.deleteAccount);
      expect(auth.calls.last.method, FakeAuthMethod.signOut);
    });

    testWidgets("created on 'Thử lại' after a failed Google sign-in: deleted "
        'at once', (tester) async {
      final account = FakeAccountRepository();
      final auth = FakeAuthService.signedOut()
        ..errorFor = ((_) => AuthError.networkRequired)
        ..createsAccount = ((_) => true);
      await pumpAuthApp(
        tester,
        auth: auth,
        account: account,
        location: AppRoutes.deleteAccount,
      );

      await _tap(tester, _google());
      expect(find.text(vi.authNetworkRequired), findsOneWidget);
      expect(account.calls, isEmpty);

      auth.errorFor = (_) => null;
      await tapText(tester, vi.authTryAgain);

      expect(account.calls, [<String, String>{}]);
      expect(_step1(), findsNothing);
      expect(_done(), findsOneWidget);
    });

    testWidgets('an account that already existed is not deleted', (
      tester,
    ) async {
      final account = FakeAccountRepository();
      await pumpAuthApp(
        tester,
        account: account,
        location: AppRoutes.deleteAccount,
      );

      await _tap(tester, _google());

      expect(account.calls, isEmpty);
      expect(_start(), findsOneWidget);
    });

    testWidgets('offline: stays signed in with "Cần mạng để xoá tài khoản." '
        'and "Thử lại", which deletes it', (tester) async {
      final account = FakeAccountRepository()
        ..result = (call) =>
            call == 1 ? const Err(NetworkRequiredFailure()) : const Ok(null);
      final auth = FakeAuthService.signedOut()..createsAccount = ((_) => true);
      await pumpAuthApp(
        tester,
        auth: auth,
        account: account,
        location: AppRoutes.deleteAccount,
      );

      await _tap(tester, _google());

      expect(find.text(vi.deleteUserAccountNetworkRequired), findsOneWidget);
      expect(_start(), findsOneWidget);
      expect(_done(), findsNothing);

      await tester.tap(find.text(vi.authTryAgain));
      await tester.pumpAndSettle();

      expect(account.calls, [<String, String>{}, <String, String>{}]);
      expect(_done(), findsOneWidget);
    });

    testWidgets('another failure shows its message without "Thử lại"; the '
        'delete button still works', (tester) async {
      final account = FakeAccountRepository()
        ..result = (call) =>
            call == 1 ? const Err(ConflictFailure()) : const Ok(null);
      final auth = FakeAuthService.signedOut()..createsAccount = ((_) => true);
      await pumpAuthApp(
        tester,
        auth: auth,
        account: account,
        location: AppRoutes.deleteAccount,
      );

      await _tap(tester, _google());

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text(vi.authTryAgain), findsNothing);
      expect(_start(), findsOneWidget);

      await _deleteThroughSteps(tester);

      expect(account.calls, hasLength(2));
      expect(_done(), findsOneWidget);
    });
  });

  group('accessibility', () {
    for (final locale in const [Locale('vi'), Locale('en')]) {
      testWidgets('200% text at 360 in $locale: every state fits and its '
          'buttons scroll into view', (tester) async {
        final l10n = locale.languageCode == 'en' ? en : vi;
        final auth = FakeAuthService.signedOut()
          ..errorFor = (call) => call.method == FakeAuthMethod.email
              ? AuthError.networkRequired
              : null;
        await pumpAuthApp(
          tester,
          auth: auth,
          locale: locale,
          textScale: 2,
          location: AppRoutes.deleteAccount,
        );
        expect(tester.takeException(), isNull);

        await _signInWithEmail(tester, l10n);
        expect(tester.takeException(), isNull);
        expect(find.text(l10n.authNetworkRequired), findsOneWidget);
        await tester.ensureVisible(_signIn());
        expect(_signIn().hitTestable(), findsOneWidget);
        await tester.ensureVisible(_policy());
        expect(_policy().hitTestable(), findsOneWidget);

        await _tap(tester, _google());
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(_start());
        expect(_start().hitTestable(), findsOneWidget);
        await tester.ensureVisible(_other());
        expect(_other().hitTestable(), findsOneWidget);

        await _deleteThroughSteps(tester);
        expect(tester.takeException(), isNull);
        expect(_done(), findsOneWidget);
      });
    }

    testWidgets('"Tài khoản này đã được xoá" is announced when it appears', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpAuthApp(tester, location: AppRoutes.deleteAccountDone);

      expect(
        tester.getSemantics(find.text(vi.deleteAccountPageDeletedTitle)),
        isSemantics(
          label: vi.deleteAccountPageDeletedTitle,
          isLiveRegion: true,
          isHeader: true,
        ),
      );
      expect(find.byType(PublicDeleteAccountScreen), findsOneWidget);
      semantics.dispose();
    });
  });
}
