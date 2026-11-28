import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/consent/consent_repository.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/services/analytics_service.dart';
import 'package:our_money/services/auth_service.dart';

import 'fake_auth_service.dart';
import 'fake_error_reporter.dart';
import 'theme_harness.dart';

/// Pumps the app with [auth] (by default signed out) and [consent] (by
/// default a user who consented) on a view of [size], opening [location]
/// like a deep link, and lets it settle.
///
/// In Vietnamese (the default) it pumps [OurMoneyApp] itself; for another
/// [locale] the same router and themes in a [MaterialApp.router] with that
/// locale, which keeps the consent switches in line too. Returns the app's
/// [GoRouter].
Future<GoRouter> pumpAuthApp(
  WidgetTester tester, {
  AuthService? auth,
  RecordingErrorReporter? reporter,
  ConsentRepository? consent,
  AnalyticsService? analytics,
  LinkOpener? linkOpener,
  bool isWeb = false,
  String? location,
  Locale locale = appLocale,
  Size size = const Size(360, 800),
  double textScale = 1,
  bool settle = true,
}) async {
  setUpTestView(tester, size: size, textScale: textScale);
  if (location != null) {
    tester.platformDispatcher.defaultRouteNameTestValue = location;
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  }
  final service = auth ?? FakeAuthService.signedOut();
  final Widget app;
  if (locale == appLocale) {
    app = appWithAuth(
      service,
      reporter: reporter,
      consent: consent,
      analytics: analytics,
      linkOpener: linkOpener,
      isWeb: isWeb,
    );
  } else {
    app = appWithAuth(
      service,
      reporter: reporter,
      consent: consent,
      analytics: analytics,
      linkOpener: linkOpener,
      isWeb: isWeb,
      child: Consumer(
        builder: (context, ref, _) {
          ref.watch(consentCollectionProvider);
          return MaterialApp.router(
            routerConfig: ref.watch(routerProvider),
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: appLocalizationsDelegates,
            theme: buildAppTheme(Brightness.light),
            darkTheme: buildAppTheme(Brightness.dark),
            debugShowCheckedModeBanner: false,
          );
        },
      ),
    );
  }
  await tester.pumpWidget(app);
  if (settle) await tester.pumpAndSettle();
  return routerOf(tester);
}

/// The app's [GoRouter].
GoRouter routerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
        .read(routerProvider);

/// The current path of the app's router.
String pathOf(WidgetTester tester) => routerOf(tester).state.uri.path;

/// The Vietnamese strings.
Future<AppLocalizations> vi() => AppLocalizations.delegate.load(appLocale);

/// The English strings.
Future<AppLocalizations> en() =>
    AppLocalizations.delegate.load(const Locale('en'));

/// The text field whose label is [label].
Finder fieldLabelled(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(TextField));

/// Types [text] into the field labelled [label].
Future<void> enterField(WidgetTester tester, String label, String text) =>
    tester.enterText(fieldLabelled(label), text);

/// Taps the button whose text is [text] and lets the app settle.
Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}
