import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/settings/theme_entitlement.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/presentation/theme/color_theme_provider.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/services/impl/theme_entitlement/free_theme_entitlement.dart';

class _Entitlement implements ThemeEntitlement {
  const new(this.unlocked);

  final bool unlocked;

  @override
  Stream<bool> watchPaidThemes() => Stream.value(unlocked);
}

ProviderContainer _container(String? stored, {bool unlocked = false}) {
  final container = ProviderContainer(
    overrides: [
      currentUserSettingsProvider.overrideWithValue(
        UserSettings(themeScheme: stored),
      ),
      themeEntitlementProvider.overrideWithValue(_Entitlement(unlocked)),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('FreeThemeEntitlement never unlocks the paid themes', () async {
    expect(await const FreeThemeEntitlement().watchPaidThemes().toList(), [
      false,
    ]);
  });

  test('the app uses the entitlement of P1 and P2 by default', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(
      container.read(themeEntitlementProvider),
      isA<FreeThemeEntitlement>(),
    );
  });

  test('no stored theme gives deepBlue', () {
    expect(_container(null).read(appColorThemeProvider), FlexScheme.deepBlue);
  });

  test('a free theme is used', () {
    expect(
      _container('bigStone').read(appColorThemeProvider),
      FlexScheme.bigStone,
    );
  });

  test('an unknown name gives deepBlue', () {
    expect(
      _container('oldTheme', unlocked: true).read(appColorThemeProvider),
      FlexScheme.deepBlue,
    );
  });

  test('a paid theme without the right gives deepBlue', () async {
    final paid = colorThemes.firstWhere((theme) => theme.paid);
    final container = _container(paid.name)
      ..listen(paidThemesUnlockedProvider, (_, _) {});
    await pumpEventQueue();

    expect(container.read(appColorThemeProvider), FlexScheme.deepBlue);
  });

  test('a paid theme with the right is used', () async {
    final paid = colorThemes.firstWhere((theme) => theme.paid);
    final container = _container(paid.name, unlocked: true)
      ..listen(paidThemesUnlockedProvider, (_, _) {});
    await pumpEventQueue();

    expect(container.read(appColorThemeProvider), paid.scheme);
  });
}
