import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/nutrition/meal_plan_preview.dart';
import 'package:our_money/domain/nutrition/meal_plan_proposal_use_cases.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/proposals/meal_plan_proposal.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/proposals/proposals_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'meal_plan_proposal_providers.g.dart';

/// The signed-in member's `pending` meal plan proposals in the open
/// household, newest first, expired ones included (see
/// [visibleMealPlans]); empty without a household.
@riverpod
Stream<List<MealPlanProposal>> pendingMealPlans(Ref ref) {
  final scope = ref.watch(ledgerScopeProvider);
  if (scope == null) return Stream.value(const []);
  return ref
      .watch(proposalRepositoryProvider)
      .watchPendingMealPlans(scope.householdId, scope.membershipId);
}

/// The meal plan proposals that show: pending, not expired, not just
/// dismissed and not confirmed. Empty while Ăn uống is off.
@riverpod
List<MealPlanProposal> visibleMealPlans(Ref ref) {
  if (!ref.watch(nutritionEnabledProvider)) return const [];
  final all = ref.watch(pendingMealPlansProvider).value ?? const [];
  final hidden = {
    ...ref.watch(dismissedProposalsProvider),
    ...ref.watch(confirmedProposalsProvider),
  };
  final now = ref.watch(appClockProvider)();
  return [
    for (final proposal in all)
      if (!proposal.isExpiredAt(now) && !hidden.contains(proposal.id)) proposal,
  ];
}

/// The visible meal plan proposal [id], or `null`.
@riverpod
MealPlanProposal? mealPlanProposal(Ref ref, String id) {
  for (final proposal in ref.watch(visibleMealPlansProvider)) {
    if (proposal.id == id) return proposal;
  }
  return null;
}

/// What S68 shows for a proposal: the day previews, and why it cannot be
/// applied, if so.
typedef MealPlanView = ({
  MealPlanProposal proposal,
  NutritionProfile? profile,
  MealPlanProblem? problem,
  List<MealPlanDayPreview> days,
});

/// The preview of the meal plan proposal [id], or `null` when it is not
/// there. Derived here once per change of the meals, never in `build`.
@riverpod
MealPlanView? mealPlanView(Ref ref, String id) {
  final proposal = ref.watch(mealPlanProposalProvider(id));
  if (proposal == null) return null;
  final byDay = ref.watch(mealsItemsByDayProvider);
  final foods = ref.watch(mealsFoodsByIdProvider);
  final profile = ref.watch(nutritionProfileProvider(proposal.profileId));
  final items = [for (final day in proposal.days) ...?byDay[day]];
  return (
    proposal: proposal,
    profile: profile,
    problem: mealPlanProblem(proposal, profile: profile, foods: foods),
    days: mealPlanPreview(proposal, items, foods),
  );
}

/// The apply use case, or `null` while there is no writer.
@riverpod
MealPlanProposalUseCases? mealPlanProposalUseCases(Ref ref) {
  final writer = ref.watch(nutritionWriterProvider);
  if (writer == null) return null;
  return MealPlanProposalUseCases(
    writer: writer,
    proposals: ref.watch(proposalRepositoryProvider),
  );
}
