// The budget use cases (Story 10.1): set the limit of an expense category for
// a period. Only the owner writes budgets; the screen and the rules check the
// role.

import 'package:our_money/domain/budgets/budget.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';

/// The budgets that are not deleted, in order: by period label, then
/// category ID.
List<Budget> liveBudgets(LedgerSnapshot snapshot) => List.unmodifiable(
  snapshot.budgets.where((budget) => budget.deletedAt == null).toList()
    ..sort((a, b) {
      final byPeriod = a.periodLabel.compareTo(b.periodLabel);
      return byPeriod != 0 ? byPeriod : a.categoryId.compareTo(b.categoryId);
    }),
);

/// The limit that counts for a category in a period, and whether it was
/// copied from an earlier period.
typedef EffectiveBudget = ({Money amount, bool copied});

/// The limit of [categoryId] for the period labelled [periodLabel]: the live
/// budget of that label, else the limit of the nearest label before it
/// (`copied` is true), else `null` (not set). Computed on read, never stored;
/// what was left or overspent never carries over.
EffectiveBudget? effectiveBudget(
  LedgerSnapshot snapshot,
  String categoryId,
  String periodLabel,
) {
  Budget? best;
  for (final budget in snapshot.budgets) {
    if (budget.deletedAt != null ||
        budget.categoryId != categoryId ||
        budget.periodLabel.compareTo(periodLabel) > 0) {
      continue;
    }
    if (best == null || budget.periodLabel.compareTo(best.periodLabel) > 0) {
      best = budget;
    }
  }
  if (best == null) return null;
  return (amount: best.amount, copied: best.periodLabel != periodLabel);
}

/// The live budget of [categoryId] with exactly the label [periodLabel], or
/// `null`: the one a save of that pair changes.
Budget? ownBudget(
  LedgerSnapshot snapshot,
  String categoryId,
  String periodLabel,
) {
  final budget = snapshot.budget(budgetId(categoryId, periodLabel));
  return budget == null || budget.deletedAt != null ? null : budget;
}

/// Sets the limit of an expense category for a period (the owner).
///
/// The budget ID comes from the pair (`budgetId`): a pair without a budget
/// gets one created, a pair with one gets it updated, so there is never a
/// second document. [InvalidDataFailure], with nothing written, when:
///
/// - the period label is not `YYYY-MM`, or the amount is zero or less;
/// - the category does not exist, is deleted, is a subcategory, or is not an
///   expense category.
///
/// Nothing is written when the amount did not change.
final class SetBudget {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Sets [amount] (in the main currency of the household) as the limit of
  /// [categoryId] for [periodLabel].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required String categoryId,
    required String periodLabel,
    required Money amount,
  }) async {
    final category = snapshot.category(categoryId);
    if (category == null ||
        category.deletedAt != null ||
        category.parentId != null ||
        category.kind != CategoryKind.expense) {
      return const Err(InvalidDataFailure());
    }
    final budget = Budget(
      id: budgetId(categoryId, periodLabel),
      categoryId: categoryId,
      periodLabel: periodLabel,
      amount: amount,
    );
    if (validateBudget(budget).isErr) return const Err(InvalidDataFailure());
    final stored = snapshot.budget(budget.id);
    final LedgerChange change;
    if (stored == null) {
      change = BudgetChange.create(budget);
    } else {
      if (stored.deletedAt == null && stored.amount == amount) {
        return const Ok(null);
      }
      change = BudgetChange.update(before: stored, after: budget);
    }
    final result = await _writer.write([LedgerOperation(change)]);
    return result.map((_) {});
  }
}

/// Every budget use case of Story 10.1, on one writer.
final class BudgetUseCases {
  /// Creates the use cases writing through [writer].
  new(LedgerWriter writer) : set = SetBudget(writer);

  /// See [SetBudget].
  final SetBudget set;
}
