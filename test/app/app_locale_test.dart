import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/sign_in_screen.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';

import '../support/auth_harness.dart';
import '../support/fake_auth_service.dart';
import '../support/fake_user_settings_repository.dart';
import '../support/theme_harness.dart';

/// Pumps the app signed out on a device with [locales].
Future<void> _pumpSignedOut(
  WidgetTester tester,
  List<Locale> locales, {
  FakeAuthService? auth,
}) async {
  setUpTestView(tester, size: const Size(360, 800), locales: locales);
  await tester.pumpWidget(appWithAuth(auth ?? FakeAuthService.signedOut()));
  await tester.pumpAndSettle();
}

Locale _appLocale(WidgetTester tester, Type screen) =>
    Localizations.localeOf(tester.element(find.byType(screen)));

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  group('before sign-in, the device language', () {
    testWidgets('an English device shows S1 in English', (tester) async {
      await _pumpSignedOut(tester, const [Locale('en', 'US')]);

      expect(find.text(en.authContinueWithGoogle), findsOneWidget);
      expect(_appLocale(tester, SignInScreen), const Locale('en'));
    });

    testWidgets('a French device shows Vietnamese', (tester) async {
      await _pumpSignedOut(tester, const [Locale('fr', 'FR'), Locale('de')]);

      expect(find.text(vi.authContinueWithGoogle), findsOneWidget);
      expect(_appLocale(tester, SignInScreen), const Locale('vi'));
    });

    testWidgets('French then English shows English', (tester) async {
      await _pumpSignedOut(tester, const [Locale('fr'), Locale('en')]);

      expect(find.text(en.authContinueWithGoogle), findsOneWidget);
    });

    testWidgets('a change of the device language applies at once', (
      tester,
    ) async {
      await _pumpSignedOut(tester, const [Locale('vi', 'VN')]);
      expect(find.text(vi.authContinueWithGoogle), findsOneWidget);

      tester.platformDispatcher.localesTestValue = const [Locale('en', 'GB')];
      await tester.pumpAndSettle();

      expect(find.text(en.authContinueWithGoogle), findsOneWidget);
      expect(find.byType(SignInScreen), findsOneWidget);
    });
  });

  group('after sign-in', () {
    testWidgets("the user's language wins over the device", (tester) async {
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        settings: FakeUserSettingsRepository(
          const UserSettings(language: AppLanguage.vi),
        ),
        locale: const Locale('en', 'US'),
      );

      expect(_appLocale(tester, DestinationPage), const Locale('vi'));
      expect(find.byType(BookBody), findsOneWidget);
    });

    testWidgets('settings that are loading, then cannot be read, follow '
        'the device', (tester) async {
      final settings = FakeUserSettingsRepository.loading();
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        settings: settings,
        locale: const Locale('en'),
      );
      // Still loading: the device, on the splash screen (the household used
      // last comes from the settings, so the household waits for them).
      expect(_appLocale(tester, SplashScreen), const Locale('en'));

      // Then they fail: the device, in the household.
      settings.emitError(StateError('permission-denied'));
      await tester.pumpAndSettle();
      expect(_appLocale(tester, DestinationPage), const Locale('en'));
      expect(
        Theme.of(tester.element(find.byType(DestinationPage))).brightness,
        Brightness.light,
      );
    });

    testWidgets('settings that cannot be read from the start, or hold an '
        'unknown value, follow the device', (tester) async {
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        settings: FakeUserSettingsRepository()
          ..emitError(StateError('permission-denied')),
        locale: const Locale('en'),
      );
      expect(_appLocale(tester, DestinationPage), const Locale('en'));
      expect(
        Theme.of(tester.element(find.byType(DestinationPage))).brightness,
        Brightness.light,
      );
      expect(
        MediaQuery.textScalerOf(tester.element(find.byType(DestinationPage)))
            .scale(1),
        1,
      );
    });

    testWidgets('a read error after settings arrived drops them all and '
        'follows the device', (tester) async {
      final settings = FakeUserSettingsRepository(
        const UserSettings(
          language: AppLanguage.en,
          theme: ThemePreference.dark,
          textScalePercent: 150,
        ),
      );
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        settings: settings,
      );
      expect(_appLocale(tester, DestinationPage), const Locale('en'));

      settings.emitError(StateError('permission-denied'));
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(DestinationPage));
      expect(Localizations.localeOf(context), const Locale('vi'));
      expect(Theme.of(context).brightness, Brightness.light);
      expect(MediaQuery.textScalerOf(context).scale(1), 1);
    });

    testWidgets('signing out goes back to the device language', (tester) async {
      final auth = FakeAuthService.signedIn();
      await pumpAuthApp(
        tester,
        auth: auth,
        settings: FakeUserSettingsRepository(
          const UserSettings(
            language: AppLanguage.en,
            theme: ThemePreference.dark,
            textScalePercent: 150,
          ),
        ),
      );
      expect(_appLocale(tester, DestinationPage), const Locale('en'));

      auth.emit(null);
      await tester.pumpAndSettle();

      expect(find.byType(SignInScreen), findsOneWidget);
      expect(_appLocale(tester, SignInScreen), const Locale('vi'));
      final context = tester.element(find.byType(SignInScreen));
      expect(Theme.of(context).brightness, Brightness.light);
      expect(MediaQuery.textScalerOf(context).scale(1), 1);
    });

    testWidgets('a text size applies at the root, once', (tester) async {
      await pumpAuthApp(
        tester,
        auth: FakeAuthService.signedIn(),
        settings: FakeUserSettingsRepository(
          const UserSettings(textScalePercent: 150),
        ),
        textScale: 1.3,
      );

      expect(
        MediaQuery.textScalerOf(tester.element(find.byType(DestinationPage)))
            .scale(1),
        1.5,
      );
    });
  });

  group('Firebase Auth emails', () {
    testWidgets('follow the language shown, before and after sign-in', (
      tester,
    ) async {
      final auth = FakeAuthService.signedOut();
      final settings = FakeUserSettingsRepository(
        const UserSettings(language: AppLanguage.vi),
      );
      await pumpAuthApp(
        tester,
        auth: auth,
        settings: settings,
        locale: const Locale('en'),
      );
      expect(auth.emailLanguage, 'en');

      auth.emit(testUser);
      await tester.pumpAndSettle();
      expect(auth.emailLanguage, 'vi');

      settings.emit(const UserSettings(language: AppLanguage.en));
      await tester.pumpAndSettle();
      expect(auth.emailLanguage, 'en');
    });
  });
}
