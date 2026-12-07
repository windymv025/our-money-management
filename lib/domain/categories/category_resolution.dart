// Deleting a category and moving its transactions to another (Story 3.18,
// FR-12, AD-27): nothing is rewritten. A deleted category names the category
// that takes over (`replacedBy`), and `LedgerStore` resolves every
// `category_id` through [effectiveCategoryId] once, when it builds the
// entities. Pure functions of a ledger snapshot.

import 'package:meta/meta.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// The most `replaced_by` links [effectiveCategoryId] follows.
const int maxCategoryReplacementSteps = 10;

/// The ID of the hidden system category "Điều chỉnh số dư" of [kind] in
/// household [householdId] (like Money Manager's "Modified Bal."): a UUID
/// v5 of the household and the kind (AD-7), so two devices that create it
/// write one document.
String adjustmentCategoryId(String householdId, CategoryKind kind) =>
    companionId(householdId, 'adjustment-category:${kind.wireName}');

/// Whether [category] is a system category of household [householdId] (the
/// balance adjustment one): it is never deleted.
bool isSystemCategory(String householdId, Category category) =>
    category.id == adjustmentCategoryId(householdId, category.kind);

/// The category that stands for [categoryId] now: follows `replacedBy` from
/// a deleted category to the one that took over, at most
/// [maxCategoryReplacementSteps] times.
///
/// It stops at the last category it can read: at [categoryId] itself when
/// the map has no such category, when the category is live or names no
/// replacement, when the replacement is missing, or when the links run in a
/// loop (two devices deleting across each other offline). It never hangs.
String effectiveCategoryId(
  String categoryId,
  Map<String, Category> categoriesById,
) {
  var current = categoryId;
  final seen = <String>{current};
  for (var step = 0; step < maxCategoryReplacementSteps; step++) {
    final category = categoriesById[current];
    if (category == null || category.deletedAt == null) return current;
    final next = category.replacedBy;
    if (next == null || !categoriesById.containsKey(next) || !seen.add(next)) {
      return current;
    }
    current = next;
  }
  return current;
}

/// What deleting a category touches.
@immutable
final class CategoryDeletionImpact {
  /// Creates the impact.
  const new({
    required this.transactionCount,
    required this.children,
    required this.templateCount,
    required this.recurringRuleCount,
  });

  /// How many transactions the owner can see (the trash included, fees
  /// included) are filed under the category or one of its subcategories.
  final int transactionCount;

  /// The live subcategories that are deleted with it, in order.
  final List<Category> children;

  /// How many live templates point at the category or a subcategory.
  final int templateCount;

  /// How many live recurring rules point at the category or a subcategory.
  final int recurringRuleCount;

  @override
  bool operator ==(Object other) =>
      other is CategoryDeletionImpact &&
      other.transactionCount == transactionCount &&
      other.templateCount == templateCount &&
      other.recurringRuleCount == recurringRuleCount &&
      other.children.length == children.length &&
      [for (final c in other.children) c.id].join(',') ==
          [for (final c in children) c.id].join(',');

  @override
  int get hashCode => Object.hash(
    transactionCount,
    templateCount,
    recurringRuleCount,
    children.length,
  );

  @override
  String toString() =>
      'CategoryDeletionImpact(transactions: $transactionCount, '
      'children: ${children.length}, templates: $templateCount, '
      'rules: $recurringRuleCount)';
}

/// The live subcategories of category [categoryId], in order.
List<Category> liveChildrenOf(LedgerSnapshot snapshot, String categoryId) {
  final children = [
    for (final category in snapshot.categories)
      if (category.deletedAt == null &&
          category.id != categoryId &&
          parentOf(snapshot, category)?.id == categoryId)
        category,
  ]..sort(compareCategories);
  return children;
}

/// What deleting [categoryId] touches: the transactions, templates and
/// recurring rules filed under it or its live subcategories (by their
/// effective category) and the subcategories deleted with it.
CategoryDeletionImpact categoryDeletionImpact(
  LedgerSnapshot snapshot,
  String categoryId,
) {
  final children = liveChildrenOf(snapshot, categoryId);
  final group = {categoryId, for (final child in children) child.id};
  final byId = {
    for (final category in snapshot.categories) category.id: category,
  };
  bool inGroup(String? id) =>
      id != null && group.contains(effectiveCategoryId(id, byId));
  var transactions = 0;
  for (final transaction in snapshot.transactions) {
    final id = switch (transaction) {
      Income(:final categoryId) || Expense(:final categoryId) => categoryId,
      Transfer() => null,
    };
    if (inGroup(id)) transactions++;
  }
  return CategoryDeletionImpact(
    transactionCount: transactions,
    children: List.unmodifiable(children),
    templateCount: snapshot.templates
        .where((t) => t.deletedAt == null && inGroup(t.categoryId))
        .length,
    recurringRuleCount: snapshot.recurringRules
        .where((r) => r.deletedAt == null && inGroup(r.categoryId))
        .length,
  );
}

/// The categories that may take over the transactions of [categoryId]: live,
/// not hidden, not under a hidden parent, of the same kind, and neither the
/// category itself nor one of its subcategories; in tree order. Empty when
/// the snapshot does not have [categoryId].
List<Category> replacementChoices(LedgerSnapshot snapshot, String categoryId) {
  final category = snapshot.category(categoryId);
  if (category == null) return const [];
  return [
    for (final candidate in liveCategoriesInOrder(snapshot, category.kind))
      if (candidate.id != categoryId &&
          !candidate.hidden &&
          parentOf(snapshot, candidate)?.id != categoryId &&
          (parentOf(snapshot, candidate)?.hidden != true))
        candidate,
  ];
}

/// Whether the category [chosen] in an edit is the category [kept] the
/// record has now, and so may stay without being pickable (a hidden category
/// keeps its transactions). A deleted category cannot stay: the edit has to
/// pick one that is in use (Story 3.18).
bool isKeptCategory(LedgerSnapshot snapshot, String? chosen, String? kept) =>
    chosen == kept &&
    (chosen == null || snapshot.category(chosen)?.deletedAt == null);
