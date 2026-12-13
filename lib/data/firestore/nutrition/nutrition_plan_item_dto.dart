import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';

/// The one DTO of the `nutrition_plan_items` collection (AD-20, AD-35); see
/// `NutritionFoodDto` for how the creator and unknown fields are kept.
@immutable
final class MealPlanItemDto {
  /// Creates the DTO.
  const new({
    required this.item,
    required this.stamp,
    this.createdBy,
    this.createdAt,
    this.extra = const {},
  });

  /// The DTO of [item] with the protocol [stamp]; [createdBy] and
  /// [createdAt] only when the document is created.
  factory fromItem(
    MealPlanItem item, {
    required WriteStamp stamp,
    String? createdBy,
    DateTime? createdAt,
  }) => MealPlanItemDto(
    item: item,
    stamp: stamp,
    createdBy: createdBy,
    createdAt: createdAt?.toUtc(),
  );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type.
  static Result<MealPlanItemDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final meal = MealType.fromWire(map[PlanItemFields.meal]);
    final status = ItemStatus.fromWire(map[PlanItemFields.status]);
    final origin = ItemOrigin.fromWire(map[PlanItemFields.origin]);
    final item = MealPlanItem(
      id: reader.string(LedgerFields.id),
      profileId: reader.string(PlanItemFields.profileId),
      occurredOn: reader.day(PlanItemFields.occurredOn),
      meal: meal ?? MealType.breakfast,
      foodId: reader.string(PlanItemFields.foodId),
      quantity: reader.number(PlanItemFields.quantity),
      status: status ?? ItemStatus.open,
      unplanned: reader.boolean(PlanItemFields.unplanned),
      cooking: reader.optionalString(PlanItemFields.cooking),
      note: reader.optionalString(PlanItemFields.note),
      sortOrder: reader.optionalInteger(PlanItemFields.sortOrder),
      origin: origin ?? ItemOrigin.manual,
      proposalId: reader.optionalString(PlanItemFields.proposalId),
      importBatchId: reader.optionalString(PlanItemFields.importBatchId),
      createdBy: reader.optionalString(LedgerFields.createdBy) ?? '',
      editedAt: switch (stamp) {
        Ok(:final value) => value.editedAt,
        Err() => DateTime.utc(1970),
      },
      deletedAt: reader.optionalTime(LedgerFields.deletedAt),
    );
    final createdAt = reader.optionalTime(LedgerFields.createdAt);
    if (!reader.ok ||
        stamp is! Ok<WriteStamp, Failure> ||
        meal == null ||
        status == null ||
        origin == null) {
      return const Err(InvalidDataFailure());
    }
    return Ok(
      MealPlanItemDto(
        item: item,
        stamp: stamp.value,
        createdBy: reader.optionalString(LedgerFields.createdBy),
        createdAt: createdAt,
        extra: reader.extra(PlanItemFields.all),
      ),
    );
  }

  /// The item this document stores.
  final MealPlanItem item;

  /// The uid of the creator, set only on create.
  final String? createdBy;

  /// When the item was created, set only on create.
  final DateTime? createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The whole document; see `NutritionFoodDto.toMap`.
  Map<String, Object?> toMap() => {
    ...extra,
    LedgerFields.id: item.id,
    PlanItemFields.profileId: item.profileId,
    PlanItemFields.occurredOn: item.occurredOn.iso,
    PlanItemFields.meal: item.meal.wireName,
    PlanItemFields.foodId: item.foodId,
    PlanItemFields.quantity: item.quantity,
    PlanItemFields.status: item.status.wireName,
    PlanItemFields.unplanned: item.unplanned,
    PlanItemFields.cooking: item.cooking,
    PlanItemFields.note: item.note,
    PlanItemFields.sortOrder: item.sortOrder,
    PlanItemFields.origin: item.origin.wireName,
    PlanItemFields.proposalId: item.proposalId,
    PlanItemFields.importBatchId: item.importBatchId,
    LedgerFields.deletedAt: item.deletedAt?.toUtc(),
    LedgerFields.createdBy: ?createdBy,
    LedgerFields.createdAt: ?createdAt?.toUtc(),
    ...stamp.toMap(),
  };

  /// The item this document stores.
  MealPlanItem toItem() => item;
}
