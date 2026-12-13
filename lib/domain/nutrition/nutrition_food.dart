import 'package:freezed_annotation/freezed_annotation.dart';

part 'nutrition_food.freezed.dart';

/// How a food is bought for the shopping list (FR-74).
enum FoodShopping {
  /// Tự nấu – cần mua: the ingredients are bought.
  cook('cook'),

  /// Mua sẵn – ăn ngoài: bought ready made or eaten out.
  readyMade('ready_made');

  new(this.wireName);

  /// The value stored in the `shopping` field.
  final String wireName;

  /// The value stored as [value], or `null` when [value] is not one.
  static FoodShopping? fromWire(Object? value) {
    for (final shopping in values) {
      if (shopping.wireName == value) return shopping;
    }
    return null;
  }
}

/// A food or dish of the household list (Thực phẩm, FR-74, AD-35).
///
/// The numbers are per 100 g. Nothing derived is stored: kcal per portion and
/// the like come from `itemNutrients`. [toString] shows the ID only, so a name
/// or a nutrition value never reaches a log (AD-15).
@freezed
abstract class NutritionFood with _$NutritionFood {
  /// Creates a food.
  const factory({
    required String id,
    required String name,
    required String unit,
    required double gramsPerUnit,
    required double kcalPer100g,
    required double proteinPer100g,
    required double carbPer100g,
    required double fatPer100g,
    required String group,
    required DateTime editedAt,
    String? shortName,

    /// The suggested portion, in grams.
    double? portionG,
    @Default(false) bool favorite,
    int? sortOrder,
    @Default(FoodShopping.cook) FoodShopping shopping,
    String? note,
    String? importBatchId,

    /// The user who created the food; the writer stamps it on create.
    @Default('') String createdBy,

    /// When the food was deleted (soft delete), or `null`.
    DateTime? deletedAt,
  }) = _NutritionFood;

  const new _();

  @override
  String toString() => 'NutritionFood($id)';
}
