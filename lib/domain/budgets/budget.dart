import 'package:meta/meta.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/period.dart';

/// A budget (Ngân sách, Story 10.1): the spending limit of one expense
/// category for one period, labelled `YYYY-MM` ([periodLabelOf]). Its ID is
/// fixed by the pair (`budgetId`), so two devices that set it write one
/// document.
///
/// The limit a period without a budget of its own shows (copied from an
/// earlier period) is computed on read (`effectiveBudget`) and never stored.
/// Budgets live in the shared book only; the owner writes them.
@immutable
final class Budget {
  /// Creates a budget.
  const new({
    required this.id,
    required this.categoryId,
    required this.periodLabel,
    required this.amount,
    this.deletedAt,
  });

  /// The budget ID, a UUID v5 of the category and the period label.
  final String id;

  /// The expense category the limit is for.
  final String categoryId;

  /// The period the limit is for, `YYYY-MM`.
  final String periodLabel;

  /// The limit, more than zero, in the main currency of the household.
  final Money amount;

  /// When the budget was deleted (soft delete), or `null`.
  final DateTime? deletedAt;

  /// This budget with [deletedAt] changed.
  Budget withDeletedAt(DateTime? deletedAt) => Budget(
    id: id,
    categoryId: categoryId,
    periodLabel: periodLabel,
    amount: amount,
    deletedAt: deletedAt,
  );

  @override
  bool operator ==(Object other) =>
      other is Budget &&
      other.id == id &&
      other.categoryId == categoryId &&
      other.periodLabel == periodLabel &&
      other.amount == amount &&
      other.deletedAt == deletedAt;

  @override
  int get hashCode =>
      Object.hash(id, categoryId, periodLabel, amount, deletedAt);

  @override
  String toString() => 'Budget($id, $categoryId, $periodLabel, $amount)';
}

/// [InvalidDataFailure] unless [budget] is valid: a category, a period label
/// of the form `YYYY-MM` and an amount of more than zero.
Result<Budget, Failure> validateBudget(Budget budget) {
  if (budget.categoryId.isEmpty ||
      !isPeriodLabel(budget.periodLabel) ||
      budget.amount.minor <= 0) {
    return const Err(InvalidDataFailure());
  }
  return Ok(budget);
}
