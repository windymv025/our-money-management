import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_shell.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';

import '../../support/fake_auth_service.dart';
import '../../support/theme_harness.dart';

/// The splash screen on its own: since Story 1.4 the app opens on Home, and
/// Story 1.5 shows the splash while the sign-in state loads.
Future<void> _pumpSplash(
  WidgetTester tester, {
  Size size = const Size(360, 640),
  double textScale = 1,
}) {
  setUpTestView(tester, size: size, textScale: textScale);
  return tester.pumpWidget(
    ProviderScope(child: themedApp(home: const SplashScreen())),
  );
}

Future<void> _pumpApp(WidgetTester tester, {FakeAuthService? auth}) {
  setUpTestView(tester);
  return tester.pumpWidget(appWithAuth(auth ?? FakeAuthService.signedIn()));
}

void main() {
  testWidgets('splash screen shows its Vietnamese strings', (tester) async {
    await _pumpSplash(tester);
    await tester.pumpAndSettle();

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('OurMoney'), findsOneWidget);
    expect(find.text('Đang mở sổ…'), findsOneWidget);
  });

  testWidgets('splash screen shows English strings for the en locale', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          locale: Locale('en'),
          supportedLocales: [Locale('vi'), Locale('en')],
          localizationsDelegates: appLocalizationsDelegates,
          home: SplashScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Opening your books…'), findsOneWidget);
  });

  testWidgets('app opens on Home inside the navigation frame', (tester) async {
    await _pumpApp(tester);
    await tester.pumpAndSettle();

    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byType(AppShell), findsOneWidget);
    final page = tester.widget<DestinationPage>(find.byType(DestinationPage));
    expect(page.destination, AppDestination.book);
    expect(find.byType(BookBody), findsOneWidget);
    expect(find.text('Nhà Minh'), findsOneWidget);
  });

  testWidgets('the app shows the splash screen while the sign-in state '
      'loads', (tester) async {
    final auth = FakeAuthService.loading();
    await _pumpApp(tester, auth: auth);
    await tester.pumpAndSettle();

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);

    auth.emit(testUser);
    await tester.pumpAndSettle();

    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byType(AppShell), findsOneWidget);
  });

  testWidgets('app title comes from the ARB file', (tester) async {
    await _pumpApp(tester);
    await tester.pumpAndSettle();

    final title = tester.widget<Title>(find.byType(Title));
    expect(title.title, 'OurMoney');
  });

  testWidgets('splash screen does not overflow at 320 px and 200% text', (
    tester,
  ) async {
    await _pumpSplash(tester, size: const Size(320, 480), textScale: 2);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('splash screen golden', (tester) async {
    await _pumpSplash(tester);
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(SplashScreen),
      matchesGoldenFile('goldens/splash_screen.png'),
    );
  });
}
