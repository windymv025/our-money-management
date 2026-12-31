import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

/// Sets the test view: logical [size] at device pixel ratio 1, the system
/// [brightness], the system [textScale], the device languages ([locales],
/// Vietnamese by default, the language the app shows), the reduced-motion
/// flag ([disableAnimations]) and the high-contrast flag ([highContrast]).
/// No system bars and no keyboard: on an Android device the real ones are
/// measured in physical pixels, which at ratio 1 would cover most of the view.
/// Everything is reset when the test ends.
void setUpTestView(
  WidgetTester tester, {
  Size size = const Size(360, 640),
  Brightness brightness = Brightness.light,
  double textScale = 1,
  bool disableAnimations = false,
  bool highContrast = false,
  List<Locale> locales = const [fallbackLocale],
}) {
  final dispatcher = tester.platformDispatcher;
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = FakeViewPadding.zero
    ..viewPadding = FakeViewPadding.zero
    ..viewInsets = FakeViewPadding.zero;
  dispatcher
    ..platformBrightnessTestValue = brightness
    ..textScaleFactorTestValue = textScale
    ..localesTestValue = locales;
  if (disableAnimations || highContrast) {
    dispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
      disableAnimations: disableAnimations,
      highContrast: highContrast,
    );
  }
  addTearDown(() {
    tester.view.reset();
    dispatcher
      ..clearPlatformBrightnessTestValue()
      ..clearTextScaleFactorTestValue()
      ..clearLocalesTestValue()
      ..clearAccessibilityFeaturesTestValue();
  });
}

/// A [MaterialApp] with the OurMoney light and dark themes following the
/// system brightness, the app's localizations in [locale] (Vietnamese by
/// default) and [home].
Widget themedApp({
  required Widget home,
  TargetPlatform? platform,
  Locale locale = fallbackLocale,
}) {
  return MaterialApp(
    theme: buildAppTheme(Brightness.light, platform: platform),
    darkTheme: buildAppTheme(Brightness.dark, platform: platform),
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: appLocalizationsDelegates,
    debugShowCheckedModeBanner: false,
    home: home,
  );
}

/// The four strings DESIGN.md requires for Vietnamese diacritics, at 100%
/// and 200% text size.
const List<String> diacriticSamples = [
  'Ở Ễ Ậ Ỗ Ữ Ỷ',
  'CHUYỂN KHOẢN NỘI BỘ',
  'Điều chỉnh số dư',
  'Tài khoản riêng của Lan',
];
