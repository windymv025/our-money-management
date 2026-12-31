import 'dart:io';

import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/settings/color_theme_screen.dart';
import 'package:our_money/presentation/settings/settings_screen.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/color_theme_provider.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/hero_gradient.dart';

import '../../support/auth_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_user_settings_repository.dart';

const String _screenPath = '/household/settings/color-theme';

Future<void> _pump(
  WidgetTester tester, {
  required FakeUserSettingsRepository settings,
  String location = _screenPath,
  Size size = const Size(360, 800),
  Brightness brightness = Brightness.light,
  double textScale = 1,
  Locale locale = const Locale('vi'),
  bool allFree = true,
}) => pumpAuthApp(
  tester,
  auth: FakeAuthService.signedIn(),
  settings: settings,
  location: location,
  size: size,
  brightness: brightness,
  textScale: textScale,
  locale: locale,
  overrides: [
    if (!allFree) allColorThemesFreeProvider.overrideWithValue(false),
  ],
);

ThemeData _theme(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(ColorThemeScreen)));

Finder _tile(String name) => find.byKey(colorThemeTileKey(name));

Finder _checkIn(String name) => find.descendant(
  of: _tile(name),
  matching: find.byIcon(Symbols.check_circle_rounded),
);

Future<void> _tap(WidgetTester tester, String name) async {
  await Scrollable.ensureVisible(tester.element(_tile(name)), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(_tile(name));
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  group('the way to the screen', () {
    testWidgets('S34 has the row "Chủ đề màu" with the theme in use, and it '
        'opens the screen', (tester) async {
      await _pump(
        tester,
        settings: FakeUserSettingsRepository(),
        location: '/household/settings',
      );
      final row = find.byKey(const ValueKey('settings-color-theme'));
      await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
      await tester.pumpAndSettle();

      expect(find.text(vi.settingsColorThemeRow), findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.text('Deep Blue')),
        findsOneWidget,
      );

      await tester.tap(row);
      await tester.pumpAndSettle();

      expect(pathOf(tester), _screenPath);
      expect(find.byType(ColorThemeScreen), findsOneWidget);
      expect(find.text(vi.colorThemeTitle), findsWidgets);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/household/settings');
      expect(find.byType(SettingsScreen), findsOneWidget);
    });
  });

  group('the grid', () {
    testWidgets('shows every theme, free ones first, deepBlue as the default '
        'and in use', (tester) async {
      await _pump(tester, settings: FakeUserSettingsRepository());

      // Left to right, top to bottom: the free themes first.
      final order = [
        for (final theme in colorThemes)
          tester.getTopLeft(_tile(theme.name)).dy * 10000 +
              tester.getTopLeft(_tile(theme.name)).dx,
      ];
      expect(order, orderedEquals([...order]..sort()));
      final free = colorThemes.takeWhile((theme) => !theme.paid).length;
      expect(free, 5);
      expect(colorThemes.skip(free).every((theme) => theme.paid), isTrue);
      expect(
        find.descendant(
          of: _tile('deepBlue'),
          matching: find.text(vi.colorThemeDefaultLabel),
        ),
        findsOneWidget,
      );
      expect(find.text(vi.colorThemeDefaultLabel), findsOneWidget);
      expect(_checkIn('deepBlue'), findsOneWidget);
      expect(find.byIcon(Symbols.check_circle_rounded), findsOneWidget);
      expect(_theme(tester).colorScheme.primary, _primary(Brightness.light));
    });

    testWidgets('no theme is locked while all are free, and each has its own '
        'name', (tester) async {
      await _pump(tester, settings: FakeUserSettingsRepository());
      expect(find.text(vi.colorThemePremiumLabel), findsNothing);
      expect(find.byIcon(Symbols.lock_rounded), findsNothing);
      final names = {
        for (final theme in colorThemes) colorThemeNameOf(vi, theme),
      };
      expect(names, hasLength(colorThemes.length));
      expect(names, isNot(contains('shadViolet')));
    });

    testWidgets('a theme that was Premium is saved and used', (tester) async {
      final settings = FakeUserSettingsRepository();
      await _pump(tester, settings: settings);
      await _tap(tester, 'tealM3');
      expect(settings.settings?.themeScheme, 'tealM3');
      expect(_checkIn('tealM3'), findsOneWidget);
      expect(
        _theme(tester).colorScheme.primary,
        colorSchemeFor(FlexScheme.tealM3, Brightness.light).primary,
      );
    });

    testWidgets('once themes are sold, paid ones are locked and labelled '
        '"Premium · sắp có"', (tester) async {
      await _pump(
        tester,
        settings: FakeUserSettingsRepository(),
        allFree: false,
      );

      final paid = colorThemes.where((theme) => theme.paid).toList();
      expect(find.text(vi.colorThemePremiumLabel), findsNWidgets(paid.length));
      expect(find.byIcon(Symbols.lock_rounded), findsNWidgets(paid.length));
    });

    for (final brightness in Brightness.values) {
      testWidgets('swatches follow the mode in use (${brightness.name})', (
        tester,
      ) async {
        await _pump(
          tester,
          settings: FakeUserSettingsRepository(),
          brightness: brightness,
        );
        final scheme = colorSchemeFor(FlexScheme.bigStone, brightness);
        final swatches = find
            .descendant(
              of: _tile('bigStone'),
              matching: find.byType(DecoratedBox),
            )
            .evaluate()
            .map((e) => (e.widget as DecoratedBox).decoration)
            .whereType<BoxDecoration>()
            .where((d) => d.shape == BoxShape.circle)
            .map((d) => d.color)
            .toList();

        // Two round dots (the surface dot is gone: it is the same in every
        // theme since Calm Layers), then the tiny hero.
        expect(swatches, [scheme.primary, scheme.primaryContainer]);

        final heroSwatch = find.descendant(
          of: _tile('bigStone'),
          matching: find.byType(HeroSwatch),
        );
        expect(
          tester.widget<HeroSwatch>(heroSwatch).scheme,
          FlexScheme.bigStone,
        );
        final decoration =
            tester
                    .widget<DecoratedBox>(
                      find
                          .descendant(
                            of: heroSwatch,
                            matching: find.byType(DecoratedBox),
                          )
                          .first,
                    )
                    .decoration
                as BoxDecoration;
        expect(decoration.gradient, heroGradientOf(FlexScheme.bigStone));
        expect(
          decoration.borderRadius,
          const BorderRadius.all(Radius.circular(AppRadius.base)),
        );
        expect(decoration.border!.top.width, 1);
      });
    }

    testWidgets('is in English too', (tester) async {
      await _pump(
        tester,
        settings: FakeUserSettingsRepository(),
        locale: const Locale('en'),
        allFree: false,
      );

      expect(find.text(en.colorThemeDefaultLabel), findsOneWidget);
      expect(find.text(en.colorThemePremiumLabel), findsWidgets);
      expect(en.colorThemePremiumLabel, 'Premium · coming soon');
    });
  });

  group('choosing a free theme', () {
    testWidgets('saves it and changes the app at once; mode and Income and '
        'Expense colours stay', (tester) async {
      final settings = FakeUserSettingsRepository(
        const UserSettings(theme: ThemePreference.dark),
      );
      await _pump(tester, settings: settings);
      final before = _theme(tester).extension<AppColors>()!;
      expect(_theme(tester).brightness, Brightness.dark);

      await _tap(tester, 'bigStone');

      expect(settings.calls.single, (
        method: FakeSettingsMethod.themeScheme,
        uid: 'test-uid',
        value: 'bigStone',
      ));
      final after = _theme(tester).extension<AppColors>()!;
      expect(
        _theme(tester).colorScheme.primary,
        colorSchemeFor(FlexScheme.bigStone, Brightness.dark).primary,
      );
      expect(after.primary, isNot(before.primary));
      expect(after.incomeText, before.incomeText);
      expect(after.expenseText, before.expenseText);
      expect(after.income, before.income);
      expect(after.expense, before.expense);
      expect(_theme(tester).brightness, Brightness.dark);
      expect(settings.settings?.theme, ThemePreference.dark);
      expect(_checkIn('bigStone'), findsOneWidget);
      expect(_checkIn('deepBlue'), findsNothing);
    });

    testWidgets('a theme saved on another device shows here', (tester) async {
      final settings = FakeUserSettingsRepository();
      await _pump(tester, settings: settings);

      settings.emit(const UserSettings(themeScheme: 'sakura'));
      await tester.pumpAndSettle();

      expect(_checkIn('sakura'), findsOneWidget);
      expect(
        _theme(tester).colorScheme.primary,
        colorSchemeFor(FlexScheme.sakura, Brightness.light).primary,
      );
    });

    testWidgets('a refused save shows the snackbar and the choice goes '
        'back', (tester) async {
      final settings = FakeUserSettingsRepository()
        ..resultFor = (_) => const Err(SyncRejectedFailure());
      await _pump(tester, settings: settings);

      await _tap(tester, 'money');

      expect(find.text(vi.settingsSaveFailed), findsOneWidget);
      expect(_checkIn('deepBlue'), findsOneWidget);
      expect(_checkIn('money'), findsNothing);
    });

    testWidgets('fades the colours, but not under reduced motion', (
      tester,
    ) async {
      await _pump(tester, settings: FakeUserSettingsRepository());
      expect(_app(tester).themeAnimationDuration, isNot(Duration.zero));

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpAndSettle();

      expect(_app(tester).themeAnimationDuration, Duration.zero);
    });
  });

  group('a stored name that cannot be used', () {
    testWidgets('an unknown name shows deepBlue and stays stored', (
      tester,
    ) async {
      final settings = FakeUserSettingsRepository(
        const UserSettings(themeScheme: 'oldTheme'),
      );
      await _pump(tester, settings: settings);

      expect(_checkIn('deepBlue'), findsOneWidget);
      expect(_theme(tester).colorScheme.primary, _primary(Brightness.light));
      expect(settings.settings?.themeScheme, 'oldTheme');
      expect(settings.calls, isEmpty);
    });

    testWidgets('a paid theme without the right shows deepBlue and stays '
        'stored', (tester) async {
      final paid = colorThemes.firstWhere((theme) => theme.paid);
      final settings = FakeUserSettingsRepository(
        UserSettings(themeScheme: paid.name),
      );
      await _pump(tester, settings: settings, allFree: false);

      expect(_checkIn('deepBlue'), findsOneWidget);
      expect(_checkIn(paid.name), findsNothing);
      expect(_theme(tester).colorScheme.primary, _primary(Brightness.light));
      expect(settings.settings?.themeScheme, paid.name);
      expect(settings.calls, isEmpty);
    });

    testWidgets('tapping deepBlue then saves it', (tester) async {
      final settings = FakeUserSettingsRepository(
        const UserSettings(themeScheme: 'oldTheme'),
      );
      await _pump(tester, settings: settings);

      await _tap(tester, 'deepBlue');

      expect(settings.calls.single, (
        method: FakeSettingsMethod.themeScheme,
        uid: 'test-uid',
        value: 'deepBlue',
      ));
      expect(settings.settings?.themeScheme, 'deepBlue');
    });
  });

  group('a locked theme', () {
    testWidgets('opens the Premium sheet, with no buy button, and changes '
        'nothing', (tester) async {
      final settings = FakeUserSettingsRepository();
      await _pump(tester, settings: settings, allFree: false);
      final paid = colorThemes.firstWhere((theme) => theme.paid);

      await _tap(tester, paid.name);

      expect(find.byType(PremiumThemeSheet), findsOneWidget);
      expect(find.text(vi.colorThemePremiumSheetTitle), findsOneWidget);
      expect(find.text(vi.colorThemePremiumSheetBody), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PremiumThemeSheet),
          matching: find.byType(FilledButton),
        ),
        findsNothing,
      );
      expect(settings.calls, isEmpty);
      expect(_checkIn('deepBlue'), findsOneWidget);
      expect(_theme(tester).colorScheme.primary, _primary(Brightness.light));

      await tester.tap(find.text(vi.commonClose));
      await tester.pumpAndSettle();
      expect(find.byType(PremiumThemeSheet), findsNothing);
    });
  });

  group('layout', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('does not overflow at ${scale * 100}% text on 360 wide', (
        tester,
      ) async {
        await _pump(
          tester,
          settings: FakeUserSettingsRepository(),
          textScale: scale,
          allFree: false,
        );
        expect(tester.takeException(), isNull);

        final paid = colorThemes.firstWhere((theme) => theme.paid);
        await _tap(tester, paid.name);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('touch targets meet the guidelines', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, settings: FakeUserSettingsRepository());

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });

    testWidgets('the tile in use is marked checked, not only by colour', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, settings: FakeUserSettingsRepository());

      expect(
        tester.getSemantics(_tile('deepBlue')),
        isSemantics(
          isInMutuallyExclusiveGroup: true,
          hasCheckedState: true,
          isChecked: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(_tile('money')),
        isSemantics(
          isInMutuallyExclusiveGroup: true,
          hasCheckedState: true,
          isChecked: false,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });
  });

  group('goldens', () {
    const platforms = {'linux', 'windows'};
    final os = Platform.operatingSystem;

    for (final (name, brightness, scale) in [
      ('light_100', Brightness.light, 1.0),
      ('dark_100', Brightness.dark, 1.0),
      ('light_200', Brightness.light, 2.0),
    ]) {
      testWidgets('color theme screen $name', (tester) async {
        await _pump(
          tester,
          settings: FakeUserSettingsRepository(),
          brightness: brightness,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);

        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/$os/color_theme_$name.png'),
        );
      }, skip: !platforms.contains(os));
    }

    testWidgets('Premium sheet', (tester) async {
      await _pump(
        tester,
        settings: FakeUserSettingsRepository(),
        allFree: false,
      );
      final paid = colorThemes.firstWhere((theme) => theme.paid);
      await _tap(tester, paid.name);

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/$os/color_theme_premium_sheet.png'),
      );
    }, skip: !platforms.contains(os));
  });
}

MaterialApp _app(WidgetTester tester) =>
    tester.widget<MaterialApp>(find.byType(MaterialApp));

Color _primary(Brightness brightness) =>
    colorSchemeFor(defaultColorScheme, brightness).primary;
