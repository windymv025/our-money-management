import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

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
    test('takes the six accent colours from the theme', () {
      for (final brightness in Brightness.values) {
        final scheme = colorSchemeFor(FlexScheme.sakura, brightness);
        final theme = buildAppTheme(brightness, colorTheme: FlexScheme.sakura);
        final colors = theme.extension<AppColors>()!;
        expect(colors.primary, scheme.primary);
        expect(colors.onPrimary, scheme.onPrimary);
        expect(colors.primaryContainer, scheme.primaryContainer);
        expect(colors.onPrimaryContainer, scheme.onPrimaryContainer);
        expect(colors.primaryFixed, scheme.primaryFixed);
        expect(colors.onPrimaryFixedVariant, scheme.onPrimaryFixedVariant);
        expect(theme.colorScheme.primary, scheme.primary);
        expect(theme.scaffoldBackgroundColor, colors.surface);
      }
    });

    // Story 19.1 (UX-DR482): a theme changes the accent only. Every other
    // token of AppColors, in all 11 themes, is the DESIGN frontmatter value.
    test('every other colour is the fixed DESIGN token in all 11 themes', () {
      const accent = {
        'primary',
        'on-primary',
        'primary-container',
        'on-primary-container',
        'primary-fixed',
        'on-primary-fixed-variant',
      };
      expect(colorThemes, hasLength(11));
      for (final theme in colorThemes) {
        for (final brightness in Brightness.values) {
          final dark = brightness == Brightness.dark;
          final base = dark ? AppColors.dark : AppColors.light;
          final tokens = dark ? darkColorTokens : lightColorTokens;
          final colors = buildAppTheme(
            brightness,
            colorTheme: theme.scheme,
          ).extension<AppColors>()!;
          for (final key in base.keys.where((key) => !accent.contains(key))) {
            final token = tokens[dark ? '$key$darkTokenSuffix' : key];
            expect(
              colors[key],
              token,
              reason: '$key in ${theme.name} ${brightness.name}',
            );
          }
        }
      }
    });

    test('the ColorScheme surface, text and outline roles are the tokens', () {
      for (final theme in colorThemes) {
        for (final brightness in Brightness.values) {
          final dark = brightness == Brightness.dark;
          Color token(String key) => (dark
              ? darkColorTokens
              : lightColorTokens)[dark ? '$key$darkTokenSuffix' : key]!;
          final scheme = colorSchemeFor(theme.scheme, brightness);
          final reason = '${theme.name} ${brightness.name}';
          expect(scheme.surface, token('surface'), reason: reason);
          expect(
            scheme.surfaceContainerLowest,
            token('surface-container-lowest'),
            reason: reason,
          );
          expect(
            scheme.surfaceContainerLow,
            token('surface-container-low'),
            reason: reason,
          );
          expect(scheme.surfaceContainer, token('surface-container'));
          expect(scheme.surfaceContainerHigh, token('surface-container-high'));
          expect(
            scheme.surfaceContainerHighest,
            token('surface-container-highest'),
          );
          expect(scheme.onSurface, token('on-surface'), reason: reason);
          expect(scheme.onSurfaceVariant, token('on-surface-variant'));
          expect(scheme.outline, token('outline'), reason: reason);
          expect(scheme.outlineVariant, token('outline-variant'));
          expect(scheme.inverseSurface, token('inverse-surface'));
          expect(scheme.onInverseSurface, token('inverse-on-surface'));
        }
      }
    });

    test('the default theme accent is the DESIGN reference value', () {
      final light = colorSchemeFor(defaultColorScheme, Brightness.light);
      final dark = colorSchemeFor(defaultColorScheme, Brightness.dark);
      for (final (scheme, tokens, suffix) in [
        (light, lightColorTokens, ''),
        (dark, darkColorTokens, darkTokenSuffix),
      ]) {
        expect(scheme.primary, tokens['primary$suffix']);
        expect(scheme.onPrimary, tokens['on-primary$suffix']);
        expect(scheme.primaryContainer, tokens['primary-container$suffix']);
        expect(
          scheme.onPrimaryContainer,
          tokens['on-primary-container$suffix'],
        );
        expect(scheme.primaryFixed, tokens['primary-fixed$suffix']);
        expect(
          scheme.onPrimaryFixedVariant,
          tokens['on-primary-fixed-variant$suffix'],
        );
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
