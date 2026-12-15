import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';

/// The one DTO of the `nutrition_weights` collection (AD-20, AD-35); see
/// `NutritionFoodDto` for how the creator and unknown fields are kept.
@immutable
final class WeightEntryDto {
  /// Creates the DTO.
  const new({
    required this.entry,
    required this.stamp,
    this.createdBy,
    this.createdAt,
    this.extra = const {},
  });

  /// The DTO of [entry] with the protocol [stamp]; [createdBy] and
  /// [createdAt] only when the document is created.
  factory fromEntry(
    WeightEntry entry, {
    required WriteStamp stamp,
    String? createdBy,
    DateTime? createdAt,
  }) => WeightEntryDto(
    entry: entry,
    stamp: stamp,
    createdBy: createdBy,
    createdAt: createdAt?.toUtc(),
  );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type.
  static Result<WeightEntryDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final entry = WeightEntry(
      id: reader.string(LedgerFields.id),
      profileId: reader.string(WeightFields.profileId),
      occurredOn: reader.day(WeightFields.occurredOn),
      weightKg: reader.number(WeightFields.weightKg),
      note: reader.optionalString(WeightFields.note),
      importBatchId: reader.optionalString(WeightFields.importBatchId),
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
      WeightEntryDto(
        entry: entry,
        stamp: stamp.value,
        createdBy: reader.optionalString(LedgerFields.createdBy),
        createdAt: createdAt,
        extra: reader.extra(WeightFields.all),
      ),
    );
  }

  /// The entry this document stores.
  final WeightEntry entry;

  /// The uid of the creator, set only on create.
  final String? createdBy;

  /// When the entry was created, set only on create.
  final DateTime? createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The whole document; see `NutritionFoodDto.toMap`.
  Map<String, Object?> toMap() => {
    ...extra,
    LedgerFields.id: entry.id,
    WeightFields.profileId: entry.profileId,
    WeightFields.occurredOn: entry.occurredOn.iso,
    WeightFields.weightKg: entry.weightKg,
    WeightFields.note: entry.note,
    WeightFields.importBatchId: entry.importBatchId,
    LedgerFields.deletedAt: entry.deletedAt?.toUtc(),
    LedgerFields.createdBy: ?createdBy,
    LedgerFields.createdAt: ?createdAt?.toUtc(),
    ...stamp.toMap(),
  };

  /// The entry this document stores.
  WeightEntry toEntry() => entry;
}
