// The budget against the real spend (Story 10.2): for a period, each expense
// category's limit next to what was spent, what is left or by how much it is
// over. A pure function of a ledger snapshot, computed on every read and never
// stored (AD-11).

import 'package:meta/meta.dart';
import 'package:our_money/domain/budgets/budget_use_cases.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/reports/event_scope.dart';

/// One expense category with a budget in a period: its [limit], what was
/// [spent] and whether the limit was [copied] from an earlier period. Amounts
/// are minor units of the household's main currency.
@immutable
final class BudgetLine {
  /// Creates the line.
  const new({
    required this.categoryId,
    required this.limit,
    required this.spent,
    required this.copied,
  });

  /// The top-level expense category.
  final String categoryId;

  /// The limit of the period (more than 0).
  final int limit;

  /// What the category's expense of the period adds up to, as in the
  /// reports; 0 or less after refunds.
  final int spent;

  /// Whether [limit] comes from an earlier period ("Sao từ Kỳ trước").
  final bool copied;

  /// What is left of the limit; negative when [over].
  int get remaining => limit - spent;

  /// Whether the spend is above the limit (equal is not over).
  bool get over => spent > limit;

  /// By how much the spend is above the limit; 0 when it is not.
  int get overBy => over ? spent - limit : 0;

  @override
  bool operator ==(Object other) =>
      other is BudgetLine &&
      other.categoryId == categoryId &&
      other.limit == limit &&
      other.spent == spent &&
      other.copied == copied;

  @override
  int get hashCode => Object.hash(categoryId, limit, spent, copied);

  // An amount is kept out of logs.
  @override
  String toString() => 'BudgetLine($categoryId)';
}

/// The budgets of a period against the spend ([budgetProgress]).
@immutable
final class BudgetProgress {
  /// Creates the progress.
  new({List<BudgetLine> lines = const [], List<String> unset = const []})
    : lines = List.unmodifiable(lines),
      unset = List.unmodifiable(unset);

  /// The categories with a budget, in the order of the categories.
  final List<BudgetLine> lines;

  /// The categories without a budget ("Chưa đặt"), in the same order.
  final List<String> unset;

  /// Whether no category has a budget.
  bool get isEmpty => lines.isEmpty;

  /// The limits of [lines] added up.
  int get totalLimit => lines.fold(0, (sum, line) => sum + line.limit);

  /// What the categories of [lines] spent, added up.
  int get totalSpent => lines.fold(0, (sum, line) => sum + line.spent);

  /// What is left of [totalLimit]; negative when [totalOver].
  int get totalRemaining => totalLimit - totalSpent;

  /// Whether the total spend is above the total limit.
  bool get totalOver => totalSpent > totalLimit;

  /// The lines whose spend is above their limit.
  List<BudgetLine> get overLines => [
    for (final line in lines)
      if (line.over) line,
  ];

  /// The overspend of every line [overLines] added up.
  int get overTotal => overLines.fold(0, (sum, line) => sum + line.overBy);

  @override
  bool operator ==(Object other) =>
      other is BudgetProgress &&
      _same(other.lines, lines) &&
      _same(other.unset, unset);

  @override
  int get hashCode => Object.hash(Object.hashAll(lines), Object.hashAll(unset));

  // Amounts are kept out of logs.
  @override
  String toString() =>
      'BudgetProgress(${lines.length} lines, ${unset.length} not set)';

  static bool _same<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The budgets of the period labelled [periodLabel] against the spend from
/// [from] to [to] (the days of that period), for every top-level expense
/// category that is not hidden or deleted.
///
/// - The limit is [effectiveBudget] (a limit copied from an earlier period
///   included). A category without one is in [BudgetProgress.unset], with no
///   line and nothing in the totals.
/// - The spend is the category's row of [categoryBreakdown] for the same days
///   and the same [excludeAdjustments], so the budget and the report always
///   agree: subcategories add to their parent, a negative amount subtracts
///   directly, other currencies are converted at the stored rate, and only
///   what the viewer may see counts. A transfer counted as an expense has a
///   row of its own there and never counts toward a category budget.
/// - What is left or overspent never moves to another period.
BudgetProgress budgetProgress(
  LedgerSnapshot snapshot, {
  required String periodLabel,
  required CalendarDay from,
  required CalendarDay to,
  required String mainCurrency,
  bool excludeAdjustments = false,
  EventScope eventScope = EventScope.all,
}) {
  final breakdown = categoryBreakdown(
    snapshot,
    from: from,
    to: to,
    mainCurrency: mainCurrency,
    kind: CategoryKind.expense,
    subcategories: false,
    excludeAdjustments: excludeAdjustments,
    eventScope: eventScope,
  );
  final spent = {
    for (final row in breakdown.rows)
      if (!row.isAccount) row.categoryId: row.amount,
  };
  final lines = <BudgetLine>[];
  final unset = <String>[];
  for (final node in categoryTree(snapshot, CategoryKind.expense).active) {
    final id = node.parent.id;
    final limit = effectiveBudget(snapshot, id, periodLabel);
    // A limit in another currency cannot be compared with the main-currency
    // spend, so it counts as not set.
    if (limit == null || limit.amount.currency != mainCurrency) {
      unset.add(id);
      continue;
    }
    lines.add(
      BudgetLine(
        categoryId: id,
        limit: limit.amount.minor,
        spent: spent[id] ?? 0,
        copied: limit.copied,
      ),
    );
  }
  return BudgetProgress(lines: lines, unset: unset);
}
