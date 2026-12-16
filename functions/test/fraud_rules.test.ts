// Tests of the pure fraud flag rules (Story 18.7, FR-71): each rule at its
// threshold, the window edges with a fake clock, no duplicate flag, and the
// request checks of `adminResolveFraudFlag`.
import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import {
  appCheckFailuresFlag,
  newFlags,
  parseListRequest,
  parseResolveRequest,
  planMismatchFlag,
  redeemBurstFlag,
  sharedDeviceFlag,
} from '../src/admin/fraud.ts';

const NOW = new Date('2026-12-16T10:00:00Z');
const ago = (ms: number): Date => new Date(NOW.getTime() - ms);
const MINUTE = 60_000;
const HOUR = 60 * MINUTE;
const DAY = 24 * HOUR;

describe('sharedDeviceFlag', () => {
  const at = (uid: string, ms = 0) => ({ uid, at: ago(ms) });

  it('needs 3 distinct accounts: 2 do not raise it, 3 do', () => {
    assert.equal(sharedDeviceFlag('a', 'h', [at('a'), at('b')], NOW), undefined);
    const flag = sharedDeviceFlag('a', 'h', [at('a'), at('b'), at('c')], NOW);
    assert.equal(flag?.kind, 'shared_device');
    assert.equal(flag?.uid, 'a');
    assert.equal(flag?.evidence.account_count, 3);
  });

  it('counts an account once however often it redeemed', () => {
    assert.equal(sharedDeviceFlag('a', 'h', [at('a'), at('a'), at('b'), at('b')], NOW), undefined);
  });

  it('keeps the 30-day boundary in and drops older redeems', () => {
    assert.ok(sharedDeviceFlag('a', 'h', [at('a'), at('b'), at('c', 30 * DAY)], NOW) !== undefined);
    assert.equal(sharedDeviceFlag('a', 'h', [at('a'), at('b'), at('c', 30 * DAY + 1)], NOW), undefined);
  });
});

describe('redeemBurstFlag', () => {
  it('raises at 5 attempts in 10 minutes, not at 4', () => {
    const four = [1, 2, 3, 4].map((m) => ago(m * MINUTE));
    assert.equal(redeemBurstFlag('a', four, NOW), undefined);
    const flag = redeemBurstFlag('a', [...four, NOW], NOW);
    assert.equal(flag?.kind, 'redeem_burst');
    assert.equal(flag?.evidence.count, 5);
  });

  it('keeps the 10-minute boundary in and drops older attempts', () => {
    const edge = [NOW, ago(MINUTE), ago(2 * MINUTE), ago(3 * MINUTE), ago(10 * MINUTE)];
    assert.ok(redeemBurstFlag('a', edge, NOW) !== undefined);
    const late = [NOW, ago(MINUTE), ago(2 * MINUTE), ago(3 * MINUTE), ago(10 * MINUTE + 1)];
    assert.equal(redeemBurstFlag('a', late, NOW), undefined);
  });
});

describe('appCheckFailuresFlag', () => {
  it('raises at 3 failures in 24 hours, not at 2', () => {
    assert.equal(appCheckFailuresFlag('a', [NOW, ago(HOUR)], NOW), undefined);
    const flag = appCheckFailuresFlag('a', [NOW, ago(HOUR), ago(23 * HOUR)], NOW);
    assert.equal(flag?.kind, 'app_check_failures');
    assert.equal(flag?.evidence.count, 3);
  });

  it('drops failures older than 24 hours', () => {
    assert.ok(appCheckFailuresFlag('a', [NOW, ago(HOUR), ago(24 * HOUR)], NOW) !== undefined);
    assert.equal(appCheckFailuresFlag('a', [NOW, ago(HOUR), ago(24 * HOUR + 1)], NOW), undefined);
  });
});

describe('planMismatchFlag', () => {
  it('raises only when the declared Plan differs from the server', () => {
    assert.equal(planMismatchFlag('a', 'free', 'free'), undefined);
    const flag = planMismatchFlag('a', 'premium', 'free');
    assert.equal(flag?.kind, 'plan_mismatch');
    assert.deepEqual(flag?.evidence, { declared_tier: 'premium', server_tier: 'free' });
  });
});

describe('newFlags', () => {
  it('drops drafts whose kind is already open and repeats inside the list', () => {
    const burst = redeemBurstFlag('a', [NOW, NOW, NOW, NOW, NOW], NOW);
    const mismatch = planMismatchFlag('a', 'premium', 'free');
    assert.equal(newFlags([burst, mismatch, undefined], new Set()).length, 2);
    assert.deepEqual(
      newFlags([burst, mismatch], new Set(['redeem_burst'])).map((f) => f.kind),
      ['plan_mismatch'],
    );
    assert.equal(newFlags([burst, burst], new Set()).length, 1);
  });
});

describe('request checks', () => {
  const id = '0198a0f0-0000-7000-8000-000000000001';

  it('accepts a resolve request and trims the note', () => {
    assert.deepEqual(parseResolveRequest({ id, status: 'resolved', note: '  revoked  ' }), {
      id,
      status: 'resolved',
      note: 'revoked',
    });
    assert.equal(parseResolveRequest({ id, status: 'dismissed', note: 'fine' }).status, 'dismissed');
  });

  it('rejects an empty note, a long note, a wrong status or id, and extra keys', () => {
    for (const data of [
      { id, status: 'resolved', note: '   ' },
      { id, status: 'resolved', note: 'x'.repeat(201) },
      { id, status: 'open', note: 'x' },
      { id: 'nope', status: 'resolved', note: 'x' },
      { id, status: 'resolved', note: 'x', extra: 1 },
      null,
    ]) {
      assert.throws(() => parseResolveRequest(data), (error) => (error as { code?: string }).code === 'invalid-argument');
    }
  });

  it('takes an empty list request only', () => {
    assert.equal(parseListRequest(null), null);
    assert.equal(parseListRequest({}), null);
    assert.throws(() => parseListRequest({ a: 1 }));
  });
});
