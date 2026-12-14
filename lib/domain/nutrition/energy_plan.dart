import 'package:meta/meta.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// The energy in one kilogram of body weight, in kcal (FR-73).
const double kcalPerKg = 7700;

/// The default minimum of kcal per day for a woman (FR-73).
const double defaultMinKcalFemale = 1200;

/// The default minimum of kcal per day for a man (FR-73).
const double defaultMinKcalMale = 1500;

/// The label of a BMI value (FR-73, Asian thresholds as in the workbook).
enum BmiLabel {
  /// Thiếu cân: below 18.5.
  underweight,

  /// Bình thường: below 23.
  normal,

  /// Thừa cân: below 25.
  overweight,

  /// Béo phì độ I: below 30.
  obese1,

  /// Béo phì độ II: 30 or more.
  obese2,
}

/// The label of [bmi].
BmiLabel bmiLabelOf(double bmi) {
  if (bmi < 18.5) return BmiLabel.underweight;
  if (bmi < 23) return BmiLabel.normal;
  if (bmi < 25) return BmiLabel.overweight;
  if (bmi < 30) return BmiLabel.obese1;
  return BmiLabel.obese2;
}

/// The verdict on a plan, the first branch of FR-73 that is true. The numbers
/// a sentence needs are in [EnergyPlan.weeksIfOnTarget] and
/// [EnergyPlan.minWeeks].
enum PlanAssessment {
  /// The goal weight is not below the current weight.
  goalNotBelowCurrent,

  /// The plan calories are below the safe minimum, so the minimum applies.
  belowSafeMinimum,

  /// A deficit over 1000 kcal per day: too fast.
  deficitTooLarge,

  /// A loss over 1% of the weight per week: a little fast.
  fasterThanOnePercent,

  /// A reasonable and safe plan.
  reasonable,
}

/// Everything derived from a profile (FR-73, AD-35). None of it is stored.
@immutable
final class EnergyPlan {
  /// Creates a plan. Use [energyPlan].
  const new({
    required this.minKcal,
    required this.bmr,
    required this.tdee,
    required this.bmi,
    required this.bmiLabel,
    required this.goalBmi,
    required this.kgToLose,
    required this.totalDeficit,
    required this.days,
    required this.expectedOn,
    required this.deficitPerDay,
    required this.deficitPerWeek,
    required this.kgPerWeek,
    required this.planKcal,
    required this.dailyTarget,
    required this.weeklyTarget,
    required this.appliedDeficit,
    required this.weeksIfOnTarget,
    required this.minWeeks,
    required this.proteinG,
    required this.fatG,
    required this.carbG,
    required this.assessment,
    required this.tolerancePct,
    required this.startWeightKg,
  });

  /// The minimum of kcal per day: the typed one, or 1200 / 1500 by sex.
  final double minKcal;

  /// The basal metabolic rate (Mifflin-St Jeor), from the start weight.
  final double bmr;

  /// BMR times the activity factor.
  final double tdee;

  /// The BMI at the start weight.
  final double bmi;

  /// The label of [bmi].
  final BmiLabel bmiLabel;

  /// The BMI at the goal weight.
  final double goalBmi;

  /// Start weight minus goal weight; negative when the goal is higher.
  final double kgToLose;

  /// `max(0, kgToLose) * 7700`.
  final double totalDeficit;

  /// Plan weeks times 7.
  final int days;

  /// The start day plus [days], or `null` when there is no weight to lose.
  final CalendarDay? expectedOn;

  /// [totalDeficit] over [days]; 0 when [days] is 0.
  final double deficitPerDay;

  /// [deficitPerDay] times 7.
  final double deficitPerWeek;

  /// [kgToLose] over the plan weeks; 0 when there are none.
  final double kgPerWeek;

  /// [tdee] minus [deficitPerDay].
  final double planKcal;

  /// ★ The kcal target per day: the larger of [planKcal] and [minKcal].
  final double dailyTarget;

  /// The kcal target per week: [dailyTarget] times 7.
  final double weeklyTarget;

  /// `max(0, tdee - dailyTarget)`: the deficit the target really gives.
  final double appliedDeficit;

  /// Weeks needed when eating exactly the target, or `null` when
  /// [appliedDeficit] is 0 ("không giảm được").
  final double? weeksIfOnTarget;

  /// The shortest weeks advised: `ceil(kg / min(1, weight * 1%))`; 0 with no
  /// weight to lose.
  final int minWeeks;

  /// The protein target, in grams.
  final double proteinG;

  /// The fat target, in grams.
  final double fatG;

  /// The carb target, in grams: what is left of [dailyTarget].
  final double carbG;

  /// The verdict on the plan.
  final PlanAssessment assessment;

  /// The tolerance over the target, in percent (copied from the profile).
  final double tolerancePct;

  /// The weight the plan starts from, in kg (copied from the profile).
  final double startWeightKg;

  @override
  String toString() => 'EnergyPlan()';
}

/// The plan of [profile], by the formulas of FR-73 (the same as the Excel
/// workbook). A pure function; nothing it returns is stored (AD-11).
EnergyPlan energyPlan(NutritionProfile profile) {
  final weight = profile.startWeightKg;
  final isMale = profile.sex == NutritionSex.male;
  final minKcal =
      profile.minKcalOverride ??
      (isMale ? defaultMinKcalMale : defaultMinKcalFemale);
  final bmr =
      10 * weight +
      6.25 * profile.heightCm -
      5 * profile.age +
      (isMale ? 5 : -161);
  final tdee = bmr * profile.activity.factor;
  final meters = profile.heightCm / 100;
  final bmi = meters > 0 ? weight / (meters * meters) : 0.0;
  final goalBmi = meters > 0 ? profile.goalWeightKg / (meters * meters) : 0.0;
  final kgToLose = weight - profile.goalWeightKg;
  final totalDeficit = (kgToLose > 0 ? kgToLose : 0.0) * kcalPerKg;
  final planWeeks = profile.planWeeks > 0 ? profile.planWeeks : 0;
  final days = planWeeks * 7;
  final deficitPerDay = days == 0 ? 0.0 : totalDeficit / days;
  final kgPerWeek = planWeeks == 0 ? 0.0 : kgToLose / planWeeks;
  final planKcal = tdee - deficitPerDay;
  final dailyTarget = planKcal > minKcal ? planKcal : minKcal;
  final appliedDeficit = tdee - dailyTarget > 0 ? tdee - dailyTarget : 0.0;
  final weeksIfOnTarget = appliedDeficit == 0
      ? null
      : totalDeficit / (appliedDeficit * 7);
  final weeklyLimitKg = weight * 0.01 < 1 ? weight * 0.01 : 1.0;
  final minWeeks = kgToLose > 0 && weeklyLimitKg > 0
      ? (kgToLose / weeklyLimitKg).ceil()
      : 0;
  final proteinG = profile.proteinGPerKg * weight;
  final fatG = dailyTarget * profile.fatPct / 100 / 9;
  final carbRest = (dailyTarget - proteinG * 4 - fatG * 9) / 4;

  final PlanAssessment assessment;
  if (kgToLose <= 0) {
    assessment = PlanAssessment.goalNotBelowCurrent;
  } else if (planKcal < minKcal) {
    assessment = PlanAssessment.belowSafeMinimum;
  } else if (deficitPerDay > 1000) {
    assessment = PlanAssessment.deficitTooLarge;
  } else if (kgPerWeek > weight * 0.01) {
    assessment = PlanAssessment.fasterThanOnePercent;
  } else {
    assessment = PlanAssessment.reasonable;
  }

  return EnergyPlan(
    minKcal: minKcal,
    bmr: bmr,
    tdee: tdee,
    bmi: bmi,
    bmiLabel: bmiLabelOf(bmi),
    goalBmi: goalBmi,
    kgToLose: kgToLose,
    totalDeficit: totalDeficit,
    days: days,
    expectedOn: kgToLose > 0 ? profile.planStartOn.addDays(days) : null,
    deficitPerDay: deficitPerDay,
    deficitPerWeek: deficitPerDay * 7,
    kgPerWeek: kgPerWeek,
    planKcal: planKcal,
    dailyTarget: dailyTarget,
    weeklyTarget: dailyTarget * 7,
    appliedDeficit: appliedDeficit,
    weeksIfOnTarget: weeksIfOnTarget,
    minWeeks: minWeeks,
    proteinG: proteinG,
    fatG: fatG,
    carbG: carbRest > 0 ? carbRest : 0.0,
    assessment: assessment,
    tolerancePct: profile.tolerancePct,
    startWeightKg: weight,
  );
}
