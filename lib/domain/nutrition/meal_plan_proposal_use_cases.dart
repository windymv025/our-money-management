import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/meal_plan_preview.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/proposals/ai_proposal.dart';
import 'package:our_money/domain/proposals/meal_plan_proposal.dart';

/// What an applied meal plan proposal did.
final class MealPlanApplied {
  /// Creates the result.
  const new({required this.added, required this.firstDay});

  /// How many items the proposal added (the ones already there from an
  /// earlier apply do not count again).
  final int added;

  /// The first day of the proposal, which "Xem" opens.
  final CalendarDay firstDay;

  @override
  String toString() => 'MealPlanApplied()';
}

/// Applies a meal plan proposal (Story 23.3, AD-36): one write of the new
/// items and, for `replace`, the soft deletes of the open items they take the
/// place of; then the proposal becomes `confirmed`. Works offline.
final class MealPlanProposalUseCases {
  /// Creates the use cases.
  const new({required this.writer, required this.proposals});

  /// The gate every nutrition write goes through.
  final NutritionWriter writer;

  /// Where the proposal status is written.
  final ProposalRepository proposals;

  /// Applies [proposal] for the member [membershipId] of [householdId].
  ///
  /// [PermissionDeniedFailure] when [canEdit] is false (viewer or locked
  /// recorder, even for their own profile), [NotFoundFailure] when the
  /// profile or a food is gone or the proposal expired at [now]. Applying
  /// again writes nothing twice: an item whose ID is already stored is left
  /// as it is. [storedIds] holds the IDs of every stored item, deleted ones
  /// too (default: the IDs of [items]), so a deleted item stays deleted.
  Future<Result<MealPlanApplied, Failure>> apply({
    required MealPlanProposal proposal,
    required String householdId,
    required String membershipId,
    required bool canEdit,
    required DateTime now,
    required Iterable<MealPlanItem> items,
    required Map<String, NutritionFood> foods,
    required NutritionProfile? profile,
    Set<String>? storedIds,
  }) async {
    if (!canEdit) return const Err(PermissionDeniedFailure());
    if (proposal.isExpiredAt(now) ||
        mealPlanProblem(proposal, profile: profile, foods: foods) != null) {
      return const Err(NotFoundFailure());
    }
    final stored = storedIds ?? {for (final item in items) item.id};
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final created = <PlanItemChange>[];
    for (final (index, proposed) in proposal.items.indexed) {
      final id = nutritionProposalItemId(proposal.id, index);
      if (stored.contains(id)) continue;
      created.add(
        PlanItemChange.create(
          MealPlanItem(
            id: id,
            profileId: proposal.profileId,
            occurredOn: proposed.day,
            meal: proposed.meal,
            foodId: proposed.foodId,
            quantity: proposed.quantity,
            // The writer stamps the time.
            editedAt: epoch,
            cooking: proposed.cooking,
            note: proposed.note,
            origin: ItemOrigin.ai,
            proposalId: proposal.id,
          ),
        ),
      );
    }
    final changes = <NutritionChange>[
      for (final item in replacedItems(proposal, items))
        PlanItemChange.delete(item),
      ...created,
    ];
    if (changes.isNotEmpty) {
      final written = await writer.write(changes);
      if (written case Err(:final error)) return Err(error);
    }
    final marked = await proposals.markConfirmed(
      householdId,
      membershipId,
      proposal.id,
    );
    if (marked case Err(:final error)) return Err(error);
    return Ok(
      MealPlanApplied(added: created.length, firstDay: proposal.days.first),
    );
  }
}
