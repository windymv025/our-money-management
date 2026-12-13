import 'package:intl/intl.dart';
import 'package:our_money/domain/nutrition/energy_plan.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

final Map<String, NumberFormat> _formats = {};

NumberFormat _format(String locale, String pattern) => _formats.putIfAbsent(
  '$locale|$pattern',
  () => NumberFormat(pattern, locale),
);

/// [value] as a whole number with the digit grouping of [locale] (kcal and
/// grams are only rounded for display, AD-35).
String formatWhole(double value, String locale) =>
    _format(locale, '#,##0').format(value.round());

/// [value] with at most one decimal, in the style of [locale].
String formatOneDecimal(double value, String locale) =>
    _format(locale, '#,##0.#').format(value);

/// The name of the BMI label [label].
String bmiLabelText(AppLocalizations l10n, BmiLabel label) => switch (label) {
  BmiLabel.underweight => l10n.mealsBmiUnderweight,
  BmiLabel.normal => l10n.mealsBmiNormal,
  BmiLabel.overweight => l10n.mealsBmiOverweight,
  BmiLabel.obese1 => l10n.mealsBmiObese1,
  BmiLabel.obese2 => l10n.mealsBmiObese2,
};

/// The sentence of the plan assessment [assessment].
String assessmentText(AppLocalizations l10n, PlanAssessment assessment) =>
    switch (assessment) {
      PlanAssessment.goalNotBelowCurrent => l10n.mealsAssessGoalNotBelow,
      PlanAssessment.belowSafeMinimum => l10n.mealsAssessBelowMin,
      PlanAssessment.deficitTooLarge => l10n.mealsAssessTooFast,
      PlanAssessment.fasterThanOnePercent => l10n.mealsAssessFast,
      PlanAssessment.reasonable => l10n.mealsAssessReasonable,
    };

/// The name of the activity level [activity].
String activityText(AppLocalizations l10n, NutritionActivity activity) =>
    switch (activity) {
      NutritionActivity.sedentary => l10n.mealsActivitySedentary,
      NutritionActivity.light => l10n.mealsActivityLight,
      NutritionActivity.moderate => l10n.mealsActivityModerate,
      NutritionActivity.active => l10n.mealsActivityActive,
      NutritionActivity.veryActive => l10n.mealsActivityVeryActive,
    };
