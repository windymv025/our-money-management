// The nutrition formulas of FR-73, FR-75 and FR-77 in TypeScript (Story 23.1,
// AD-35, AD-36): the same as `lib/domain/nutrition/energy_plan.dart` and
// `nutrition_totals.dart`, checked against the same vector file. Pure
// functions, no I/O; nothing they return is stored.

/** The energy in one kilogram of body weight, in kcal. */
export const KCAL_PER_KG = 7700;

const DEFAULT_MIN_KCAL_FEMALE = 1200;
const DEFAULT_MIN_KCAL_MALE = 1500;
const DAY_MS = 86_400_000;

export type Sex = 'male' | 'female';
export type Activity = 'sedentary' | 'light' | 'moderate' | 'active' | 'very_active';

/** The TDEE factor of each activity level. */
export const ACTIVITY_FACTOR: Readonly<Record<Activity, number>> = {
  sedentary: 1.2,
  light: 1.375,
  moderate: 1.55,
  active: 1.725,
  very_active: 1.9,
};

/** The profile fields the plan is worked from. */
export interface PlanInput {
  readonly sex: Sex;
  readonly age: number;
  readonly height_cm: number;
  readonly start_weight_kg: number;
  readonly activity: Activity;
  /** `YYYY-MM-DD`. */
  readonly plan_start_on: string;
  readonly goal_weight_kg: number;
  readonly plan_weeks: number;
  readonly min_kcal_override: number | null;
  readonly tolerance_pct: number;
  readonly protein_g_per_kg: number;
  readonly fat_pct: number;
}

export type BmiLabel = 'underweight' | 'normal' | 'overweight' | 'obese1' | 'obese2';

export type PlanAssessment =
  | 'goal_not_below_current'
  | 'below_safe_minimum'
  | 'deficit_too_large'
  | 'faster_than_one_percent'
  | 'reasonable';

export interface EnergyPlan {
  readonly min_kcal: number;
  readonly bmr: number;
  readonly tdee: number;
  readonly bmi: number;
  readonly bmi_label: BmiLabel;
  readonly goal_bmi: number;
  readonly kg_to_lose: number;
  readonly total_deficit: number;
  readonly days: number;
  /** `YYYY-MM-DD`, or `null` when there is no weight to lose. */
  readonly expected_on: string | null;
  readonly deficit_per_day: number;
  readonly deficit_per_week: number;
  readonly kg_per_week: number;
  readonly plan_kcal: number;
  readonly daily_target: number;
  readonly weekly_target: number;
  readonly applied_deficit: number;
  readonly weeks_if_on_target: number | null;
  readonly min_weeks: number;
  readonly protein_g: number;
  readonly fat_g: number;
  readonly carb_g: number;
  readonly assessment: PlanAssessment;
  readonly tolerance_pct: number;
  readonly start_weight_kg: number;
}

/** The label of [bmi] (Asian thresholds, as in the workbook). */
export function bmiLabelOf(bmi: number): BmiLabel {
  if (bmi < 18.5) return 'underweight';
  if (bmi < 23) return 'normal';
  if (bmi < 25) return 'overweight';
  if (bmi < 30) return 'obese1';
  return 'obese2';
}

function dayNumber(day: string): number {
  return Date.parse(`${day}T00:00:00Z`) / DAY_MS;
}

/** [day] (`YYYY-MM-DD`) plus [days] days. */
export function addDays(day: string, days: number): string {
  return new Date((dayNumber(day) + days) * DAY_MS).toISOString().slice(0, 10);
}

/** The plan of [profile], by the formulas of FR-73. */
export function energyPlan(profile: PlanInput): EnergyPlan {
  const weight = profile.start_weight_kg;
  const male = profile.sex === 'male';
  const minKcal = profile.min_kcal_override ?? (male ? DEFAULT_MIN_KCAL_MALE : DEFAULT_MIN_KCAL_FEMALE);
  const bmr = 10 * weight + 6.25 * profile.height_cm - 5 * profile.age + (male ? 5 : -161);
  const tdee = bmr * ACTIVITY_FACTOR[profile.activity];
  const meters = profile.height_cm / 100;
  const bmi = meters > 0 ? weight / (meters * meters) : 0;
  const goalBmi = meters > 0 ? profile.goal_weight_kg / (meters * meters) : 0;
  const kgToLose = weight - profile.goal_weight_kg;
  const totalDeficit = Math.max(kgToLose, 0) * KCAL_PER_KG;
  const planWeeks = Math.max(profile.plan_weeks, 0);
  const days = planWeeks * 7;
  const deficitPerDay = days === 0 ? 0 : totalDeficit / days;
  const kgPerWeek = planWeeks === 0 ? 0 : kgToLose / planWeeks;
  const planKcal = tdee - deficitPerDay;
  const dailyTarget = planKcal > minKcal ? planKcal : minKcal;
  const appliedDeficit = Math.max(tdee - dailyTarget, 0);
  const weeksIfOnTarget = appliedDeficit === 0 ? null : totalDeficit / (appliedDeficit * 7);
  const weeklyLimitKg = Math.min(weight * 0.01, 1);
  const minWeeks = kgToLose > 0 && weeklyLimitKg > 0 ? Math.ceil(kgToLose / weeklyLimitKg) : 0;
  const proteinG = profile.protein_g_per_kg * weight;
  const fatG = (dailyTarget * profile.fat_pct) / 100 / 9;
  const carbRest = (dailyTarget - proteinG * 4 - fatG * 9) / 4;

  let assessment: PlanAssessment;
  if (kgToLose <= 0) assessment = 'goal_not_below_current';
  else if (planKcal < minKcal) assessment = 'below_safe_minimum';
  else if (deficitPerDay > 1000) assessment = 'deficit_too_large';
  else if (kgPerWeek > weight * 0.01) assessment = 'faster_than_one_percent';
  else assessment = 'reasonable';

  return {
    min_kcal: minKcal,
    bmr,
    tdee,
    bmi,
    bmi_label: bmiLabelOf(bmi),
    goal_bmi: goalBmi,
    kg_to_lose: kgToLose,
    total_deficit: totalDeficit,
    days,
    expected_on: kgToLose > 0 ? addDays(profile.plan_start_on, days) : null,
    deficit_per_day: deficitPerDay,
    deficit_per_week: deficitPerDay * 7,
    kg_per_week: kgPerWeek,
    plan_kcal: planKcal,
    daily_target: dailyTarget,
    weekly_target: dailyTarget * 7,
    applied_deficit: appliedDeficit,
    weeks_if_on_target: weeksIfOnTarget,
    min_weeks: minWeeks,
    protein_g: proteinG,
    fat_g: fatG,
    carb_g: carbRest > 0 ? carbRest : 0,
    assessment,
    tolerance_pct: profile.tolerance_pct,
    start_weight_kg: weight,
  };
}

export type DayStatus = 'no_data' | 'over_tdee' | 'over_target' | 'too_low' | 'on_target';

/** How a day with [actualKcal] went against the target (FR-75), the first rule that is true. */
export function dayStatus(actualKcal: number, plan: EnergyPlan): DayStatus {
  if (actualKcal === 0) return 'no_data';
  if (actualKcal > plan.tdee) return 'over_tdee';
  if (actualKcal > plan.daily_target * (1 + plan.tolerance_pct / 100)) return 'over_target';
  if (actualKcal < plan.min_kcal) return 'too_low';
  return 'on_target';
}

/** The planned weight on [day], in kg (FR-77). */
export function planWeightOn(plan: EnergyPlan, profile: PlanInput, day: string): number {
  const elapsed = Math.trunc(dayNumber(day) - dayNumber(profile.plan_start_on));
  const built = Math.max(elapsed, 0) * plan.applied_deficit;
  return profile.start_weight_kg - Math.min(built, plan.total_deficit) / KCAL_PER_KG;
}

/** The fields of a food the nutrients are worked from. */
export interface FoodInput {
  readonly unit: string;
  readonly grams_per_unit: number;
  readonly kcal_per_100g: number;
  readonly protein_per_100g: number;
  readonly carb_per_100g: number;
  readonly fat_per_100g: number;
}

export interface Nutrients {
  readonly grams: number;
  readonly kcal: number;
  readonly protein: number;
  readonly carb: number;
  readonly fat: number;
}

export const ZERO_NUTRIENTS: Nutrients = { grams: 0, kcal: 0, protein: 0, carb: 0, fat: 0 };

function plus(a: Nutrients, b: Nutrients): Nutrients {
  return {
    grams: a.grams + b.grams,
    kcal: a.kcal + b.kcal,
    protein: a.protein + b.protein,
    carb: a.carb + b.carb,
    fat: a.fat + b.fat,
  };
}

/** The nutrients of [quantity] of [food] (FR-75): a gram unit counts 1 g per unit. */
export function itemNutrients(quantity: number, food: FoodInput): Nutrients {
  const perUnit = food.unit.trim().toLowerCase() === 'g' ? 1 : food.grams_per_unit;
  const grams = quantity * perUnit;
  return {
    grams,
    kcal: (food.kcal_per_100g * grams) / 100,
    protein: (food.protein_per_100g * grams) / 100,
    carb: (food.carb_per_100g * grams) / 100,
    fat: (food.fat_per_100g * grams) / 100,
  };
}

/** The fields of a plan item a day total is worked from. */
export interface ItemInput {
  readonly profile_id: string;
  readonly occurred_on: string;
  readonly food_id: string;
  readonly quantity: number;
  readonly status: string;
  readonly unplanned: boolean;
}

export interface DayTotals {
  /** Every item except an unplanned one. */
  readonly plan: Nutrients;
  /** Every item except a skipped one. */
  readonly actual: Nutrients;
}

/**
 * The plan and actual totals of [profileId] on [day] (FR-75). [foods] holds
 * deleted foods too; an item whose food is missing counts for nothing. Pass
 * live items only.
 */
export function dayTotals(
  items: Iterable<ItemInput>,
  foods: ReadonlyMap<string, FoodInput>,
  profileId: string,
  day: string,
): DayTotals {
  let plan = ZERO_NUTRIENTS;
  let actual = ZERO_NUTRIENTS;
  for (const item of items) {
    if (item.profile_id !== profileId || item.occurred_on !== day) continue;
    const food = foods.get(item.food_id);
    if (food === undefined) continue;
    const nutrients = itemNutrients(item.quantity, food);
    if (!item.unplanned) plan = plus(plan, nutrients);
    if (item.status !== 'skipped') actual = plus(actual, nutrients);
  }
  return { plan, actual };
}
