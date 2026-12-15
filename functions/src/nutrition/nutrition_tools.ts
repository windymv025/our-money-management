// The read side of the Ăn uống MCP tools (Story 23.1, FR-79, AD-35, AD-36):
// foods, profiles with their computed targets, and the meal plan of a date
// range, read with the Admin SDK from the household's own collections. The
// tools exist only while `settings/nutrition` has `enabled` and `ai_enabled`
// on. Nothing here is written, and nothing here is logged (AD-15).
import type { DocumentData, Firestore } from 'firebase-admin/firestore';

import type { McpContext } from '../mcp/auth.ts';
import { McpToolInputError } from '../mcp/read_tools.ts';
import {
  type Activity,
  type EnergyPlan,
  energyPlan,
  type FoodInput,
  itemNutrients,
  type PlanInput,
  type Sex,
} from './energy_plan.ts';

/** Most days one `list_meal_plan` call covers (both ends included). */
export const MAX_MEAL_PLAN_DAYS = 31;

/** Most plan items one `list_meal_plan` call returns. */
export const MAX_MEAL_PLAN_ITEMS = 2000;

const DAY_MS = 86_400_000;
const DAY_FORMAT = /^\d{4}-\d{2}-\d{2}$/;
const MEAL_ORDER: Readonly<Record<string, number>> = { breakfast: 0, lunch: 1, snack: 2, dinner: 3 };
const SEXES: readonly string[] = ['male', 'female'];
const ACTIVITIES: readonly string[] = ['sedentary', 'light', 'moderate', 'active', 'very_active'];

function householdRef(db: Firestore, ctx: McpContext): FirebaseFirestore.DocumentReference {
  return db.collection('households').doc(ctx.hid);
}

function isLive(data: DocumentData): boolean {
  return data.deleted_at === undefined || data.deleted_at === null;
}

function text(value: unknown): string {
  return typeof value === 'string' ? value : '';
}

function numberOr(value: unknown, fallback: number): number {
  return typeof value === 'number' && Number.isFinite(value) ? value : fallback;
}

function numberOrNull(value: unknown): number | null {
  return typeof value === 'number' && Number.isFinite(value) ? value : null;
}

/**
 * Whether the household turned the module and its AI tools on
 * (`settings/nutrition`: `enabled` and `ai_enabled`, AD-36). Read again for
 * every request.
 */
export async function nutritionAiEnabled(db: Firestore, ctx: McpContext): Promise<boolean> {
  const snapshot = await householdRef(db, ctx).collection('settings').doc('nutrition').get();
  return snapshot.get('enabled') === true && snapshot.get('ai_enabled') === true;
}

function isDay(day: string): boolean {
  const value = DAY_FORMAT.test(day) ? Date.parse(`${day}T00:00:00Z`) : Number.NaN;
  return !Number.isNaN(value) && new Date(value).toISOString().slice(0, 10) === day;
}

function dayNumber(day: string, name: string): number {
  if (!isDay(day)) throw new McpToolInputError(`${name} must be a day, YYYY-MM-DD.`);
  return Date.parse(`${day}T00:00:00Z`) / DAY_MS;
}

/** One food as the tool returns it. */
export interface McpFood {
  readonly id: string;
  readonly name: string;
  readonly short_name: string | null;
  readonly unit: string;
  readonly grams_per_unit: number;
  readonly kcal_per_100g: number;
  readonly protein_per_100g: number;
  readonly carb_per_100g: number;
  readonly fat_per_100g: number;
  readonly group: string;
  readonly favorite: boolean;
  readonly shopping: string;
}

function foodInput(data: DocumentData): FoodInput {
  return {
    unit: text(data.unit),
    grams_per_unit: numberOr(data.grams_per_unit, 0),
    kcal_per_100g: numberOr(data.kcal_per_100g, 0),
    protein_per_100g: numberOr(data.protein_per_100g, 0),
    carb_per_100g: numberOr(data.carb_per_100g, 0),
    fat_per_100g: numberOr(data.fat_per_100g, 0),
  };
}

/** The household's foods that are not deleted. */
export async function listFoods(db: Firestore, ctx: McpContext): Promise<McpFood[]> {
  const snapshot = await householdRef(db, ctx).collection('nutrition_foods').get();
  return snapshot.docs
    .filter((doc) => isLive(doc.data()))
    .map((doc) => {
      const data = doc.data();
      return {
        id: doc.id,
        name: text(data.name),
        short_name: typeof data.short_name === 'string' ? data.short_name : null,
        ...foodInput(data),
        group: text(data.group),
        favorite: data.favorite === true,
        shopping: text(data.shopping),
      };
    })
    .sort((a, b) => a.name.localeCompare(b.name) || a.id.localeCompare(b.id));
}

/** One profile with the targets worked out from it. */
export interface McpMealProfile {
  readonly id: string;
  readonly display_name: string;
  readonly sex: string;
  readonly age: number | null;
  readonly height_cm: number | null;
  readonly start_weight_kg: number | null;
  readonly activity: string;
  readonly plan_start_on: string;
  readonly goal_weight_kg: number | null;
  readonly plan_weeks: number | null;
  readonly min_kcal_override: number | null;
  readonly tolerance_pct: number | null;
  readonly protein_g_per_kg: number | null;
  readonly fat_pct: number | null;
  /** The targets of [energyPlan], or `null` when the profile lacks a field the formulas need. */
  readonly targets: {
    readonly min_kcal: number;
    readonly tdee: number;
    readonly daily_target: number;
    readonly weekly_target: number;
    readonly protein_g: number;
    readonly fat_g: number;
    readonly carb_g: number;
    readonly expected_on: string | null;
    readonly assessment: EnergyPlan['assessment'];
  } | null;
}

function planInput(data: DocumentData): PlanInput | null {
  const age = numberOrNull(data.age);
  const height = numberOrNull(data.height_cm);
  const weight = numberOrNull(data.start_weight_kg);
  const goal = numberOrNull(data.goal_weight_kg);
  const weeks = numberOrNull(data.plan_weeks);
  const tolerance = numberOrNull(data.tolerance_pct);
  const protein = numberOrNull(data.protein_g_per_kg);
  const fat = numberOrNull(data.fat_pct);
  const start: unknown = data.plan_start_on;
  if (
    !SEXES.includes(String(data.sex)) ||
    !ACTIVITIES.includes(String(data.activity)) ||
    typeof start !== 'string' ||
    !isDay(start) ||
    age === null ||
    height === null ||
    weight === null ||
    goal === null ||
    weeks === null ||
    weeks < 0 ||
    weeks > 520 ||
    tolerance === null ||
    protein === null ||
    fat === null
  ) {
    return null;
  }
  return {
    sex: data.sex as Sex,
    age,
    height_cm: height,
    start_weight_kg: weight,
    activity: data.activity as Activity,
    plan_start_on: start,
    goal_weight_kg: goal,
    plan_weeks: weeks,
    min_kcal_override: numberOrNull(data.min_kcal_override),
    tolerance_pct: tolerance,
    protein_g_per_kg: protein,
    fat_pct: fat,
  };
}

function profileOf(id: string, data: DocumentData): McpMealProfile {
  const input = planInput(data);
  const plan = input === null ? null : energyPlan(input);
  return {
    id,
    display_name: text(data.display_name),
    sex: text(data.sex),
    age: numberOrNull(data.age),
    height_cm: numberOrNull(data.height_cm),
    start_weight_kg: numberOrNull(data.start_weight_kg),
    activity: text(data.activity),
    plan_start_on: text(data.plan_start_on),
    goal_weight_kg: numberOrNull(data.goal_weight_kg),
    plan_weeks: numberOrNull(data.plan_weeks),
    min_kcal_override: numberOrNull(data.min_kcal_override),
    tolerance_pct: numberOrNull(data.tolerance_pct),
    protein_g_per_kg: numberOrNull(data.protein_g_per_kg),
    fat_pct: numberOrNull(data.fat_pct),
    targets:
      plan === null
        ? null
        : {
            min_kcal: plan.min_kcal,
            tdee: plan.tdee,
            daily_target: plan.daily_target,
            weekly_target: plan.weekly_target,
            protein_g: plan.protein_g,
            fat_g: plan.fat_g,
            carb_g: plan.carb_g,
            expected_on: plan.expected_on,
            assessment: plan.assessment,
          },
  };
}

/** The household's profiles that are not deleted, with their computed targets. */
export async function listMealProfiles(db: Firestore, ctx: McpContext): Promise<McpMealProfile[]> {
  const snapshot = await householdRef(db, ctx).collection('nutrition_profiles').get();
  return snapshot.docs
    .filter((doc) => isLive(doc.data()))
    .map((doc) => profileOf(doc.id, doc.data()))
    .sort((a, b) => a.display_name.localeCompare(b.display_name) || a.id.localeCompare(b.id));
}

/** One plan item with its nutrients worked out. */
export interface McpMealItem {
  readonly id: string;
  readonly profile_id: string;
  readonly occurred_on: string;
  readonly meal: string;
  readonly food_id: string;
  readonly quantity: number;
  readonly status: string;
  readonly unplanned: boolean;
  readonly cooking: string | null;
  readonly note: string | null;
  readonly kcal: number | null;
  readonly protein_g: number | null;
}

export interface ListMealPlanArgs {
  readonly profile_id?: string | undefined;
  readonly from: string;
  readonly to: string;
}

/**
 * The live plan items of a profile (or of every live profile) from `from` to
 * `to`, at most 31 days and 2,000 items. The items of a deleted profile are
 * hidden; an item of a deleted food stays, with its nutrients.
 */
export async function listMealPlan(
  db: Firestore,
  ctx: McpContext,
  args: ListMealPlanArgs,
): Promise<{ items: McpMealItem[] }> {
  const from = dayNumber(args.from, 'from');
  const to = dayNumber(args.to, 'to');
  if (to < from) throw new McpToolInputError('to must not be before from.');
  if (to - from + 1 > MAX_MEAL_PLAN_DAYS) {
    throw new McpToolInputError(`The range is at most ${MAX_MEAL_PLAN_DAYS} days.`);
  }
  const household = householdRef(db, ctx);
  const profileId = args.profile_id === undefined || args.profile_id === '' ? null : args.profile_id;
  const profiles = await household.collection('nutrition_profiles').get();
  const live = new Set(profiles.docs.filter((doc) => isLive(doc.data())).map((doc) => doc.id));
  if (profileId !== null && !live.has(profileId)) throw new McpToolInputError('The profile does not exist.');

  let query = household
    .collection('nutrition_plan_items')
    .where('occurred_on', '>=', args.from)
    .where('occurred_on', '<=', args.to);
  if (profileId !== null) query = query.where('profile_id', '==', profileId);
  // At most 31 days of one household's items, so no `limit`: deleted rows must not count against the cap.
  const [snapshot, foodDocs] = await Promise.all([query.get(), household.collection('nutrition_foods').get()]);
  // Deleted foods stay in the map: an old item still counts (AD-35).
  const foods = new Map(foodDocs.docs.map((doc) => [doc.id, foodInput(doc.data())] as const));

  const items: McpMealItem[] = [];
  for (const doc of snapshot.docs) {
    const data = doc.data();
    if (!isLive(data) || !live.has(text(data.profile_id))) continue;
    const food = foods.get(text(data.food_id));
    const quantity = numberOr(data.quantity, 0);
    const nutrients = food === undefined ? null : itemNutrients(quantity, food);
    items.push({
      id: doc.id,
      profile_id: text(data.profile_id),
      occurred_on: text(data.occurred_on),
      meal: text(data.meal),
      food_id: text(data.food_id),
      quantity,
      status: text(data.status),
      unplanned: data.unplanned === true,
      cooking: typeof data.cooking === 'string' ? data.cooking : null,
      note: typeof data.note === 'string' ? data.note : null,
      kcal: nutrients?.kcal ?? null,
      protein_g: nutrients?.protein ?? null,
    });
  }
  if (items.length > MAX_MEAL_PLAN_ITEMS) {
    throw new McpToolInputError(`The range holds more than ${MAX_MEAL_PLAN_ITEMS} items. Ask for fewer days or one profile.`);
  }
  items.sort(
    (a, b) =>
      a.occurred_on.localeCompare(b.occurred_on) ||
      (MEAL_ORDER[a.meal] ?? 9) - (MEAL_ORDER[b.meal] ?? 9) ||
      a.id.localeCompare(b.id),
  );
  return { items };
}
