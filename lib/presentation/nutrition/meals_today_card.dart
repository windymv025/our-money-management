import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/domain/nutrition/meals_today.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/nutrition/nutrition_today_tab.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the "Hôm nay ăn gì" card.
const ValueKey<String> mealsTodayCardKey = ValueKey('meals-today-card');

/// How many people the card lists; the rest is "+N người".
const int mealsTodayCardPeople = 4;

/// The hub's `meals-today-card` "Hôm nay ăn gì" (UX-DR530): the next meal by
/// the clock and its dishes, then each person's kcal and status. It shows
/// nothing while the module is off or there is no profile. A tap opens the
/// Today tab on today.
class MealsTodayCard extends ConsumerWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(homeMealsProvider);
    if (data == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final colors = context.appColors;
    final meal = mealName(l10n, data.meal);
    final names = {
      for (final profile in ref.watch(liveProfilesProvider))
        profile.id: profile.displayName,
    };
    final shown = data.intakes.take(mealsTodayCardPeople).toList();
    final more = data.intakes.length - shown.length;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.spaceMd),
      child: InkWell(
        key: mealsTodayCardKey,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
        onTap: () {
          ref.read(mealsViewProvider.notifier).select(null);
          ref.read(mealsTabSelectionProvider.notifier).select(MealsTab.today);
          unawaited(context.push(AppRoutes.meals));
        },
        child: GroupedList(
          sections: [
            GroupedListSection(
              title: l10n.mealsHomeTitle,
              rows: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.spaceMd),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(
                        child: Icon(
                          Symbols.restaurant_rounded,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      Expanded(
                        child: Text(
                          data.dishes.isEmpty
                              ? l10n.mealsHomeNoDishes(meal)
                              : l10n.mealsHomeNext(
                                  meal,
                                  data.dishes.join(', '),
                                ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyLg.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                for (final intake in shown)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.spaceMd,
                      vertical: AppSpacing.spaceSm,
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.spaceSm,
                      runSpacing: AppSpacing.spaceXs,
                      children: [
                        Text(
                          '${names[intake.profileId] ?? ''}: '
                          '${_kcal(l10n, intake, locale)}',
                          style: AppTypography.bodyMd.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                        IntakeStatusTag(status: intake.status),
                      ],
                    ),
                  ),
                if (more > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.spaceMd,
                      vertical: AppSpacing.spaceSm,
                    ),
                    child: Text(
                      l10n.mealsHomeMore(more),
                      style: AppTypography.bodyMd.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _kcal(AppLocalizations l10n, PersonIntake intake, String locale) =>
    l10n.mealsIntakeOf(
      formatWhole(intake.kcal, locale),
      formatWhole(intake.dailyTarget, locale),
    );
