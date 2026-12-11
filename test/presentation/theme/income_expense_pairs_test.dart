import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/color_theme_provider.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/contrast.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

ProviderContainer _container(String? stored) {
  final container = ProviderContainer(
    overrides: [
      currentUserSettingsProvider.overrideWithValue(
        UserSettings(incomeExpenseColors: stored),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('incomeExpensePairs', () {
    test('the ids are the closed list the rules accept, default first', () {
      expect(incomeExpensePairs.map((pair) => pair.id), [
        'green_red',
        'blue_red',
        'red_green',
        'teal_orange',
        'blue_orange',
      ]);
      expect(defaultIncomeExpensePairId, 'green_red');
      expect(defaultIncomeExpensePair.id, defaultIncomeExpensePairId);
    });

    test('the default pair is the DESIGN tokens', () {
      final light = defaultIncomeExpensePair.light;
      final dark = defaultIncomeExpensePair.dark;
      expect(light.income, lightColorTokens['income']);
      expect(light.incomeText, lightColorTokens['income-text']);
      expect(light.expense, lightColorTokens['expense']);
      expect(light.expenseText, lightColorTokens['expense-text']);
      expect(dark.income, darkColorTokens['income-dark']);
      expect(dark.incomeText, darkColorTokens['income-text-dark']);
      expect(dark.expense, darkColorTokens['expense-dark']);
      expect(dark.expenseText, darkColorTokens['expense-text-dark']);
    });

    test('Income and Expense differ in every pair, mode and role', () {
      for (final pair in incomeExpensePairs) {
        for (final tones in [pair.light, pair.dark]) {
          expect(tones.income, isNot(tones.expense), reason: pair.id);
          expect(tones.incomeText, isNot(tones.expenseText), reason: pair.id);
        }
      }
    });

    test('every pair differs from the others', () {
      final signatures = {
        for (final pair in incomeExpensePairs)
          [...pair.light.tokens.values, ...pair.dark.tokens.values].join(','),
      };
      expect(signatures, hasLength(incomeExpensePairs.length));
    });

    test('resolveIncomeExpensePair falls back to the default', () {
      expect(resolveIncomeExpensePair(null).id, 'green_red');
      expect(resolveIncomeExpensePair('zzz').id, 'green_red');
      expect(resolveIncomeExpensePair('').id, 'green_red');
      expect(resolveIncomeExpensePair('red_green').id, 'red_green');
      expect(incomeExpensePairNamed('zzz'), isNull);
    });
  });

  // Every non-default pair, in every colour theme, light and dark: text tones
  // 4.5:1 and icon tones 3:1 on `surface` and `surface-container-lowest`.
  // The default pair keeps DESIGN's accepted light limits.
  for (final pair in incomeExpensePairs.skip(1)) {
    for (final theme in colorThemes) {
      for (final brightness in Brightness.values) {
        test('${pair.id} on ${theme.name} ${brightness.name}: contrast', () {
          final dark = brightness == Brightness.dark;
          final colors = (dark ? AppColors.dark : AppColors.light)
              .withColorScheme(colorSchemeFor(theme.scheme, brightness))
              .withIncomeExpenseTones(dark ? pair.dark : pair.light);
          for (final background in [
            colors.surface,
            colors.surfaceContainerLowest,
          ]) {
            for (final text in [colors.incomeText, colors.expenseText]) {
              expect(
                contrastRatio(text, background),
                greaterThanOrEqualTo(4.5),
              );
            }
            for (final icon in [colors.income, colors.expense]) {
              expect(
                contrastRatio(icon, background),
                greaterThanOrEqualTo(3.0),
              );
            }
          }
        });
      }
    }
  }

  // The default pair keeps DESIGN's accepted light limit of the Income icon
  // (`income` on `surface-container-lowest` in contrast_test.dart; the same
  // green on `surface` is measured as the same limit) and nothing else may
  // fail, in light or dark.
  test('the default pair passes everywhere except the accepted light '
      'limits', () {
    const accepted = {
      ('income', 'surface-container-lowest'),
      ('income', 'surface'),
    };
    final pair = defaultIncomeExpensePair;
    final failures = <(String, String)>{};
    for (final theme in colorThemes) {
      for (final brightness in Brightness.values) {
        final dark = brightness == Brightness.dark;
        final colors = (dark ? AppColors.dark : AppColors.light)
            .withColorScheme(colorSchemeFor(theme.scheme, brightness))
            .withIncomeExpenseTones(dark ? pair.dark : pair.light);
        for (final (surfaceName, background) in [
          ('surface', colors.surface),
          ('surface-container-lowest', colors.surfaceContainerLowest),
        ]) {
          for (final (name, color, minimum) in [
            ('income-text', colors.incomeText, 4.5),
            ('expense-text', colors.expenseText, 4.5),
            ('income', colors.income, 3.0),
            ('expense', colors.expense, 3.0),
          ]) {
            if (contrastRatio(color, background) >= minimum) continue;
            expect(dark, isFalse, reason: '$name on $surfaceName in dark');
            failures.add((name, surfaceName));
          }
        }
      }
    }
    expect(failures.difference(accepted), isEmpty);
  });

  group('applying a pair', () {
    test('buildAppTheme sets the four tokens and leaves the rest', () {
      for (final pair in incomeExpensePairs) {
        for (final brightness in Brightness.values) {
          final dark = brightness == Brightness.dark;
          final tones = dark ? pair.dark : pair.light;
          final base = dark ? AppColors.dark : AppColors.light;
          final colors = buildAppTheme(
            brightness,
            incomeExpensePair: pair,
          ).extension<AppColors>()!;
          expect(colors.income, tones.income);
          expect(colors.incomeText, tones.incomeText);
          expect(colors.expense, tones.expense);
          expect(colors.expenseText, tones.expenseText);
          expect(colors.transfer, base.transfer);
          expect(colors.pending, base.pending);
          expect(colors.error, base.error);
          expect(colors.chart1, base.chart1);
        }
      }
    });

    test('no pair given is the default pair, equal to the plain tokens', () {
      for (final brightness in Brightness.values) {
        expect(
          buildAppTheme(brightness).extension<AppColors>(),
          buildAppTheme(
            brightness,
            incomeExpensePair: defaultIncomeExpensePair,
          ).extension<AppColors>(),
        );
      }
      expect(
        buildAppTheme(Brightness.light).extension<AppColors>(),
        AppColors.defaultLight,
      );
      expect(
        buildAppTheme(Brightness.dark).extension<AppColors>(),
        AppColors.defaultDark,
      );
    });

    test('the colour theme does not change the pair', () {
      final pair = incomeExpensePairNamed('red_green')!;
      for (final theme in colorThemes) {
        final colors = buildAppTheme(
          Brightness.light,
          colorTheme: theme.scheme,
          incomeExpensePair: pair,
        ).extension<AppColors>()!;
        expect(colors.incomeText, pair.light.incomeText);
        expect(colors.expenseText, pair.light.expenseText);
      }
    });
  });

  group('appIncomeExpensePairProvider', () {
    test('no stored id gives the default pair', () {
      expect(
        _container(null).read(appIncomeExpensePairProvider).id,
        defaultIncomeExpensePairId,
      );
    });

    test('a known id gives its pair', () {
      expect(
        _container('teal_orange').read(appIncomeExpensePairProvider).id,
        'teal_orange',
      );
    });

    test('an unknown id gives the default pair and keeps the stored '
        'value', () {
      final container = _container('zzz');
      expect(
        container.read(appIncomeExpensePairProvider).id,
        defaultIncomeExpensePairId,
      );
      expect(
        container.read(currentUserSettingsProvider).incomeExpenseColors,
        'zzz',
      );
    });
  });
}
