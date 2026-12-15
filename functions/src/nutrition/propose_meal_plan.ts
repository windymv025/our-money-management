// `propose_meal_plan` (Story 23.2, FR-79, AD-36): an AI proposes the meal plan
// of 1 to 7 days for one profile. The server checks it and stores one pending
// proposal at `private/{membership_id}/proposals/{id}`; it never writes
// `nutrition_plan_items`. The member previews and applies it in the app.
import type { DocumentData, Firestore } from 'firebase-admin/firestore';

import { runeLength } from '../commands/request_checks.ts';
import type { McpContext } from '../mcp/auth.ts';
import { requireRecorder, requireRoomForProposal, storeProposal, type ProposalReceipt } from '../mcp/propose_tools.ts';
import { McpToolInputError } from '../mcp/read_tools.ts';
import { dayTotals, type FoodInput } from './energy_plan.ts';
import { listMealProfiles } from './nutrition_tools.ts';

/** Most different days one proposal covers. */
export const MAX_PROPOSAL_DAYS = 7;

/** Most items one proposal carries. */
export const MAX_PROPOSAL_ITEMS = 60;

/** How far ahead of today a proposed day may be. */
export const MAX_DAYS_AHEAD = 30;

const MAX_QUANTITY = 10_000;
const MAX_COOKING_LENGTH = 80;
const MAX_ITEM_NOTE_LENGTH = 500;
const MAX_NOTE_LENGTH = 500;
const DAY_MS = 86_400_000;
const VIETNAM_OFFSET_MS = 7 * 3_600_000;
const DAY_FORMAT = /^\d{4}-\d{2}-\d{2}$/;
const MEALS: readonly string[] = ['breakfast', 'lunch', 'snack', 'dinner'];
const MODES: readonly string[] = ['add', 'replace'];

/** One item the AI proposes. */
export interface ProposedMealItem {
  readonly occurred_on: string;
  readonly meal: string;
  readonly food_id: string;
  readonly quantity: number;
  readonly cooking?: string | undefined;
  readonly note?: string | undefined;
}

export interface ProposeMealPlanArgs {
  readonly profile_id: string;
  readonly mode: string;
  readonly items: readonly ProposedMealItem[];
  readonly note?: string | undefined;
}

/** What the tool answers: the receipt and a short summary of each day. */
export interface MealPlanReceipt extends ProposalReceipt {
  readonly days: number;
  readonly items: number;
  readonly summary: readonly { readonly occurred_on: string; readonly kcal: number; readonly daily_target: number | null }[];
}

/** Today in Vietnam (UTC+7), `YYYY-MM-DD`. */
export function vietnamToday(now: Date = new Date()): string {
  return new Date(now.getTime() + VIETNAM_OFFSET_MS).toISOString().slice(0, 10);
}

function dayNumber(day: unknown, name: string): number {
  const value = typeof day === 'string' && DAY_FORMAT.test(day) ? Date.parse(`${day}T00:00:00Z`) : Number.NaN;
  if (Number.isNaN(value) || new Date(value).toISOString().slice(0, 10) !== day) {
    throw new McpToolInputError(`${name} must be a day, YYYY-MM-DD.`);
  }
  return value / DAY_MS;
}

function isId(value: unknown): value is string {
  return typeof value === 'string' && value !== '' && !value.includes('/');
}

function number(value: unknown): number {
  return typeof value === 'number' && Number.isFinite(value) ? value : 0;
}

function foodInput(data: DocumentData): FoodInput {
  return {
    unit: typeof data.unit === 'string' ? data.unit : '',
    grams_per_unit: number(data.grams_per_unit),
    kcal_per_100g: number(data.kcal_per_100g),
    protein_per_100g: number(data.protein_per_100g),
    carb_per_100g: number(data.carb_per_100g),
    fat_per_100g: number(data.fat_per_100g),
  };
}

function checkItem(item: ProposedMealItem, today: number): void {
  const day = dayNumber(item.occurred_on, 'occurred_on');
  if (day < today || day > today + MAX_DAYS_AHEAD) {
    throw new McpToolInputError(`occurred_on must be from today to ${MAX_DAYS_AHEAD} days after (Vietnam time).`);
  }
  if (!MEALS.includes(item.meal)) throw new McpToolInputError('meal must be breakfast, lunch, snack or dinner.');
  if (!isId(item.food_id)) throw new McpToolInputError('food_id must be an ID from list_foods.');
  if (!Number.isFinite(item.quantity) || item.quantity <= 0 || item.quantity > MAX_QUANTITY) {
    throw new McpToolInputError(`quantity must be above 0 and at most ${MAX_QUANTITY}.`);
  }
  if (item.cooking !== undefined && runeLength(item.cooking) > MAX_COOKING_LENGTH) {
    throw new McpToolInputError(`cooking is at most ${MAX_COOKING_LENGTH} characters.`);
  }
  if (item.note !== undefined && runeLength(item.note) > MAX_ITEM_NOTE_LENGTH) {
    throw new McpToolInputError(`An item note is at most ${MAX_ITEM_NOTE_LENGTH} characters.`);
  }
}

/** `propose_meal_plan`: checks [args] as the app would accept them and stores one pending proposal. */
export async function proposeMealPlan(
  db: Firestore,
  ctx: McpContext,
  args: ProposeMealPlanArgs,
  now: Date = new Date(),
): Promise<MealPlanReceipt> {
  requireRecorder(ctx);
  if (!MODES.includes(args.mode)) throw new McpToolInputError('mode must be add or replace.');
  if (!isId(args.profile_id)) throw new McpToolInputError('profile_id must be an ID from list_meal_profiles.');
  if (args.items.length === 0) throw new McpToolInputError('items must hold at least one item.');
  if (args.items.length > MAX_PROPOSAL_ITEMS) {
    throw new McpToolInputError(`A proposal holds at most ${MAX_PROPOSAL_ITEMS} items.`);
  }
  if (args.note !== undefined && runeLength(args.note) > MAX_NOTE_LENGTH) {
    throw new McpToolInputError(`note is at most ${MAX_NOTE_LENGTH} characters.`);
  }
  const today = dayNumber(vietnamToday(now), 'today');
  for (const item of args.items) checkItem(item, today);
  const days = [...new Set(args.items.map((item) => item.occurred_on))].sort();
  if (days.length > MAX_PROPOSAL_DAYS) {
    throw new McpToolInputError(`A proposal covers at most ${MAX_PROPOSAL_DAYS} different days.`);
  }

  const household = db.collection('households').doc(ctx.hid);
  const profile = (await household.collection('nutrition_profiles').doc(args.profile_id).get()).data();
  if (profile === undefined || (profile.deleted_at ?? null) !== null) {
    throw new McpToolInputError('The profile does not exist or was deleted (see list_meal_profiles).');
  }
  const foodIds = [...new Set(args.items.map((item) => item.food_id))];
  const foodDocs = await db.getAll(...foodIds.map((id) => household.collection('nutrition_foods').doc(id)));
  const foods = new Map<string, FoodInput>();
  for (const doc of foodDocs) {
    const data = doc.data();
    if (data === undefined || (data.deleted_at ?? null) !== null) {
      throw new McpToolInputError('A food does not exist or was deleted (see list_foods).');
    }
    foods.set(doc.id, foodInput(data));
  }
  await requireRoomForProposal(db, ctx);

  const items = args.items.map((item) => ({
    occurred_on: item.occurred_on,
    meal: item.meal,
    food_id: item.food_id,
    quantity: item.quantity,
    ...(item.cooking === undefined ? {} : { cooking: item.cooking }),
    ...(item.note === undefined ? {} : { note: item.note }),
  }));
  const target = (await listMealProfiles(db, ctx)).find((p) => p.id === args.profile_id)?.targets ?? null;
  const asPlanned = items.map((item) => ({ ...item, profile_id: args.profile_id, status: 'open', unplanned: false }));
  const summary = days.map((day) => ({
    occurred_on: day,
    kcal: Math.round(dayTotals(asPlanned, foods, args.profile_id, day).plan.kcal),
    daily_target: target?.daily_target ?? null,
  }));
  const receipt = await storeProposal(db, ctx, 'propose_meal_plan', {
    action: 'meal_plan',
    target_id: args.profile_id,
    target_zone: null,
    base_edited_at: null,
    payload: { mode: args.mode, items, note: args.note ?? null },
  });
  return { ...receipt, days: days.length, items: items.length, summary };
}
