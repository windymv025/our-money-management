import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/create_account_screen.dart';
import 'package:our_money/presentation/auth/email_sign_in_screen.dart';
import 'package:our_money/presentation/auth/reset_password_screen.dart';
import 'package:our_money/presentation/auth/sign_in_screen.dart';
import 'package:our_money/presentation/consent/consent_screen.dart';
import 'package:our_money/presentation/settings/settings_screen.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';

import '../support/auth_harness.dart';
import '../support/fake_auth_service.dart';
import '../support/fake_consent_repository.dart';
import '../support/long_text_localizations.dart';

/// The narrowest phone of NFR-11.
const Size _narrowPhone = Size(360, 800);

/// The largest text size of NFR-11.
const double _largestText = 2;

/// Every screen of Epic 1 at 360×800, at 200% text and with every string
/// 40% longer, in both languages (NFR-11, DESIGN "Co giãn chữ"): nothing
/// overflows. An overflow is a Flutter error, which fails the test.
void main() {
  test('long strings are 40% longer and keep their placeholders', () {
    expect(lengthened('Sổ'), 'Sổ ');
    expect(lengthened('abcdefghij'), 'abcdefghij abc');
    final long = LongTextLocalizations(const Locale('vi'));
    final base = lookupAppLocalizations(const Locale('vi'));
    expect(
      long.navHome.length,
      greaterThanOrEqualTo(base.navHome.length * 1.4),
    );
    expect(long.settingsTextSizeValue(150), startsWith('150%'));
    expect(long.pendingSyncCount(3), startsWith(base.pendingSyncCount(3)));
  });

  for (final locale in AppLocalizations.supportedLocales) {
    group('$locale, 360×800, 200% text, strings +40%', () {
      Future<void> pumpAt(
        WidgetTester tester, {
        required String location,
        FakeAuthService? auth,
        FakeConsentRepository? consent,
        bool settle = true,
      }) async {
        await pumpAuthApp(
          tester,
          auth: auth ?? FakeAuthService.signedIn(),
          consent: consent,
          location: location,
          locale: locale,
          // Explicit although it is the default: NFR-11 names this size.
          // ignore: avoid_redundant_argument_values
          size: _narrowPhone,
          textScale: _largestText,
          longText: true,
          settle: settle,
        );
        if (!settle) await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
      }

      testWidgets('splash', (tester) async {
        await pumpAt(
          tester,
          location: '/home',
          auth: FakeAuthService.loading(),
          settle: false,
        );
        expect(find.byType(SplashScreen), findsOneWidget);
      });

      for (final (path, screen) in [
        ('/sign-in', SignInScreen),
        ('/sign-in/email', EmailSignInScreen),
        ('/sign-in/create', CreateAccountScreen),
        ('/sign-in/reset', ResetPasswordScreen),
      ]) {
        testWidgets('$screen', (tester) async {
          await pumpAt(
            tester,
            location: '/sign-in',
            auth: FakeAuthService.signedOut(),
          );
          // Opened from S1, as the user does: a deep link to an email
          // screen lands on S1.
          routerOf(tester).go(path);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(screen), findsOneWidget);
        });
      }

      testWidgets('ConsentScreen', (tester) async {
        await pumpAt(
          tester,
          location: '/home',
          consent: FakeConsentRepository.none(),
        );
        expect(find.byType(ConsentScreen), findsOneWidget);
      });

      for (final destination in AppDestination.values) {
        testWidgets('${destination.name} (${destination.path})', (
          tester,
        ) async {
          await pumpAt(tester, location: destination.path);
          final page = tester.widget<DestinationPage>(
            find.byType(DestinationPage),
          );
          expect(page.destination, destination);
          if (destination == AppDestination.settings) {
            expect(find.byType(SettingsScreen), findsOneWidget);
            // The long strings and the large text are really in place.
            final strings = lookupAppLocalizations(locale);
            expect(
              find.text(lengthened(strings.settingsLanguageHeading)),
              findsOneWidget,
            );
            expect(
              MediaQuery.textScalerOf(
                tester.element(find.byType(SettingsScreen)),
              ).scale(1),
              _largestText,
            );
          }
        });
      }
    });
  }
}
