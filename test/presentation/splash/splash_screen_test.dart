import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/presentation/splash/splash_screen.dart';

Future<void> _pumpApp(WidgetTester tester, {Size size = const Size(360, 640)}) {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(const ProviderScope(child: OurMoneyApp()));
}

void main() {
  testWidgets('app opens on the splash screen in Vietnamese', (tester) async {
    await _pumpApp(tester);
    await tester.pumpAndSettle();

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('OurMoney'), findsOneWidget);
    expect(find.text('Đang mở sổ…'), findsOneWidget);
  });

  testWidgets('splash screen shows English strings for the en locale', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        supportedLocales: [Locale('vi'), Locale('en')],
        localizationsDelegates: appLocalizationsDelegates,
        home: SplashScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Opening your books…'), findsOneWidget);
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
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pumpApp(tester, size: const Size(320, 480));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('splash screen golden', (tester) async {
    await _pumpApp(tester);
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(SplashScreen),
      matchesGoldenFile('goldens/splash_screen.png'),
    );
  });
}
