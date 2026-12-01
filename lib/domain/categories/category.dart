import 'package:freezed_annotation/freezed_annotation.dart';

part 'category.freezed.dart';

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

    /// Whether the category is hidden from the pickers for new
    /// transactions. Its transactions keep its name and still count.
    @Default(false) bool hidden,

    /// When the category was deleted (soft delete), or `null`.
    DateTime? deletedAt,
  }) = _Category;
}
