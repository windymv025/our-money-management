import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/color_themes.dart';

void main() {
  group('colorThemes', () {
    test('the five free themes come first, deepBlue before the rest', () {
      final free = colorThemes.takeWhile((theme) => !theme.paid).toList();
      expect(free.map((theme) => theme.name), [
        'deepBlue',
        'bigStone',
        'money',
        'indigoM3',
        'sakura',
      ]);
      expect(
        colorThemes.skip(free.length).every((theme) => theme.paid),
        isTrue,
      );
      expect(colorThemes.skip(free.length), isNotEmpty);
    });

    test('names are unique and fit the 1 to 32 characters of the rules', () {
      final names = colorThemes.map((theme) => theme.name).toList();
      expect(names.toSet(), hasLength(names.length));
      for (final name in names) {
        expect(name.length, inInclusiveRange(1, 32));
      }
    });

    test('deepBlue is the default', () {
      expect(defaultColorScheme, FlexScheme.deepBlue);
      expect(colorThemes.first.scheme, defaultColorScheme);
    });

    test('colorThemeNamed finds a listed name only', () {
      expect(colorThemeNamed('sakura')?.scheme, FlexScheme.sakura);
      expect(colorThemeNamed('oldTheme'), isNull);
      expect(colorThemeNamed(null), isNull);
    });
  });

  group('resolveColorTheme', () {
    test('no stored name gives deepBlue', () {
      expect(resolveColorTheme(null, paidUnlocked: false), defaultColorScheme);
    });

    test('a free theme is used whether or not paid themes are unlocked', () {
      for (final unlocked in [false, true]) {
        expect(
          resolveColorTheme('bigStone', paidUnlocked: unlocked),
          FlexScheme.bigStone,
        );
      }
    });

    test('an unknown name gives deepBlue', () {
      expect(
        resolveColorTheme('oldTheme', paidUnlocked: true),
        defaultColorScheme,
      );
      expect(resolveColorTheme('', paidUnlocked: true), defaultColorScheme);
    });

    test('a paid theme needs the right to use it', () {
      final paid = colorThemes.firstWhere((theme) => theme.paid);
      expect(
        resolveColorTheme(paid.name, paidUnlocked: false),
        defaultColorScheme,
      );
      expect(resolveColorTheme(paid.name, paidUnlocked: true), paid.scheme);
    });
  });

  group('colorSchemeFor', () {
    test('has the brightness asked for', () {
      for (final brightness in Brightness.values) {
        expect(
          colorSchemeFor(FlexScheme.deepBlue, brightness).brightness,
          brightness,
        );
      }
    });

    test('differs between themes and between light and dark', () {
      final light = colorSchemeFor(FlexScheme.deepBlue, Brightness.light);
      expect(
        colorSchemeFor(FlexScheme.sakura, Brightness.light).primary,
        isNot(light.primary),
      );
      expect(
        colorSchemeFor(FlexScheme.deepBlue, Brightness.dark).primary,
        isNot(light.primary),
      );
    });

    test('is made once per theme and brightness', () {
      expect(
        identical(
          colorSchemeFor(FlexScheme.money, Brightness.dark),
          colorSchemeFor(FlexScheme.money, Brightness.dark),
        ),
        isTrue,
      );
    });
  });

  group('buildAppTheme with a colour theme', () {
    test('takes the brand and surface colours from the theme', () {
      for (final brightness in Brightness.values) {
        final scheme = colorSchemeFor(FlexScheme.sakura, brightness);
        final theme = buildAppTheme(brightness, colorTheme: FlexScheme.sakura);
        final colors = theme.extension<AppColors>()!;
        expect(colors.primary, scheme.primary);
        expect(colors.onPrimary, scheme.onPrimary);
        expect(colors.surface, scheme.surface);
        expect(theme.colorScheme.primary, scheme.primary);
        expect(theme.scaffoldBackgroundColor, scheme.surface);
      }
    });

    test('is deepBlue without a theme', () {
      expect(
        buildAppTheme(Brightness.light).colorScheme.primary,
        colorSchemeFor(FlexScheme.deepBlue, Brightness.light).primary,
      );
    });

    test('keeps the Income, Expense and mode colours of the tokens', () {
      for (final brightness in Brightness.values) {
        final base = brightness == Brightness.dark
            ? AppColors.dark
            : AppColors.light;
        for (final scheme in [FlexScheme.deepBlue, FlexScheme.bigStone]) {
          final colors = buildAppTheme(
            brightness,
            colorTheme: scheme,
          ).extension<AppColors>()!;
          expect(colors.incomeText, base.incomeText);
          expect(colors.expenseText, base.expenseText);
          expect(colors.income, base.income);
          expect(colors.expense, base.expense);
          expect(colors.secondary, base.secondary);
        }
      }
    });
  });
}
