import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/domain/proposals/meal_plan_proposal.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/nutrition/meal_plan_proposal_providers.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the Ăn uống banner of the meal plan proposals waiting.
const ValueKey<String> mealPlanBannerKey = ValueKey('meal-plan-banner');

/// Key of the S42 card of the meal plan proposal [id].
ValueKey<String> mealPlanCardKey(String id) => ValueKey('meal-plan-card-$id');

/// The `proposal-banner` of S61 (Story 23.3): "1 thực đơn đề xuất từ AI". A
/// tap opens S68 of the proposal, or S42 when several wait. Nothing when
/// none waits.
class MealPlanBanner extends ConsumerWidget {
  /// Creates the banner.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(
      visibleMealPlansProvider.select((proposals) => proposals.length),
    );
    if (count == 0) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final text = l10n.mealPlanBannerCount(count);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.spaceMd,
        AppSpacing.spaceSm,
        AppSpacing.spaceMd,
        0,
      ),
      child: Semantics(
        container: true,
        button: true,
        label: text,
        excludeSemantics: true,
        child: Material(
          key: mealPlanBannerKey,
          color: colors.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(color: colors.outlineVariant),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: () {
              final proposals = ref.read(visibleMealPlansProvider);
              unawaited(
                context.push(
                  proposals.length == 1
                      ? AppRoutes.mealsProposal(proposals.first.id)
                      : AppRoutes.proposals,
                ),
              );
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spaceMd,
                  vertical: AppSpacing.spaceSmMd,
                ),
                child: Row(
                  children: [
                    Icon(
                      Symbols.auto_awesome_rounded,
                      color: colors.primary,
                      size: 24,
                    ),
                    const SizedBox(width: AppSpacing.spaceSm),
                    Expanded(
                      child: Text(
                        text,
                        style: AppTypography.labelLg.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    Icon(
                      Symbols.chevron_right_rounded,
                      color: colors.onSurfaceVariant,
                      size: 24,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The `proposal-card` of a meal plan proposal on S42: "Thực đơn N ngày cho
/// the name · M món"; a tap opens S68.
class MealPlanProposalCard extends ConsumerWidget {
  /// Creates the card of [proposal].
  const new({super.key, required this.proposal});

  /// The proposal shown.
  final MealPlanProposal proposal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final name =
        ref.watch(
          nutritionProfileProvider(proposal.profileId)
              .select((profile) => profile?.displayName),
        ) ??
        '';
    final text = l10n.mealPlanCardTitle(
      proposal.days.length,
      name,
      proposal.items.length,
    );
    return Semantics(
      container: true,
      button: true,
      label: text,
      excludeSemantics: true,
      child: Material(
        color: colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: colors.outlineVariant),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () =>
              unawaited(context.push(AppRoutes.mealsProposal(proposal.id))),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.spaceMd),
              child: Row(
                children: [
                  Icon(
                    Symbols.restaurant_rounded,
                    color: colors.primary,
                    size: 24,
                  ),
                  const SizedBox(width: AppSpacing.spaceSm),
                  Expanded(
                    child: Text(
                      text,
                      style: AppTypography.labelLg.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  Icon(
                    Symbols.chevron_right_rounded,
                    color: colors.onSurfaceVariant,
                    size: 24,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
