import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:our_money/domain/period/calendar_day.dart';

part 'nutrition_profile.freezed.dart';

/// The sex used by the energy formulas (FR-73).
enum NutritionSex {
  /// Nam.
  male('male'),

  /// Nữ.
  female('female');

  new(this.wireName);

  /// The value stored in the `sex` field.
  final String wireName;

  /// The value stored as [value], or `null` when [value] is not one.
  static NutritionSex? fromWire(Object? value) {
    for (final sex in values) {
      if (sex.wireName == value) return sex;
    }
    return null;
  }
}

/// The activity level of a profile, with its TDEE factor (FR-73).
enum NutritionActivity {
  /// Ít vận động.
  sedentary('sedentary', 1.2),

  /// Vận động nhẹ.
  light('light', 1.375),

  /// Vận động vừa.
  moderate('moderate', 1.55),

  /// Vận động nhiều.
  active('active', 1.725),

  /// Rất nhiều.
  veryActive('very_active', 1.9);

  new(this.wireName, this.factor);

  /// The value stored in the `activity` field.
  final String wireName;

  /// BMR × [factor] = TDEE.
  final double factor;

  /// The value stored as [value], or `null` when [value] is not one.
  static NutritionActivity? fromWire(Object? value) {
    for (final activity in values) {
      if (activity.wireName == value) return activity;
    }
    return null;
  }
}

/// The body data and goal of one tracked person (Hồ sơ ăn uống, FR-73, AD-35).
///
/// A person with no app account has a null [membershipId]. The targets come
/// from `energyPlan` and are never stored. [toString] shows the ID only: the
/// name and body data are health data (AD-15).
@freezed
abstract class NutritionProfile with _$NutritionProfile {
  /// Creates a profile.
  const factory({
    required String id,
    required String displayName,
    required NutritionSex sex,
    required int age,
    required double heightCm,
    required double startWeightKg,
    required NutritionActivity activity,
    required CalendarDay planStartOn,
    required double goalWeightKg,
    required int planWeeks,
    required double tolerancePct,
    required double proteinGPerKg,
    required double fatPct,
    required String consentId,
    required DateTime editedAt,

    /// The household member this profile belongs to, or `null`.
    String? membershipId,

    /// A typed minimum of kcal per day, or `null` for the default by sex.
    double? minKcalOverride,
    String? importBatchId,

    /// The user who created the profile; the writer stamps it on create.
    @Default('') String createdBy,

    /// When the profile was deleted (soft delete), or `null`.
    DateTime? deletedAt,
  }) = _NutritionProfile;

  const new _();

  @override
  String toString() => 'NutritionProfile($id)';
}
