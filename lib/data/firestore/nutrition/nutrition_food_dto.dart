import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';

/// The one DTO of the `nutrition_foods` collection (AD-20, AD-35).
///
/// [createdBy] and [createdAt] are set only when the writer creates the
/// document, and left out of the map otherwise, so a merge keeps the stored
/// ones. Unknown fields read from a document stay in [extra] and are written
/// back as they are.
@immutable
final class NutritionFoodDto {
  /// Creates the DTO.
  const new({
    required this.food,
    required this.stamp,
    this.createdBy,
    this.createdAt,
    this.extra = const {},
  });

  /// The DTO of [food] with the protocol [stamp]; [createdBy] and
  /// [createdAt] only when the document is created.
  factory fromFood(
    NutritionFood food, {
    required WriteStamp stamp,
    String? createdBy,
    DateTime? createdAt,
  }) => NutritionFoodDto(
    food: food,
    stamp: stamp,
    createdBy: createdBy,
    createdAt: createdAt?.toUtc(),
  );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type.
  static Result<NutritionFoodDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final shoppingText = reader.optionalString(FoodFields.shopping);
    final shopping = shoppingText == null
        ? FoodShopping.cook
        : FoodShopping.fromWire(shoppingText);
    final food = NutritionFood(
      id: reader.string(LedgerFields.id),
      name: reader.string(FoodFields.name),
      shortName: reader.optionalString(FoodFields.shortName),
      unit: reader.string(FoodFields.unit),
      gramsPerUnit: reader.number(FoodFields.gramsPerUnit),
      kcalPer100g: reader.number(FoodFields.kcalPer100g),
      proteinPer100g: reader.number(FoodFields.proteinPer100g),
      carbPer100g: reader.number(FoodFields.carbPer100g),
      fatPer100g: reader.number(FoodFields.fatPer100g),
      group: reader.string(FoodFields.group),
      portionG: reader.optionalNumber(FoodFields.portionG),
      favorite: reader.optionalBoolean(FoodFields.favorite) ?? false,
      sortOrder: reader.optionalInteger(FoodFields.sortOrder),
      shopping: shopping ?? FoodShopping.cook,
      note: reader.optionalString(FoodFields.note),
      importBatchId: reader.optionalString(FoodFields.importBatchId),
      createdBy: reader.optionalString(LedgerFields.createdBy) ?? '',
      editedAt: switch (stamp) {
        Ok(:final value) => value.editedAt,
        Err() => DateTime.utc(1970),
      },
      deletedAt: reader.optionalTime(LedgerFields.deletedAt),
    );
    final createdAt = reader.optionalTime(LedgerFields.createdAt);
    if (!reader.ok || stamp is! Ok<WriteStamp, Failure> || shopping == null) {
      return const Err(InvalidDataFailure());
    }
    return Ok(
      NutritionFoodDto(
        food: food,
        stamp: stamp.value,
        createdBy: reader.optionalString(LedgerFields.createdBy),
        createdAt: createdAt,
        extra: reader.extra(FoodFields.all),
      ),
    );
  }

  /// The food this document stores.
  final NutritionFood food;

  /// The uid of the creator, set only on create.
  final String? createdBy;

  /// When the food was created, set only on create.
  final DateTime? createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The whole document. Optional fields are written as `null` when there is
  /// none, so an update can clear them and a merge never adds a key the
  /// Rules would count as a change.
  Map<String, Object?> toMap() => {
    ...extra,
    LedgerFields.id: food.id,
    FoodFields.name: food.name,
    FoodFields.shortName: food.shortName,
    FoodFields.unit: food.unit,
    FoodFields.gramsPerUnit: food.gramsPerUnit,
    FoodFields.kcalPer100g: food.kcalPer100g,
    FoodFields.proteinPer100g: food.proteinPer100g,
    FoodFields.carbPer100g: food.carbPer100g,
    FoodFields.fatPer100g: food.fatPer100g,
    FoodFields.group: food.group,
    FoodFields.portionG: food.portionG,
    FoodFields.favorite: food.favorite,
    FoodFields.sortOrder: food.sortOrder,
    FoodFields.shopping: food.shopping.wireName,
    FoodFields.note: food.note,
    FoodFields.importBatchId: food.importBatchId,
    LedgerFields.deletedAt: food.deletedAt?.toUtc(),
    LedgerFields.createdBy: ?createdBy,
    LedgerFields.createdAt: ?createdAt?.toUtc(),
    ...stamp.toMap(),
  };

  /// The food this document stores.
  NutritionFood toFood() => food;
}
