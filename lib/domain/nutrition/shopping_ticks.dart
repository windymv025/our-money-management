import 'package:meta/meta.dart';
import 'package:our_money/domain/nutrition/shopping_list.dart';

/// How many of the foods to buy are bought, "Đã mua n/m" (FR-76).
///
/// A ready-made food has no box, so it is not counted.
@immutable
final class ShoppingProgress {
  /// Creates a progress.
  const new({required this.bought, required this.total});

  /// The foods ticked as bought.
  final int bought;

  /// The foods to buy.
  final int total;

  @override
  bool operator ==(Object other) =>
      other is ShoppingProgress &&
      other.bought == bought &&
      other.total == total;

  @override
  int get hashCode => Object.hash(bought, total);

  @override
  String toString() => 'ShoppingProgress($bought/$total)';
}

/// The progress of [list] when the foods in [boughtFoodIds] are ticked.
ShoppingProgress shoppingProgress(
  ShoppingList list,
  Set<String> boughtFoodIds,
) {
  var total = 0;
  var bought = 0;
  for (final section in list.sections) {
    for (final row in section.rows) {
      total++;
      if (boughtFoodIds.contains(row.foodId)) bought++;
    }
  }
  return ShoppingProgress(bought: bought, total: total);
}

/// [rows] with the bought ones moved to the end, each part in its order.
List<ShoppingRow> boughtLast(
  List<ShoppingRow> rows,
  Set<String> boughtFoodIds,
) {
  if (boughtFoodIds.isEmpty) return rows;
  return [
    for (final row in rows)
      if (!boughtFoodIds.contains(row.foodId)) row,
    for (final row in rows)
      if (boughtFoodIds.contains(row.foodId)) row,
  ];
}
