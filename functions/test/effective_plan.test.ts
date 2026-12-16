// Tests of `effectivePlan` (Story 18.1, AD-33) over the cases that the Dart
// copy runs too: test/fixtures/effective_plan_cases.json.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { describe, it } from 'node:test';

import {
  effectivePlan,
  type PlanSourceInput,
  type PlanSourceKind,
  type SourceTier,
} from '../src/plan/effective_plan.ts';

interface CaseSource {
  readonly source: PlanSourceKind;
  readonly tier: SourceTier;
  readonly starts_at?: string | null;
  readonly expires_at?: string | null;
  readonly revoked_at?: string | null;
  readonly owner_active: boolean;
}

interface Case {
  readonly name: string;
  readonly now: string;
  readonly sources: readonly CaseSource[];
  readonly expected: { readonly tier: string; readonly source: string | null; readonly expires_at: string | null };
}

const FIXTURE = new URL('../../test/fixtures/effective_plan_cases.json', import.meta.url);
const { cases } = JSON.parse(readFileSync(FIXTURE, 'utf8')) as { cases: Case[] };

function date(value: string | null | undefined): Date | null {
  return value === undefined || value === null ? null : new Date(value);
}

function inputOf(source: CaseSource): PlanSourceInput {
  return {
    source: source.source,
    tier: source.tier,
    startsAt: date(source.starts_at),
    expiresAt: date(source.expires_at),
    revokedAt: date(source.revoked_at),
    ownerActive: source.owner_active,
  };
}

describe('effectivePlan', () => {
  it('has cases to run', () => {
    assert.ok(cases.length >= 10);
  });

  for (const testCase of cases) {
    it(testCase.name, () => {
      const plan = effectivePlan(testCase.sources.map(inputOf), new Date(testCase.now));
      assert.equal(plan.tier, testCase.expected.tier);
      assert.equal(plan.source, testCase.expected.source);
      assert.equal(plan.expiresAt?.toISOString() ?? null, date(testCase.expected.expires_at)?.toISOString() ?? null);
    });
  }
});
