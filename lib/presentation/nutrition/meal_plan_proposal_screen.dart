import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/meal_plan_preview.dart';
import 'package:our_money/domain/nutrition/meal_plan_proposal.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_totals.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/nutrition/meal_plan_proposal_providers.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/nutrition/nutrition_today_tab.dart'
    show IntakeStatusTag;
import 'package:our_money/presentation/proposals/proposals_providers.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the button "Áp dụng" of S68.
const ValueKey<String> mealPlanApplyKey = ValueKey('meal-plan-apply');

/// Key of the button "Bỏ" of S68.
const ValueKey<String> mealPlanDismissKey = ValueKey('meal-plan-dismiss');

/// Key of the warning line of S68.
const ValueKey<String> mealPlanProblemKey = ValueKey('meal-plan-problem');

/// Key of the line shown to a member who cannot apply.
const ValueKey<String> mealPlanReadOnlyKey = ValueKey('meal-plan-read-only');

/// Key of the preview of [day] (`YYYY-MM-DD`).
ValueKey<String> mealPlanDayKey(String day) => ValueKey('meal-plan-day-$day');

/// Key of the "Sẽ thay" tag of a replaced row.
const ValueKey<String> mealPlanReplaceTagKey = ValueKey('meal-plan-replace');

/// The widest S68 gets: on an expanded window it is a 720 wide column.
const double mealPlanMaxWidth = 720;

/// S68, "Thực đơn AI đề xuất" (Story 23.3, FR-79), at
/// `/household/meals/proposal/:id`: who the plan is for, the days with the
/// totals after the apply, then Áp dụng and Bỏ.
class MealPlanProposalScreen extends StatelessWidget {
  /// Creates the screen of proposal [proposalId].
  const new({super.key, required this.proposalId});

  /// The proposal shown.
  final String proposalId;

  @override
  Widget build(BuildContext context) => DestinationPage(
    destination: AppDestination.meals,
    title: AppLocalizations.of(context).mealPlanTitle,
    body: (context, padding) =>
        MealPlanProposalBody(proposalId: proposalId, padding: padding),
  );
}

/// The content of S68, keeping [padding] clear of the bars.
class MealPlanProposalBody extends ConsumerStatefulWidget {
  /// Creates the content.
  const new({
    super.key,
    required this.proposalId,
    this.padding = EdgeInsets.zero,
  });

  /// The proposal shown.
  final String proposalId;

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  ConsumerState<MealPlanProposalBody> createState() =>
      _MealPlanProposalBodyState();
}

class _MealPlanProposalBodyState extends ConsumerState<MealPlanProposalBody> {
  bool _busy = false;

  Future<void> _apply(MealPlanView view) async {
    final useCases = ref.read(mealPlanProposalUseCasesProvider);
    final scope = ref.read(ledgerScopeProvider);
    // Without the stored items (deleted ones too) an apply could bring back
    // an item the member deleted, so it waits for the store.
    final stored = readyNutrition(ref.read(nutritionStateProvider));
    if (_busy || useCases == null || scope == null || stored == null) return;
    setState(() => _busy = true);
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final byDay = ref.read(mealsItemsByDayProvider);
    final result = await useCases.apply(
      proposal: view.proposal,
      householdId: scope.householdId,
      membershipId: scope.membershipId,
      canEdit: ref.read(canEditMealsProvider),
      now: ref.read(appClockProvider)(),
      items: [for (final day in view.proposal.days) ...?byDay[day]],
      foods: ref.read(mealsFoodsByIdProvider),
      profile: view.profile,
      storedIds: stored.items.keys.toSet(),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    messenger.hideCurrentSnackBar();
    switch (result) {
      case Ok(:final value):
        ref.read(confirmedProposalsProvider.notifier).add(view.proposal.id);
        final day = value.firstDay;
        messenger.showSnackBar(
          SnackBar(
            key: const ValueKey('meal-plan-applied-snackbar'),
            content: Text(l10n.mealPlanApplied(view.proposal.items.length)),
            action: SnackBarAction(
              key: const ValueKey('meal-plan-see'),
              label: l10n.mealPlanSee,
              onPressed: () {
                ref.read(mealsDayProvider.notifier).select(day);
                router.go(AppRoutes.meals);
              },
            ),
          ),
        );
        if (router.canPop()) {
          router.pop();
        } else {
          router.go(AppRoutes.meals);
        }
      case Err(:final error):
        messenger.showSnackBar(
          SnackBar(content: Text(failureMessage(l10n, error))),
        );
    }
  }

  void _dismiss(MealPlanProposal proposal) {
    ref.read(dismissedProposalsProvider.notifier).dismiss(proposal.id);
    final l10n = AppLocalizations.of(context);
    final router = GoRouter.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('proposal-dismissed-snackbar'),
          duration: proposalUndoWindow,
          content: Text(l10n.proposalDismissedSnack),
          action: SnackBarAction(
            key: const ValueKey('proposal-undo'),
            label: l10n.proposalUndo,
            onPressed: () =>
                ref.read(dismissedProposalsProvider.notifier).undo(proposal.id),
          ),
        ),
      );
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(AppRoutes.meals);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final view = ref.watch(mealPlanViewProvider(widget.proposalId));
    if (view == null) {
      return Padding(
        padding: widget.padding,
        child: Center(
          child: Text(
            l10n.mealPlanMissing,
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    final canEdit = ref.watch(canEditMealsProvider);
    final problem = view.problem;
    final canApply = canEdit && problem == null;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: mealPlanMaxWidth),
        child: ListView(
          padding: widget.padding.add(const EdgeInsets.all(AppSpacing.spaceMd)),
          children: [
            _Header(view: view),
            const SizedBox(height: AppSpacing.spaceSm),
            if (problem != null)
              _Notice(
                key: mealPlanProblemKey,
                icon: Symbols.warning_rounded,
                text: switch (problem) {
                  MealPlanProblem.foodGone => l10n.mealPlanProblemFood,
                  MealPlanProblem.profileGone => l10n.mealPlanProblemProfile,
                },
              )
            else if (!canEdit)
              _Notice(
                key: mealPlanReadOnlyKey,
                icon: Symbols.lock_rounded,
                text: l10n.mealPlanReadOnly,
              ),
            for (final day in view.days) ...[
              const SizedBox(height: AppSpacing.spaceSm),
              _DayPreview(day: day, profileId: view.proposal.profileId),
            ],
            if (view.proposal.note case final note?) ...[
              const SizedBox(height: AppSpacing.spaceSm),
              _NoteBox(note: note),
            ],
            const SizedBox(height: AppSpacing.spaceMd),
            Row(
              children: [
                Expanded(
                  child: TonalButton(
                    key: mealPlanDismissKey,
                    onPressed: _busy ? null : () => _dismiss(view.proposal),
                    child: Text(l10n.mealPlanDismiss),
                  ),
                ),
                if (canApply) ...[
                  const SizedBox(width: AppSpacing.spaceSm),
                  Expanded(
                    child: FilledButton(
                      key: mealPlanApplyKey,
                      onPressed: _busy ? null : () => unawaited(_apply(view)),
                      child: Text(l10n.mealPlanApply),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const new({required this.view});

  final MealPlanView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = ref.watch(appLanguageProvider);
    final proposal = view.proposal;
    final days = proposal.days;
    String day(CalendarDay value) =>
        formatDay(value.year, value.month, value.day, language);
    final created = DateFormat(
      'dd/MM HH:mm',
      'en_US',
    ).format(proposal.createdAt.toLocal());
    final style = AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.mealPlanFor(view.profile?.displayName ?? ''),
              style: AppTypography.headlineSm.copyWith(color: colors.onSurface),
            ),
            const SizedBox(height: AppSpacing.space2xs),
            Text(
              l10n.mealPlanRange(day(days.first), day(days.last)),
              style: style,
            ),
            if (proposal.clientName.isNotEmpty)
              Text(
                l10n.mealPlanFrom(proposal.clientName, created),
                style: style,
              ),
            Text(
              proposal.mode == MealPlanMode.add
                  ? l10n.mealPlanModeAdd
                  : l10n.mealPlanModeReplace,
              style: style,
            ),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const new({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceSm),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Icon(icon, size: 20, color: colors.expenseText),
            ),
            const SizedBox(width: AppSpacing.spaceSm),
            Expanded(
              child: Text(
                text,
                style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoteBox extends StatelessWidget {
  const new({required this.note});

  final String note;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.mealPlanNoteTitle,
              style: AppTypography.labelLg.copyWith(color: colors.onSurface),
            ),
            const SizedBox(height: AppSpacing.space2xs),
            Text(
              note,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// DESIGN `meal-plan-preview`: one day with the totals after the apply, its
/// status against the target and its meals.
class _DayPreview extends ConsumerWidget {
  const new({required this.day, required this.profileId});

  final MealPlanDayPreview day;
  final String profileId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final locale = Localizations.localeOf(context).toString();
    final language = ref.watch(appLanguageProvider);
    final foods = ref.watch(mealsFoodsByIdProvider);
    final plan = ref.watch(profilePlanProvider(profileId));
    final title = formatDay(day.day.year, day.day.month, day.day.day, language);
    return DecoratedBox(
      key: mealPlanDayKey(day.day.iso),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: AppTypography.headlineSm.copyWith(color: colors.onSurface),
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            if (plan != null) ...[
              Text(
                l10n.mealPlanDayKcal(
                  formatWhole(day.kcal, locale),
                  formatWhole(plan.dailyTarget, locale),
                ),
                style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
              ),
              Text(
                l10n.mealsIntakeProtein(
                  formatWhole(day.protein, locale),
                  formatWhole(plan.proteinG, locale),
                ),
                style: AppTypography.bodyMd.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.spaceXs),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: IntakeStatusTag(status: dayStatus(day.kcal, plan)),
              ),
            ],
            for (final meal in MealType.values)
              if (day.lines.any((line) => line.meal == meal)) ...[
                const SizedBox(height: AppSpacing.spaceSm),
                Text(
                  mealName(l10n, meal),
                  style: AppTypography.labelLg.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                for (final line in day.lines.where((l) => l.meal == meal))
                  _LineRow(line: line, foods: foods, locale: locale),
              ],
          ],
        ),
      ),
    );
  }
}

class _LineRow extends StatelessWidget {
  const new({required this.line, required this.foods, required this.locale});

  final PreviewLine line;
  final Map<String, NutritionFood> foods;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final food = foods[line.foodId];
    final name = food?.name ?? '';
    final unit = food?.unit ?? '';
    final style = AppTypography.bodyMd.copyWith(
      color: line.replaced ? colors.onSurfaceVariant : colors.onSurface,
      decoration: line.replaced ? TextDecoration.lineThrough : null,
    );
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.space2xs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$name · ${quantityText(l10n, line.quantity, unit, locale)}',
              style: style,
            ),
          ),
          if (line.replaced)
            DecoratedBox(
              key: mealPlanReplaceTagKey,
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadius.full),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spaceSm,
                  vertical: AppSpacing.space2xs,
                ),
                child: Text(
                  l10n.mealPlanWillReplace,
                  style: AppTypography.labelSm.copyWith(
                    color: colors.expenseText,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
