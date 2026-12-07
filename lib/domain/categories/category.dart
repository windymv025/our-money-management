import 'package:freezed_annotation/freezed_annotation.dart';

part 'category.freezed.dart';

/// The longest category icon key, in characters.
const int categoryIconMaxLength = 40;

final RegExp _iconKey = RegExp(r'^[a-z0-9-]+$');

/// Whether [key] has the shape of a category icon key: 1 to
/// [categoryIconMaxLength] characters of `a-z`, `0-9` and `-`. Whether the
/// app's catalog knows it is a presentation matter.
bool isCategoryIconKey(String key) =>
    key.length <= categoryIconMaxLength && _iconKey.hasMatch(key);

/// Whether a category (Danh mục) is for income or for expenses. It never
/// changes after the category is created.
enum CategoryKind {
  /// Income (Thu).
  income('income'),

  /// Expense (Chi).
  expense('expense');

  new(this.wireName);

  /// The value stored in the `kind` field.
  final String wireName;

  /// The kind stored as [value], or `null` when [value] is not one.
  static CategoryKind? fromWire(Object? value) {
    for (final kind in values) {
      if (kind.wireName == value) return kind;
    }
    return null;
  }
}

/// A category (Danh mục, FR-12), in two levels: a category with a
/// [parentId] is a subcategory of that parent. Categories live in the
/// shared book only.
@freezed
abstract class Category with _$Category {
  /// Creates a category.
  const factory({
    required String id,
    required String name,
    required CategoryKind kind,

    /// The parent category, or `null` for a top-level category.
    String? parentId,

    /// Where the category shows among its siblings: categories sort by
    /// (`sortOrder`, name, id). Every member sees the same order.
    @Default(0) int sortOrder,

    /// The key of the category's icon in the app's category icon catalog, or
    /// `null` for none. A key the app does not know shows the first letter.
    String? icon,

    /// Whether the category is hidden from the pickers for new
    /// transactions. Its transactions keep its name and still count.
    @Default(false) bool hidden,

    /// When the category was deleted (soft delete), or `null`.
    DateTime? deletedAt,

    /// For a deleted category: the category that takes over its
    /// transactions (AD-27), or `null` when none does. Always `null` for a
    /// live category.
    String? replacedBy,
  }) = _Category;
}
