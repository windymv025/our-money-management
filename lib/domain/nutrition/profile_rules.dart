import 'package:our_money/domain/nutrition/nutrition_profile.dart';

/// The most live profiles one household keeps (AD-35).
const int maxNutritionProfiles = 10;

/// The longest display name of a profile.
const int profileNameMaxLength = 40;

/// The inclusive range of a numeric profile field (AD-35).
typedef ProfileRange = ({double min, double max});

/// A field of a profile that a rule checks.
enum ProfileField {
  /// `display_name`: 1 to 40 characters.
  name,

  /// `age`: 10 to 100, whole years.
  age,

  /// `height_cm`: 100 to 250.
  height,

  /// `start_weight_kg`: 20 to 300.
  startWeight,

  /// `goal_weight_kg`: 20 to 300.
  goalWeight,

  /// `plan_weeks`: 1 to 104, whole weeks.
  planWeeks,

  /// `min_kcal_override`: 800 to 3000, optional.
  minKcal,

  /// `tolerance_pct`: 0 to 50.
  tolerance,

  /// `protein_g_per_kg`: 0.5 to 3.
  protein,

  /// `fat_pct`: 10 to 50.
  fat,
}

/// The range of [field], or `null` for the name (a length, not a number).
ProfileRange? profileRangeOf(ProfileField field) => switch (field) {
  ProfileField.name => null,
  ProfileField.age => (min: 10, max: 100),
  ProfileField.height => (min: 100, max: 250),
  ProfileField.startWeight || ProfileField.goalWeight => (min: 20, max: 300),
  ProfileField.planWeeks => (min: 1, max: 104),
  ProfileField.minKcal => (min: 800, max: 3000),
  ProfileField.tolerance => (min: 0, max: 50),
  ProfileField.protein => (min: 0.5, max: 3),
  ProfileField.fat => (min: 10, max: 50),
};

/// Whether [value] is a number [field] accepts. Age and plan weeks must be
/// whole.
bool profileValueInRange(ProfileField field, num value) {
  final range = profileRangeOf(field);
  if (range == null || value.isNaN || value.isInfinite) return false;
  if ((field == ProfileField.age || field == ProfileField.planWeeks) &&
      value != value.roundToDouble()) {
    return false;
  }
  return value >= range.min && value <= range.max;
}

/// Whether [name] is a name a profile accepts: not empty once trimmed, at
/// most [profileNameMaxLength] characters.
bool profileNameValid(String name) {
  final trimmed = name.trim();
  return trimmed.isNotEmpty && trimmed.length <= profileNameMaxLength;
}

/// The fields of [profile] that are out of range (AD-35); empty when the
/// profile is valid.
Set<ProfileField> profileIssues(NutritionProfile profile) => {
  if (!profileNameValid(profile.displayName)) ProfileField.name,
  if (!profileValueInRange(ProfileField.age, profile.age)) ProfileField.age,
  if (!profileValueInRange(ProfileField.height, profile.heightCm))
    ProfileField.height,
  if (!profileValueInRange(ProfileField.startWeight, profile.startWeightKg))
    ProfileField.startWeight,
  if (!profileValueInRange(ProfileField.goalWeight, profile.goalWeightKg))
    ProfileField.goalWeight,
  if (!profileValueInRange(ProfileField.planWeeks, profile.planWeeks))
    ProfileField.planWeeks,
  if (profile.minKcalOverride case final minKcal?
      when !profileValueInRange(ProfileField.minKcal, minKcal))
    ProfileField.minKcal,
  if (!profileValueInRange(ProfileField.tolerance, profile.tolerancePct))
    ProfileField.tolerance,
  if (!profileValueInRange(ProfileField.protein, profile.proteinGPerKg))
    ProfileField.protein,
  if (!profileValueInRange(ProfileField.fat, profile.fatPct)) ProfileField.fat,
};
