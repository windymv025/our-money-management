import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';

/// The one DTO of the `nutrition_profiles` collection (AD-20, AD-35); see
/// `NutritionFoodDto` for how the creator and unknown fields are kept.
@immutable
final class NutritionProfileDto {
  /// Creates the DTO.
  const new({
    required this.profile,
    required this.stamp,
    this.createdBy,
    this.createdAt,
    this.extra = const {},
  });

  /// The DTO of [profile] with the protocol [stamp]; [createdBy] and
  /// [createdAt] only when the document is created.
  factory fromProfile(
    NutritionProfile profile, {
    required WriteStamp stamp,
    String? createdBy,
    DateTime? createdAt,
  }) => NutritionProfileDto(
    profile: profile,
    stamp: stamp,
    createdBy: createdBy,
    createdAt: createdAt?.toUtc(),
  );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type.
  static Result<NutritionProfileDto, Failure> fromMap(
    Map<String, Object?> map,
  ) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final sex = NutritionSex.fromWire(map[ProfileFields.sex]);
    final activity = NutritionActivity.fromWire(map[ProfileFields.activity]);
    final profile = NutritionProfile(
      id: reader.string(LedgerFields.id),
      displayName: reader.string(ProfileFields.displayName),
      membershipId: reader.optionalString(ProfileFields.membershipId),
      sex: sex ?? NutritionSex.male,
      age: reader.integer(ProfileFields.age),
      heightCm: reader.number(ProfileFields.heightCm),
      startWeightKg: reader.number(ProfileFields.startWeightKg),
      activity: activity ?? NutritionActivity.sedentary,
      planStartOn: reader.day(ProfileFields.planStartOn),
      goalWeightKg: reader.number(ProfileFields.goalWeightKg),
      planWeeks: reader.integer(ProfileFields.planWeeks),
      minKcalOverride: reader.optionalNumber(ProfileFields.minKcalOverride),
      tolerancePct: reader.number(ProfileFields.tolerancePct),
      proteinGPerKg: reader.number(ProfileFields.proteinGPerKg),
      fatPct: reader.number(ProfileFields.fatPct),
      consentId: reader.string(ProfileFields.consentId),
      importBatchId: reader.optionalString(ProfileFields.importBatchId),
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
        sex == null ||
        activity == null) {
      return const Err(InvalidDataFailure());
    }
    return Ok(
      NutritionProfileDto(
        profile: profile,
        stamp: stamp.value,
        createdBy: reader.optionalString(LedgerFields.createdBy),
        createdAt: createdAt,
        extra: reader.extra(ProfileFields.all),
      ),
    );
  }

  /// The profile this document stores.
  final NutritionProfile profile;

  /// The uid of the creator, set only on create.
  final String? createdBy;

  /// When the profile was created, set only on create.
  final DateTime? createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The whole document; see `NutritionFoodDto.toMap`.
  Map<String, Object?> toMap() => {
    ...extra,
    LedgerFields.id: profile.id,
    ProfileFields.displayName: profile.displayName,
    ProfileFields.membershipId: profile.membershipId,
    ProfileFields.sex: profile.sex.wireName,
    ProfileFields.age: profile.age,
    ProfileFields.heightCm: profile.heightCm,
    ProfileFields.startWeightKg: profile.startWeightKg,
    ProfileFields.activity: profile.activity.wireName,
    ProfileFields.planStartOn: profile.planStartOn.iso,
    ProfileFields.goalWeightKg: profile.goalWeightKg,
    ProfileFields.planWeeks: profile.planWeeks,
    ProfileFields.minKcalOverride: profile.minKcalOverride,
    ProfileFields.tolerancePct: profile.tolerancePct,
    ProfileFields.proteinGPerKg: profile.proteinGPerKg,
    ProfileFields.fatPct: profile.fatPct,
    ProfileFields.consentId: profile.consentId,
    ProfileFields.importBatchId: profile.importBatchId,
    LedgerFields.deletedAt: profile.deletedAt?.toUtc(),
    LedgerFields.createdBy: ?createdBy,
    LedgerFields.createdAt: ?createdAt?.toUtc(),
    ...stamp.toMap(),
  };

  /// The profile this document stores.
  NutritionProfile toProfile() => profile;
}
