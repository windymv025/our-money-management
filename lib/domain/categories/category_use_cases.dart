// The category use cases of the owner (Story 3.6, FR-12): create, edit,
// hide and reorder; and (Story 3.18) delete, with the category that takes
// over its transactions, and the undo of that delete.

import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/categories/category_resolution.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

/// The longest category name, in characters after trimming.
const int categoryNameMaxLength = 50;

/// What the category form sends to save a category.
@immutable
final class CategoryDraft {
  /// Creates a draft.
  const new({
    required this.kind,
    required this.name,
    this.parentId,
    this.hidden = false,
    this.icon,
  });

  /// Income or expense; fixed once the category exists.
  final CategoryKind kind;

  /// The name as typed; trimmed when saved. Two categories may share a
  /// name.
  final String name;

  /// The parent category, or `null` for a top-level category.
  final String? parentId;

  /// Whether the category is hidden from the pickers.
  final bool hidden;

  /// The key of the category's icon, or `null` for none. Only the shape is
  /// checked (`isCategoryIconKey`): a key the app does not know is kept.
  final String? icon;
}

Future<Result<void, Failure>> _write(
  LedgerWriter writer,
  List<LedgerOperation> operations,
) async {
  if (operations.isEmpty) return const Ok(null);
  final result = await writer.write(operations);
  return result.map((_) {});
}

/// The live category [id] of [snapshot]: [NotFoundFailure] when there is
/// none, [InvalidDataFailure] when it is deleted.
Result<Category, Failure> _liveCategory(LedgerSnapshot snapshot, String id) {
  final category = snapshot.category(id);
  if (category == null) return const Err(NotFoundFailure());
  if (category.deletedAt != null) return const Err(InvalidDataFailure());
  return Ok(category);
}

/// The live categories of [kind] at one level: the top-level ones when
/// [parentId] is `null`, otherwise the subcategories of [parentId]. Hidden
/// ones included unless [shownOnly].
Iterable<Category> _level(
  LedgerSnapshot snapshot,
  CategoryKind kind,
  String? parentId, {
  bool shownOnly = false,
}) => snapshot.categories.where(
  (category) =>
      category.deletedAt == null &&
      category.kind == kind &&
      (!shownOnly || !category.hidden) &&
      parentOf(snapshot, category)?.id == parentId,
);

/// The next `sortOrder` at one level: after every live category in it,
/// hidden ones included; 0 when there is none.
int _nextOrder(
  LedgerSnapshot snapshot,
  CategoryKind kind,
  String? parentId, {
  String? except,
}) {
  var next = 0;
  for (final category in _level(snapshot, kind, parentId)) {
    if (category.id == except) continue;
    if (category.sortOrder + 1 > next) next = category.sortOrder + 1;
  }
  return next;
}

/// The `sortOrder` a new category of [kind] takes at the level of
/// [parentId] (the top level when `null`): after every live category
/// there, hidden ones included; 0 when there is none.
int nextCategoryOrder(
  LedgerSnapshot snapshot,
  CategoryKind kind,
  String? parentId,
) => _nextOrder(snapshot, kind, parentId);

/// Saves a new category or the edit of one (the owner only).
///
/// - The name must be 1 to [categoryNameMaxLength] characters after
///   trimming; two categories may share a name.
/// - The icon is `null` or a key of the shape `isCategoryIconKey` accepts.
/// - The kind never changes.
/// - A parent must be a live category of the same kind shown as top-level
///   (`parentOf` gives none), not the category itself; a category with live
///   subcategories takes no parent.
/// - A new category, or one moved to another level, goes last there.
///
/// [InvalidDataFailure] for anything not valid, [NotFoundFailure] for an ID
/// the snapshot does not have. Nothing is written on a failure, nor when
/// nothing changed.
final class SaveCategory {
  /// Creates the use case writing through [_writer]; [newId] makes the IDs
  /// of new categories (UUID v7 by default).
  const new(this._writer, {this._newId});

  final LedgerWriter _writer;
  final String Function()? _newId;

  /// Saves [draft] as a new category ([categoryId] `null`) or as the edit
  /// of category [categoryId].
  Future<Result<void, Failure>> call({
    required LedgerSnapshot snapshot,
    required CategoryDraft draft,
    String? categoryId,
  }) async {
    if (validateName(draft.name, categoryNameMaxLength) != null) {
      return const Err(InvalidDataFailure());
    }
    final name = draft.name.trim();
    final icon = draft.icon;
    if (icon != null && !isCategoryIconKey(icon)) {
      return const Err(InvalidDataFailure());
    }

    Category? before;
    if (categoryId != null) {
      switch (_liveCategory(snapshot, categoryId)) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          before = value;
      }
      if (before.kind != draft.kind) return const Err(InvalidDataFailure());
    }

    final parentId = draft.parentId;
    if (parentId != null) {
      final parent = snapshot.category(parentId);
      if (parent == null) return const Err(NotFoundFailure());
      if (parent.id == categoryId ||
          parent.deletedAt != null ||
          parent.kind != draft.kind ||
          parentOf(snapshot, parent) != null) {
        return const Err(InvalidDataFailure());
      }
      if (categoryId != null && hasLiveChildren(snapshot, categoryId)) {
        return const Err(InvalidDataFailure());
      }
    }

    if (before == null) {
      final category = Category(
        id: (_newId ?? newId)(),
        name: name,
        kind: draft.kind,
        parentId: parentId,
        sortOrder: _nextOrder(snapshot, draft.kind, parentId),
        hidden: draft.hidden,
        icon: icon,
      );
      return await _write(_writer, [
        LedgerOperation(CategoryChange.create(category)),
      ]);
    }

    final movesLevel = parentOf(snapshot, before)?.id != parentId;
    final after = before.copyWith(
      name: name,
      parentId: parentId,
      hidden: draft.hidden,
      icon: icon,
      sortOrder: movesLevel
          ? _nextOrder(snapshot, draft.kind, parentId, except: before.id)
          : before.sortOrder,
    );
    if (after == before) return const Ok(null);
    return await _write(_writer, [
      LedgerOperation(CategoryChange.update(before: before, after: after)),
    ]);
  }
}

/// Hides or shows a live category (the owner only). A hidden category
/// leaves the pickers, and so do the subcategories of a hidden parent; the
/// `hidden` flag of those subcategories does not change. Transactions keep
/// the category and are never written.
final class SetCategoryHidden {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Sets `hidden` to [hidden].
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    String categoryId, {
    required bool hidden,
  }) async {
    final Category before;
    switch (_liveCategory(snapshot, categoryId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        before = value;
    }
    if (before.hidden == hidden) return const Ok(null);
    return await _write(_writer, [
      LedgerOperation(
        CategoryChange.update(
          before: before,
          after: before.copyWith(hidden: hidden),
        ),
      ),
    ]);
  }
}

/// Puts the shown categories of one level in a new order (the owner only):
/// numbers them 0 to n − 1 and writes only the ones whose `sortOrder`
/// changes.
///
/// The level is the top-level categories of a kind when the parent is
/// `null`, otherwise the subcategories of that parent. The ordered IDs
/// must be exactly the shown (not hidden) live categories of that level:
/// `InvalidDataFailure` otherwise; `NotFoundFailure` when the parent is
/// unknown.
final class ReorderCategories {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Reorders the level.
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    CategoryKind kind,
    String? parentId,
    List<String> orderedIds,
  ) async {
    if (parentId != null && snapshot.category(parentId) == null) {
      return const Err(NotFoundFailure());
    }
    final inLevel = {
      for (final category in _level(snapshot, kind, parentId, shownOnly: true))
        category.id: category,
    };
    final expected = inLevel.keys.toSet();
    final sameIds =
        orderedIds.length == expected.length &&
        orderedIds.toSet().length == orderedIds.length &&
        expected.containsAll(orderedIds);
    if (!sameIds) return const Err(InvalidDataFailure());
    return await _write(_writer, [
      for (final (i, id) in orderedIds.indexed)
        if (inLevel[id]!.sortOrder != i)
          LedgerOperation(
            CategoryChange.update(
              before: inLevel[id]!,
              after: inLevel[id]!.copyWith(sortOrder: i),
            ),
          ),
    ]);
  }
}

/// Deletes (softly) a live category and its live subcategories in one
/// batch (the owner only, Story 3.18, AD-27). Each document carries
/// `replacedBy`: the category that takes over the transactions, or `null`.
/// No transaction, template or recurring rule is written.
///
/// - [NotFoundFailure] when there is no such category; [InvalidDataFailure]
///   for a system category (the balance adjustment one, when [householdId]
///   is known), a deleted one, a `replacedBy` that is not one of
///   [replacementChoices], or no `replacedBy` while transactions are still
///   filed under the category or its subcategories.
final class DeleteCategory {
  /// Creates the use case writing through [_writer]; [householdId] tells
  /// the system categories.
  const new(this._writer, {this.householdId});

  final LedgerWriter _writer;

  /// The household, to tell its system categories; `null` when unknown.
  final String? householdId;

  /// Deletes category [categoryId], handing its transactions to
  /// [replacedBy] (a category of [replacementChoices]).
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    String categoryId, {
    String? replacedBy,
  }) async {
    final Category category;
    switch (_liveCategory(snapshot, categoryId)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        category = value;
    }
    final hid = householdId;
    if (hid != null && isSystemCategory(hid, category)) {
      return const Err(InvalidDataFailure());
    }
    final impact = categoryDeletionImpact(snapshot, categoryId);
    if (impact.transactionCount > 0 && replacedBy == null) {
      return const Err(InvalidDataFailure());
    }
    if (replacedBy != null &&
        !replacementChoices(
          snapshot,
          categoryId,
        ).any((choice) => choice.id == replacedBy)) {
      return const Err(InvalidDataFailure());
    }
    // One operation each: a category with many subcategories does not fit in
    // one batch. The parent goes last, so if only a part is written the rest
    // can be deleted again.
    return await _write(_writer, [
      for (final child in impact.children)
        LedgerOperation(
          CategoryChange.delete(child.copyWith(replacedBy: replacedBy)),
        ),
      LedgerOperation(
        CategoryChange.delete(category.copyWith(replacedBy: replacedBy)),
      ),
    ]);
  }
}

/// Undoes [DeleteCategory] (the owner only): restores the deleted category
/// and the subcategories deleted with it (the ones with the same
/// `deletedAt`), and clears `replacedBy`. Deleted categories
/// are not in the trash, so only the undo of the snackbar uses this.
/// [NotFoundFailure] when there is no such category; [InvalidDataFailure]
/// when it is not deleted.
final class RestoreCategory {
  /// Creates the use case writing through [_writer].
  const new(this._writer);

  final LedgerWriter _writer;

  /// Restores category [categoryId].
  Future<Result<void, Failure>> call(
    LedgerSnapshot snapshot,
    String categoryId,
  ) async {
    final category = snapshot.category(categoryId);
    if (category == null) return const Err(NotFoundFailure());
    final deletedAt = category.deletedAt;
    if (deletedAt == null) return const Err(InvalidDataFailure());
    return await _write(_writer, [
      LedgerOperation(CategoryChange.restore(category)),
      for (final other in snapshot.categories)
        if (other.id != categoryId &&
            other.parentId == categoryId &&
            other.deletedAt == deletedAt)
          LedgerOperation(CategoryChange.restore(other)),
    ]);
  }
}

/// Every category use case of Stories 3.6 and 3.18, on one writer.
final class CategoryUseCases {
  /// Creates the use cases writing through [writer]; [newId] makes the IDs
  /// of new categories (UUID v7 by default); [householdId] tells the system
  /// categories that cannot be deleted.
  new(LedgerWriter writer, {String Function()? newId, String? householdId})
    : save = SaveCategory(writer, newId: newId),
      setHidden = SetCategoryHidden(writer),
      reorder = ReorderCategories(writer),
      delete = DeleteCategory(writer, householdId: householdId),
      restore = RestoreCategory(writer);

  /// See [SaveCategory].
  final SaveCategory save;

  /// See [SetCategoryHidden].
  final SetCategoryHidden setHidden;

  /// See [ReorderCategories].
  final ReorderCategories reorder;

  /// See [DeleteCategory].
  final DeleteCategory delete;

  /// See [RestoreCategory].
  final RestoreCategory restore;
}
