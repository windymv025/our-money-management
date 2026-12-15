import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/shopping_tick.dart';

/// The one DTO of the `nutrition_shopping_ticks` collection (AD-20, AD-35);
/// see `NutritionFoodDto` for how the creator and unknown fields are kept.
@immutable
final class ShoppingTickDto {
  /// Creates the DTO.
  const new({
    required this.tick,
    required this.stamp,
    this.createdBy,
    this.createdAt,
    this.extra = const {},
  });

  /// The DTO of [tick] with the protocol [stamp]; [createdBy] and
  /// [createdAt] only when the document is created.
  factory fromTick(
    ShoppingTick tick, {
    required WriteStamp stamp,
    String? createdBy,
    DateTime? createdAt,
  }) => ShoppingTickDto(
    tick: tick,
    stamp: stamp,
    createdBy: createdBy,
    createdAt: createdAt?.toUtc(),
  );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type.
  static Result<ShoppingTickDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final tick = ShoppingTick(
      id: reader.string(LedgerFields.id),
      rangeKey: reader.string(TickFields.rangeKey),
      foodId: reader.string(TickFields.foodId),
      bought: reader.boolean(TickFields.bought),
      createdBy: reader.optionalString(LedgerFields.createdBy) ?? '',
      editedAt: switch (stamp) {
        Ok(:final value) => value.editedAt,
        Err() => DateTime.utc(1970),
      },
      deletedAt: reader.optionalTime(LedgerFields.deletedAt),
    );
    final createdAt = reader.optionalTime(LedgerFields.createdAt);
    if (!reader.ok || stamp is! Ok<WriteStamp, Failure>) {
      return const Err(InvalidDataFailure());
    }
    return Ok(
      ShoppingTickDto(
        tick: tick,
        stamp: stamp.value,
        createdBy: reader.optionalString(LedgerFields.createdBy),
        createdAt: createdAt,
        extra: reader.extra(TickFields.all),
      ),
    );
  }

  /// The tick this document stores.
  final ShoppingTick tick;

  /// The uid of the creator, set only on create.
  final String? createdBy;

  /// When the tick was created, set only on create.
  final DateTime? createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The whole document; see `NutritionFoodDto.toMap`.
  Map<String, Object?> toMap() => {
    ...extra,
    LedgerFields.id: tick.id,
    TickFields.rangeKey: tick.rangeKey,
    TickFields.foodId: tick.foodId,
    TickFields.bought: tick.bought,
    LedgerFields.deletedAt: tick.deletedAt?.toUtc(),
    LedgerFields.createdBy: ?createdBy,
    LedgerFields.createdAt: ?createdAt?.toUtc(),
    ...stamp.toMap(),
  };

  /// The tick this document stores.
  ShoppingTick toTick() => tick;
}
