import 'package:intl/intl.dart';
import 'package:our_money/domain/nutrition/energy_plan.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_totals.dart';
import 'package:our_money/domain/period/calendar_day.dart';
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

/// A quantity as the meal rows show it: "½" for a half, a quarter or three
/// quarters below one, else up to two decimals in the style of [locale].
String formatQuantity(double value, String locale) {
  final glyph = switch (value) {
    0.25 => '¼',
    0.5 => '½',
    0.75 => '¾',
    _ => null,
  };
  if (glyph != null) return glyph;
  return _format(locale, '#,##0.##').format(value);
}

/// The quantity of a row with its unit: "1,5 phần", "200 g", "½ quả".
String quantityText(
  AppLocalizations l10n,
  double quantity,
  String unit,
  String locale,
) => l10n.mealsQuantityOf(formatQuantity(quantity, locale), unit);

/// The name of the meal [meal].
String mealName(AppLocalizations l10n, MealType meal) => switch (meal) {
  MealType.breakfast => l10n.mealsMealBreakfast,
  MealType.lunch => l10n.mealsMealLunch,
  MealType.snack => l10n.mealsMealSnack,
  MealType.dinner => l10n.mealsMealDinner,
};

/// The name of the day status [status].
String dayStatusText(AppLocalizations l10n, DayStatus status) =>
    switch (status) {
      DayStatus.noData => l10n.mealsStatusNoData,
      DayStatus.overTdee => l10n.mealsStatusOverTdee,
      DayStatus.overTarget => l10n.mealsStatusOverTarget,
      DayStatus.tooLow => l10n.mealsStatusTooLow,
      DayStatus.onTarget => l10n.mealsStatusOnTarget,
    };

/// The name of the item status [status], for screen readers.
String itemStatusText(AppLocalizations l10n, ItemStatus status) =>
    switch (status) {
      ItemStatus.open => l10n.mealsItemOpen,
      ItemStatus.eaten => l10n.mealsItemEaten,
      ItemStatus.skipped => l10n.mealsItemSkipped,
    };

/// The label of the date button: "Hôm nay, T7 13/12" on [today], else
/// "T7 13/12".
String mealsDayLabel(
  AppLocalizations l10n,
  CalendarDay day,
  CalendarDay today,
) {
  final weekday = l10n.mealsWeekdayShort('${day.utcMidnight.weekday}');
  final date =
      '${day.day.toString().padLeft(2, '0')}/'
      '${day.month.toString().padLeft(2, '0')}';
  return day == today
      ? l10n.mealsDayToday(weekday, date)
      : l10n.mealsDayOther(weekday, date);
}

/// A quantity as the quantity field of a sheet holds it: plain digits, at most
/// two decimals, no digit grouping.
String formatQuantityField(double value, String locale) =>
    _format(locale, '0.##').format(value);

/// The number typed in a quantity field, with a comma or a point as the
/// decimal mark, or `null` when it is not a number.
double? parseQuantityText(String text) {
  final trimmed = text.trim();
  // A lone mark with exactly three digits after it, and digits before it, is
  // a thousands separator: "1.000" and "1,000" are 1000.
  if (RegExp(r'^[1-9]\d*[.,]\d{3}$').hasMatch(trimmed)) {
    return double.tryParse(trimmed.replaceAll(RegExp('[.,]'), ''));
  }
  return double.tryParse(trimmed.replaceAll(',', '.'));
}
