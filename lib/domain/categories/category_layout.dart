// The two-level category lists (FR-12): the categories screen, the pickers
// of the record form and the "Parent › Child" label. Pure functions of a
// ledger snapshot.

import 'package:meta/meta.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';

/// The key of the collapsed "hidden" section of the expense categories.
const String hiddenExpenseCategoriesKey = '_hidden_categories_expense';

/// The key of the collapsed "hidden" section of the income categories.
const String hiddenIncomeCategoriesKey = '_hidden_categories_income';

/// The key of the collapsed "hidden" section of the categories of [kind].
String hiddenCategoriesKeyOf(CategoryKind kind) => switch (kind) {
  CategoryKind.expense => hiddenExpenseCategoriesKey,
  CategoryKind.income => hiddenIncomeCategoriesKey,
};

/// The separator of a subcategory label, "Parent › Child".
const String categoryLabelSeparator = ' › ';

/// Orders two categories by (`sortOrder`, name, id).
int compareCategories(Category a, Category b) {
  final bySort = a.sortOrder.compareTo(b.sortOrder);
  if (bySort != 0) return bySort;
  final byName = a.name.compareTo(b.name);
  if (byName != 0) return byName;
  return a.id.compareTo(b.id);
}

/// The live category of the same kind that [category]'s `parentId` names,
/// or `null` when there is none (no parent, itself, missing, deleted or of
/// the other kind).
Category? _linkedParent(LedgerSnapshot snapshot, Category category) {
  final parentId = category.parentId;
  if (parentId == null || parentId == category.id) return null;
  final parent = snapshot.category(parentId);
  if (parent == null ||
      parent.deletedAt != null ||
      parent.kind != category.kind) {
    return null;
  }
  return parent;
}

/// The parent of [category] when it is a subcategory, or `null` when it
/// shows as a top-level category.
///
/// A category is a subcategory only when its `parentId` names a live
/// category of the same kind that itself shows as top-level; otherwise (the
/// parent is missing, deleted, of the other kind, or itself a subcategory)
/// it shows as a top-level category. Following the parent links up to the
/// first category with no usable parent (or into a loop, whose categories
/// count as top-level), a category an odd number of links away is a
/// subcategory and one an even number away is top-level. So there are never
/// more than two levels, and every category shown as top-level can take
/// subcategories.
Category? parentOf(LedgerSnapshot snapshot, Category category) {
  final parent = _linkedParent(snapshot, category);
  if (parent == null) return null;
  final path = <String>[category.id];
  var current = parent;
  while (true) {
    final seenAt = path.indexOf(current.id);
    if (seenAt == 0) return null; // [category] is on a loop: top-level.
    if (seenAt > 0) {
      // A loop above: its first category reached is top-level.
      return seenAt.isOdd ? parent : null;
    }
    path.add(current.id);
    final next = _linkedParent(snapshot, current);
    if (next == null) {
      // `current`, path.length - 1 links up, is top-level.
      return (path.length - 1).isOdd ? parent : null;
    }
    current = next;
  }
}

/// A top-level category with its subcategories, in order.
@immutable
final class CategoryNode {
  /// Creates the node of [parent].
  const new(this.parent, this.children);

  /// The top-level category.
  final Category parent;

  /// Its subcategories, in order.
  final List<Category> children;
}

/// One entry of the "hidden" section of the categories screen.
@immutable
final class HiddenCategory {
  /// Creates the entry.
  const new(this.category, {this.parent, this.children = const []});

  /// The hidden category.
  final Category category;

  /// For a hidden subcategory of a shown parent: that parent; `null` for a
  /// hidden top-level category.
  final Category? parent;

  /// For a hidden top-level category: every live subcategory, hidden or
  /// not, in order. Empty for a hidden subcategory.
  final List<Category> children;
}

/// The categories of one kind as the categories screen lists them.
@immutable
final class CategoryTree {
  /// Creates the tree.
  const new({required this.active, required this.hidden});

  /// The shown top-level categories, each with its shown subcategories.
  final List<CategoryNode> active;

  /// The "hidden" section in tree order: each hidden top-level category
  /// (with all its live subcategories) and each hidden subcategory of a
  /// shown parent.
  final List<HiddenCategory> hidden;

  /// Whether the kind has no live category at all.
  bool get isEmpty => active.isEmpty && hidden.isEmpty;
}

/// The live categories of [kind] as nodes: every top-level category, in
/// order, with its live subcategories, in order. Hidden ones included.
List<CategoryNode> _liveTree(LedgerSnapshot snapshot, CategoryKind kind) {
  final live = [
    for (final category in snapshot.categories)
      if (category.deletedAt == null && category.kind == kind) category,
  ];
  final parents = <Category>[];
  final childrenOf = <String, List<Category>>{};
  for (final category in live) {
    final parent = parentOf(snapshot, category);
    if (parent == null) {
      parents.add(category);
    } else {
      (childrenOf[parent.id] ??= []).add(category);
    }
  }
  parents.sort(compareCategories);
  return [
    for (final parent in parents)
      CategoryNode(
        parent,
        List.unmodifiable(
          (childrenOf[parent.id] ?? const <Category>[]).toList()
            ..sort(compareCategories),
        ),
      ),
  ];
}

/// The live categories of [kind] in tree order: each top-level category,
/// in order, then its live subcategories, in order. Hidden ones included.
List<Category> liveCategoriesInOrder(
  LedgerSnapshot snapshot,
  CategoryKind kind,
) => [
  for (final node in _liveTree(snapshot, kind)) ...[
    node.parent,
    ...node.children,
  ],
];

/// The categories of [kind] as the categories screen lists them; deleted
/// categories left out.
CategoryTree categoryTree(LedgerSnapshot snapshot, CategoryKind kind) {
  final active = <CategoryNode>[];
  final hidden = <HiddenCategory>[];
  for (final node in _liveTree(snapshot, kind)) {
    if (node.parent.hidden) {
      hidden.add(HiddenCategory(node.parent, children: node.children));
      continue;
    }
    active.add(
      CategoryNode(
        node.parent,
        List.unmodifiable([
          for (final child in node.children)
            if (!child.hidden) child,
        ]),
      ),
    );
    for (final child in node.children) {
      if (child.hidden) hidden.add(HiddenCategory(child, parent: node.parent));
    }
  }
  return CategoryTree(
    active: List.unmodifiable(active),
    hidden: List.unmodifiable(hidden),
  );
}

/// A top-level category a picker offers, with the subcategories it offers
/// under it.
@immutable
final class PickableCategory {
  /// Creates the entry.
  const new(this.parent, this.children);

  /// The top-level category.
  final Category parent;

  /// The subcategories offered under it, in order.
  final List<Category> children;
}

/// What the category pickers of the record form offer for [kind] (Story
/// 3.8): every shown top-level category with its shown subcategories. A
/// hidden category, or any child of a hidden parent, is not offered. When
/// [subcategoriesEnabled] is false (the household setting "Danh mục con"
/// is off), only the top-level categories are offered.
List<PickableCategory> pickableCategories(
  LedgerSnapshot snapshot,
  CategoryKind kind, {
  required bool subcategoriesEnabled,
}) => [
  for (final node in categoryTree(snapshot, kind).active)
    PickableCategory(
      node.parent,
      subcategoriesEnabled ? node.children : const [],
    ),
];

/// The name of category [id] as a transaction shows it: "Parent › Child"
/// for a subcategory, its name otherwise. Hidden and deleted categories
/// keep their label. `null` when the snapshot has no category [id].
///
/// A deleted category that no other category took over (`replacedBy` is
/// `null`, Story 3.18) gets [deletedSuffix] after its label (for example
/// " (đã xoá)"), when given.
String? categoryLabel(
  LedgerSnapshot snapshot,
  String id, {
  String? deletedSuffix,
}) {
  final category = snapshot.category(id);
  if (category == null) return null;
  final parent = parentOf(snapshot, category);
  final label = parent == null
      ? category.name
      : '${parent.name}$categoryLabelSeparator${category.name}';
  final deleted = category.deletedAt != null && category.replacedBy == null;
  return deleted && deletedSuffix != null ? '$label$deletedSuffix' : label;
}

/// The own name of category [id] (without its parent), with [deletedSuffix]
/// after it for a deleted category nobody took over (Story 3.18); `null`
/// when the snapshot has no category [id].
String? categoryOwnName(
  LedgerSnapshot snapshot,
  String id, {
  String? deletedSuffix,
}) {
  final category = snapshot.category(id);
  if (category == null) return null;
  final deleted = category.deletedAt != null && category.replacedBy == null;
  return deleted && deletedSuffix != null
      ? '${category.name}$deletedSuffix'
      : category.name;
}

/// The parents the category form offers for a category of [kind]: every
/// live, shown top-level category of that kind, in order, except the one
/// being edited ([editingId]). The current parent of the edited category
/// is always offered, even when hidden.
List<Category> parentChoices(
  LedgerSnapshot snapshot,
  CategoryKind kind, {
  String? editingId,
}) {
  final editing = editingId == null ? null : snapshot.category(editingId);
  final current = editing == null ? null : parentOf(snapshot, editing);
  return [
    for (final node in _liveTree(snapshot, kind))
      if (node.parent.id != editingId &&
          (!node.parent.hidden || node.parent.id == current?.id))
        node.parent,
  ];
}

/// Whether category [id] has a live subcategory, so it must stay
/// top-level.
bool hasLiveChildren(LedgerSnapshot snapshot, String id) =>
    snapshot.categories.any(
      (category) =>
          category.deletedAt == null &&
          category.id != id &&
          parentOf(snapshot, category)?.id == id,
    );
