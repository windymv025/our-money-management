// Tests of the pure promo code helpers (Story 18.6, AD-33).
import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { v7 as uuidv7 } from 'uuid';

import {
  CODE_ALPHABET,
  deviceHashOf,
  generateCode,
  hmacCode,
  isPastDay,
  isRedeemExpired,
  isWellFormedCode,
  normalizeCode,
  parseCreateBatchRequest,
  parseRedeemRequest,
  parseSetPromoDisabledRequest,
  rateLimitDecision,
  redeemByDeadline,
} from '../src/promo/codes.ts';

function code(error: unknown): string | undefined {
  return (error as { code?: string }).code;
}

const OK_CREATE = {
  prefix: 'TET',
  count: 2,
  duration: 'month_3',
  redeem_by: '2027-01-31',
  max_uses: 1,
  reason: 'Tet campaign',
};

describe('code format', () => {
  it('makes PREFIX-XXXX-XXXX-XXXX from the Crockford alphabet', () => {
    const made = generateCode('TET');
    assert.match(made, /^TET-[0-9A-HJKMNP-TV-Z]{4}-[0-9A-HJKMNP-TV-Z]{4}-[0-9A-HJKMNP-TV-Z]{4}$/);
    assert.equal(CODE_ALPHABET.length, 32);
  });

  it('maps each random byte with & 31', () => {
    const bytes = Uint8Array.from([0, 1, 31, 32, 33, 255, 10, 11, 12, 13, 14, 15]);
    assert.equal(generateCode('AB', () => bytes), 'AB-01Z0-1ZAB-CDEF');
  });

  it('has no duplicate in 10,000 codes', () => {
    const seen = new Set<string>();
    for (let i = 0; i < 10_000; i += 1) seen.add(generateCode('TET'));
    assert.equal(seen.size, 10_000);
  });

  it('normalizes and checks the shape', () => {
    const made = generateCode('TET');
    const messy = ` ${made.toLowerCase().replaceAll('-', ' ')} `;
    assert.equal(normalizeCode(messy), made.replaceAll('-', ''));
    assert.equal(isWellFormedCode(normalizeCode(made)), true);
    for (const bad of ['', 'TET', 'TET0000000000I1', 'T0000000000000', 'TET0000000000', 'TET00000000000000']) {
      assert.equal(isWellFormedCode(bad), false, bad);
    }
  });
});

describe('hashes', () => {
  it('are stable, 64 hex characters, and depend on the pepper', () => {
    const a = hmacCode('pepper', 'TET000000000000');
    assert.match(a, /^[0-9a-f]{64}$/);
    assert.equal(a, hmacCode('pepper', 'TET000000000000'));
    assert.notEqual(a, hmacCode('other', 'TET000000000000'));
    assert.notEqual(deviceHashOf('pepper', 'x'), hmacCode('pepper', 'x'));
  });
});

describe('redeem deadline', () => {
  it('ends with the Vietnam day', () => {
    const deadline = redeemByDeadline('2027-01-31');
    assert.equal(deadline.toISOString(), '2027-01-31T17:00:00.000Z');
    assert.equal(isRedeemExpired('2027-01-31', new Date('2027-01-31T16:59:59Z')), false);
    assert.equal(isRedeemExpired('2027-01-31', new Date('2027-01-31T17:00:00Z')), true);
  });

  it('tells a past Vietnam day', () => {
    const now = new Date('2026-12-16T18:00:00Z');
    assert.equal(isPastDay('2026-12-17', now), false);
    assert.equal(isPastDay('2026-12-16', now), true);
  });
});

describe('requests', () => {
  it('accepts a good batch request', () => {
    assert.deepEqual(parseCreateBatchRequest(OK_CREATE), {
      prefix: 'TET',
      count: 2,
      duration: 'month_3',
      redeemBy: '2027-01-31',
      maxUses: 1,
      reason: 'Tet campaign',
    });
  });

  it('refuses a bad batch request', () => {
    const bad: Record<string, unknown>[] = [
      { ...OK_CREATE, count: 0 },
      { ...OK_CREATE, count: 10_001 },
      { ...OK_CREATE, count: 1.5 },
      { ...OK_CREATE, prefix: 'T' },
      { ...OK_CREATE, prefix: 'ABCDEFGHI' },
      { ...OK_CREATE, prefix: 'tet' },
      { ...OK_CREATE, prefix: 'TE5' },
      { ...OK_CREATE, duration: 'month_2' },
      { ...OK_CREATE, duration: 'toString' },
      { ...OK_CREATE, redeem_by: '2027-02-30' },
      { ...OK_CREATE, redeem_by: 'soon' },
      { ...OK_CREATE, max_uses: 0 },
      { ...OK_CREATE, max_uses: 1001 },
      { ...OK_CREATE, reason: '' },
      { ...OK_CREATE, reason: 'x'.repeat(201) },
      { ...OK_CREATE, extra: 1 },
    ];
    for (const data of bad) {
      assert.throws(() => parseCreateBatchRequest(data), (error) => code(error) === 'invalid-argument');
    }
    assert.equal(parseCreateBatchRequest({ ...OK_CREATE, count: 10_000, max_uses: 1000 }).count, 10_000);
  });

  it('checks a redeem request', () => {
    const device = uuidv7();
    assert.deepEqual(parseRedeemRequest({ code: 'a', device_id: device, household_id: null }), {
      code: 'a',
      deviceId: device,
      householdId: null,
    });
    for (const data of [
      { code: 'x'.repeat(65), device_id: device, household_id: null },
      { code: 'a', device_id: 'nope', household_id: null },
      { code: 'a', device_id: device, household_id: 'nope' },
      { code: 3, device_id: device, household_id: null },
      { code: 'a', device_id: device },
    ]) {
      assert.throws(() => parseRedeemRequest(data), (error) => code(error) === 'invalid-argument');
    }
  });

  it('wants exactly one of batch and code to disable', () => {
    const batch = uuidv7();
    assert.equal(parseSetPromoDisabledRequest({ batch_id: batch, code: null, reason: 'r' }).batchId, batch);
    assert.equal(parseSetPromoDisabledRequest({ batch_id: null, code: 'TET-1', reason: 'r' }).code, 'TET-1');
    for (const data of [
      { batch_id: batch, code: 'TET-1', reason: 'r' },
      { batch_id: null, code: null, reason: 'r' },
      { batch_id: 'nope', code: null, reason: 'r' },
      { batch_id: batch, code: null, reason: '' },
    ]) {
      assert.throws(() => parseSetPromoDisabledRequest(data), (error) => code(error) === 'invalid-argument');
    }
  });
});

describe('rate limit', () => {
  const now = new Date('2026-12-16T10:00:00Z');
  const minutesAgo = (minutes: number): Date => new Date(now.getTime() - minutes * 60_000);

  it('allows 4 attempts an hour and stops at 5', () => {
    const four = [1, 2, 3, 4].map(minutesAgo);
    assert.equal(rateLimitDecision({ uidTimes: four, deviceTimes: [] }, now), false);
    assert.equal(rateLimitDecision({ uidTimes: [...four, minutesAgo(5)], deviceTimes: [] }, now), true);
  });

  it('forgets an attempt after an hour', () => {
    const times = [1, 2, 3, 4, 61].map(minutesAgo);
    assert.equal(rateLimitDecision({ uidTimes: times, deviceTimes: [] }, now), false);
  });

  it('limits a device to 10 a day', () => {
    const nine = Array.from({ length: 9 }, (_, i) => minutesAgo(i * 100));
    assert.equal(rateLimitDecision({ uidTimes: [], deviceTimes: nine }, now), false);
    assert.equal(rateLimitDecision({ uidTimes: [], deviceTimes: [...nine, minutesAgo(30)] }, now), true);
    assert.equal(rateLimitDecision({ uidTimes: [], deviceTimes: [...nine, minutesAgo(25 * 60)] }, now), false);
  });
});
