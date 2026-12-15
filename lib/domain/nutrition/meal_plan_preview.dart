// What a meal plan proposal would do to a profile's meals, as pure functions
// (Story 23.3, FR-79): S68 shows it and the apply use case writes it.

import 'package:meta/meta.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_totals.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/proposals/meal_plan_proposal.dart';

/// Why a proposal cannot be applied.
enum MealPlanProblem {
  /// The profile was deleted (or is not there) after the proposal.
  profileGone,

  /// A food of the proposal was deleted (or is not there).
  foodGone,
}

/// The live items a `replace` proposal takes out: open, planned items of the
/// profile in a (day, meal) pair the proposal has, except the items this very
/// proposal created (applying twice never removes its own items).
List<MealPlanItem> replacedItems(
  MealPlanProposal proposal,
  Iterable<MealPlanItem> items,
) {
  if (proposal.mode != MealPlanMode.replace) return const [];
  final pairs = {for (final item in proposal.items) (item.day, item.meal)};
  return [
    for (final item in items)
      if (item.deletedAt == null &&
          item.profileId == proposal.profileId &&
          item.status == ItemStatus.open &&
          !item.unplanned &&
          item.proposalId != proposal.id &&
          pairs.contains((item.occurredOn, item.meal)))
        item,
  ];
}

/// The first reason [proposal] cannot be applied, or `null`.
MealPlanProblem? mealPlanProblem(
  MealPlanProposal proposal, {
  required NutritionProfile? profile,
  required Map<String, NutritionFood> foods,
}) {
  if (profile == null || profile.deletedAt != null) {
    return MealPlanProblem.profileGone;
  }
  for (final item in proposal.items) {
    final food = foods[item.foodId];
    if (food == null || food.deletedAt != null) return MealPlanProblem.foodGone;
  }
  return null;
}

/// One line of a previewed day: a food in a meal, kept, new or to replace.
@immutable
final class PreviewLine {
  /// Creates a line.
  const new({
    required this.meal,
    required this.foodId,
    required this.quantity,
    required this.kcal,
    required this.replaced,
    required this.proposed,
  });

  /// The meal.
  final MealType meal;

  /// The food.
  final String foodId;

  /// The quantity in the unit of the food.
  final double quantity;

  /// Its kcal.
  final double kcal;

  /// Whether the apply takes it out ("Sẽ thay").
  final bool replaced;

  /// Whether it is one the AI proposes.
  final bool proposed;

  // Meal data: never printed.
  @override
  String toString() => 'PreviewLine()';
}

/// One day of the preview.
@immutable
final class MealPlanDayPreview {
  /// Creates a day.
  const new({
    required this.day,
    required this.kcal,
    required this.protein,
    required this.lines,
  });

  /// The day.
  final CalendarDay day;

  /// The kcal of the plan after the apply (every planned item that stays plus
  /// the proposed ones).
  final double kcal;

  /// The protein in grams after the apply.
  final double protein;

  /// The meals' lines, in meal order: existing, replaced, then proposed.
  final List<PreviewLine> lines;

  // Meal data: never printed.
  @override
  String toString() => 'MealPlanDayPreview(${day.iso})';
}

/// The preview of [proposal] day by day: the plan totals after the apply,
/// that is the items already there, minus the ones a `replace` takes out,
/// plus the proposed ones. [items] holds the household's items; [foods] holds
/// deleted foods too.
List<MealPlanDayPreview> mealPlanPreview(
  MealPlanProposal proposal,
  Iterable<MealPlanItem> items,
  Map<String, NutritionFood> foods,
) {
  final replaced = {for (final item in replacedItems(proposal, items)) item.id};
  final existing = [
    for (final item in items)
      if (item.deletedAt == null &&
          item.profileId == proposal.profileId &&
          !item.unplanned)
        item,
  ];
  final previews = <MealPlanDayPreview>[];
  for (final day in proposal.days) {
    final lines = <PreviewLine>[];
    var kcal = 0.0;
    var protein = 0.0;
    for (final meal in MealType.values) {
      for (final item in existing) {
        if (item.occurredOn != day || item.meal != meal) continue;
        final food = foods[item.foodId];
        if (food == null) continue;
        final nutrients = itemNutrients(item, food);
        final out = replaced.contains(item.id);
        if (!out) {
          kcal += nutrients.kcal;
          protein += nutrients.protein;
        }
        lines.add(
          PreviewLine(
            meal: meal,
            foodId: item.foodId,
            quantity: item.quantity,
            kcal: nutrients.kcal,
            replaced: out,
            proposed: false,
          ),
        );
      }
      for (final (index, proposed) in proposal.items.indexed) {
        if (proposed.day != day || proposed.meal != meal) continue;
        final food = foods[proposed.foodId];
        if (food == null) continue;
        // An item this proposal already created is among [existing]; skip
        // the proposed twin so a re-opened proposal does not count twice.
        final created = existing.any(
          (item) => item.id == nutritionProposalItemId(proposal.id, index),
        );
        if (created) continue;
        final nutrients = itemNutrients(
          MealPlanItem(
            id: '',
            profileId: proposal.profileId,
            occurredOn: day,
            meal: meal,
            foodId: proposed.foodId,
            quantity: proposed.quantity,
            editedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
          ),
          food,
        );
        kcal += nutrients.kcal;
        protein += nutrients.protein;
        lines.add(
          PreviewLine(
            meal: meal,
            foodId: proposed.foodId,
            quantity: proposed.quantity,
            kcal: nutrients.kcal,
            replaced: false,
            proposed: true,
          ),
        );
      }
    }
    previews.add(
      MealPlanDayPreview(day: day, kcal: kcal, protein: protein, lines: lines),
    );
  }
  return previews;
}
