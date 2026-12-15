// The TypeScript nutrition formulas against the vector file the Dart ones use
// (Story 23.1, AD-35, AD-36): every vector, to 1e-6.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { describe, it } from 'node:test';

import {
  bmiLabelOf,
  dayStatus,
  dayTotals,
  energyPlan,
  itemNutrients,
  planWeightOn,
  type FoodInput,
  type PlanInput,
} from '../src/nutrition/energy_plan.ts';

interface Vector {
  readonly name: string;
  readonly note: string;
  readonly input: PlanInput;
  readonly expected: Record<string, unknown> & {
    readonly plan_weights: { day: string; weight_kg: number }[];
    readonly day_statuses: { actual_kcal: number; status: string }[];
  };
}

const file = JSON.parse(
  readFileSync(new URL('../../test/fixtures/nutrition/energy_plan_vectors.json', import.meta.url), 'utf8'),
) as { tolerance: number; vectors: Vector[] };

function near(actual: number, expected: unknown, reason: string): void {
  assert.ok(Math.abs(actual - Number(expected)) <= file.tolerance, `${reason}: ${actual} vs ${String(expected)}`);
}

describe('energyPlan vectors', () => {
  it('has at least 12 vectors', () => {
    assert.ok(file.vectors.length >= 12);
  });

  for (const vector of file.vectors) {
    it(vector.name, () => {
      const plan = energyPlan(vector.input);
      const expected = vector.expected;
      for (const [key, value] of Object.entries(expected)) {
        if (key === 'plan_weights' || key === 'day_statuses') continue;
        const actual = (plan as unknown as Record<string, unknown>)[key];
        if (typeof value === 'number') near(actual as number, value, key);
        else assert.equal(actual, value, key);
      }
      for (const row of expected.plan_weights) {
        near(planWeightOn(plan, vector.input, row.day), row.weight_kg, `weight on ${row.day}`);
      }
      for (const row of expected.day_statuses) {
        assert.equal(dayStatus(row.actual_kcal, plan), row.status, `status at ${row.actual_kcal}`);
      }
    });
  }
});

describe('nutrition helpers', () => {
  it('BMI labels change at 18.5, 23, 25 and 30', () => {
    assert.equal(bmiLabelOf(18.49), 'underweight');
    assert.equal(bmiLabelOf(18.5), 'normal');
    assert.equal(bmiLabelOf(23), 'overweight');
    assert.equal(bmiLabelOf(25), 'obese1');
    assert.equal(bmiLabelOf(30), 'obese2');
  });

  const rice: FoodInput = {
    unit: 'bát',
    grams_per_unit: 150,
    kcal_per_100g: 130,
    protein_per_100g: 2.7,
    carb_per_100g: 28,
    fat_per_100g: 0.3,
  };
  const oil: FoodInput = {
    unit: 'g',
    grams_per_unit: 99,
    kcal_per_100g: 900,
    protein_per_100g: 0,
    carb_per_100g: 0,
    fat_per_100g: 100,
  };

  it('itemNutrients uses the unit weight, and 1 g per unit for grams', () => {
    const bowl = itemNutrients(2, rice);
    near(bowl.grams, 300, 'grams');
    near(bowl.kcal, 390, 'kcal');
    near(bowl.protein, 8.1, 'protein');
    near(itemNutrients(10, oil).grams, 10, 'gram unit');
  });

  it('dayTotals leaves unplanned out of the plan and skipped out of the actual', () => {
    const foods = new Map([['rice', rice]]);
    const item = (status: string, unplanned: boolean, day = '2026-12-14') => ({
      profile_id: 'p1',
      occurred_on: day,
      food_id: 'rice',
      quantity: 1,
      status,
      unplanned,
    });
    const totals = dayTotals(
      [
        item('open', false),
        item('eaten', true),
        item('skipped', false),
        item('open', false, '2026-12-15'),
        { ...item('open', false), food_id: 'gone' },
      ],
      foods,
      'p1',
      '2026-12-14',
    );
    near(totals.plan.kcal, 195 * 2, 'plan');
    near(totals.actual.kcal, 195 * 2, 'actual');
  });
});
