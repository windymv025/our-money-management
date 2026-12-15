import 'dart:async';

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/proposals/ai_proposal.dart';
import 'package:our_money/domain/proposals/meal_plan_proposal.dart';

/// A [ProposalRepository] for tests: the pending proposals are kept in
/// memory, every status write is recorded, and each answer can be set by
/// hand.
class FakeProposalRepository implements ProposalRepository {
  /// Creates the fake with [pending] proposals.
  new({
    List<AiProposal> pending = const [],
    List<MealPlanProposal> mealPlans = const [],
  }) : _pending = [...pending],
       _mealPlans = [...mealPlans];

  final List<AiProposal> _pending;
  final List<MealPlanProposal> _mealPlans;
  final StreamController<void> _changes = StreamController<void>.broadcast();

  /// The IDs given to [markConfirmed], in order.
  final List<String> confirmed = [];

  /// The IDs given to [markDismissed], in order.
  final List<String> dismissed = [];

  /// The answer of [markConfirmed] (success by default).
  Result<void, Failure> confirmResult = const Ok(null);

  /// The answer of [markDismissed] (success by default).
  Result<void, Failure> dismissResult = const Ok(null);

  /// Adds [proposal] to the pending ones.
  void add(AiProposal proposal) {
    _pending.add(proposal);
    _changes.add(null);
  }

  /// Adds [proposal] to the pending meal plan proposals.
  void addMealPlan(MealPlanProposal proposal) {
    _mealPlans.add(proposal);
    _changes.add(null);
  }

  @override
  Stream<List<MealPlanProposal>> watchPendingMealPlans(
    String householdId,
    String membershipId,
  ) async* {
    yield [..._mealPlans];
    await for (final _ in _changes.stream) {
      yield [..._mealPlans];
    }
  }

  @override
  Stream<List<AiProposal>> watchPending(
    String householdId,
    String membershipId,
  ) async* {
    yield [..._pending];
    await for (final _ in _changes.stream) {
      yield [..._pending];
    }
  }

  @override
  Future<Result<void, Failure>> markConfirmed(
    String householdId,
    String membershipId,
    String id,
  ) async {
    confirmed.add(id);
    if (confirmResult.isOk) {
      _pending.removeWhere((proposal) => proposal.id == id);
      _mealPlans.removeWhere((proposal) => proposal.id == id);
      _changes.add(null);
    }
    return confirmResult;
  }

  @override
  Future<Result<void, Failure>> markDismissed(
    String householdId,
    String membershipId,
    String id,
  ) async {
    dismissed.add(id);
    if (dismissResult.isOk) {
      _pending.removeWhere((proposal) => proposal.id == id);
      _mealPlans.removeWhere((proposal) => proposal.id == id);
      _changes.add(null);
    }
    return dismissResult;
  }
}
