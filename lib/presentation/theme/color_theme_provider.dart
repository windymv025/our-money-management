import 'package:flex_color_scheme/flex_color_scheme.dart' show FlexScheme;
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:our_money/app/providers.dart';
import 'package:our_money/presentation/theme/color_themes.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'color_theme_provider.g.dart';

/// Whether every colour theme is free for now (Vuong, 31/12/2026). Give
/// `false` to sell the `paid` ones again. Tests override it.
@Riverpod(keepAlive: true)
bool allColorThemesFree(Ref ref) => true;

/// Whether the user may use the `paid` colour themes: always while
/// [allColorThemesFree], else with the right plan ([paidThemesUnlocked]).
@Riverpod(keepAlive: true)
bool colorThemesUnlocked(Ref ref) =>
    ref.watch(allColorThemesFreeProvider) ||
    (ref.watch(paidThemesUnlockedProvider).value ?? false);

/// The colour theme the app is built from: the user's `theme_scheme`, or
/// deepBlue when none was chosen, the name is not known, or it is a paid
/// theme the user may not use. The stored value is never changed here.
@Riverpod(keepAlive: true)
FlexScheme appColorTheme(Ref ref) => resolveColorTheme(
  ref.watch(currentUserSettingsProvider.select((s) => s.themeScheme)),
  paidUnlocked: ref.watch(colorThemesUnlockedProvider),
);

/// The Income and Expense colours the app shows: the user's
/// `income_expense_colors`, or the default pair when none was chosen or the
/// id is not known. The stored value is never changed here.
@Riverpod(keepAlive: true)
IncomeExpensePair appIncomeExpensePair(Ref ref) => resolveIncomeExpensePair(
  ref.watch(currentUserSettingsProvider.select((s) => s.incomeExpenseColors)),
);
