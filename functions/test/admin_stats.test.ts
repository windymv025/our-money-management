// Tests of the pure admin stats math (Story 18.4, AD-34): Vietnam days,
// buckets, stickiness and the per-user counts. No clock, no I/O.
import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import {
  addDays,
  bucketOf,
  daysBetween,
  monthsOfWindow,
  oldestKeptMonth,
  premiumBySource,
  stickiness,
  summarizeActivity,
  userWindowStats,
  vietnamDay,
  type SourceRow,
  type UserActivity,
} from '../src/admin/stats.ts';

describe('vietnamDay', () => {
  it('moves to the next day at 17:00 UTC (00:00 in Vietnam)', () => {
    assert.equal(vietnamDay(new Date('2026-12-15T16:59:59Z')), '2026-12-15');
    assert.equal(vietnamDay(new Date('2026-12-15T17:00:00Z')), '2026-12-16');
  });

  it('crosses a month and a year', () => {
    assert.equal(vietnamDay(new Date('2026-12-31T17:00:00Z')), '2027-01-01');
    assert.equal(vietnamDay(new Date('2026-02-28T20:00:00Z')), '2026-03-01');
  });
});

describe('day arithmetic', () => {
  it('adds and subtracts across months, years and leap days', () => {
    assert.equal(addDays('2026-12-16', -29), '2026-11-17');
    assert.equal(addDays('2026-01-01', -1), '2025-12-31');
    assert.equal(addDays('2028-03-01', -1), '2028-02-29');
    assert.equal(addDays('2026-12-31', 1), '2027-01-01');
    assert.equal(daysBetween('2026-11-17', '2026-12-16'), 29);
    assert.equal(daysBetween('2026-12-16', '2026-12-10'), -6);
  });

  it('names the months a 30-day window touches', () => {
    assert.deepEqual(monthsOfWindow('2026-12-16'), ['2026-11', '2026-12']);
    assert.deepEqual(monthsOfWindow('2026-12-30'), ['2026-12']);
    assert.deepEqual(monthsOfWindow('2027-01-05'), ['2026-12', '2027-01']);
  });
});

describe('bucketOf', () => {
  it('puts the edges in the right bucket and zero in none', () => {
    assert.equal(bucketOf(0), null);
    assert.equal(bucketOf(1), 'd1');
    assert.equal(bucketOf(2), 'd2_7');
    assert.equal(bucketOf(7), 'd2_7');
    assert.equal(bucketOf(8), 'd8_20');
    assert.equal(bucketOf(20), 'd8_20');
    assert.equal(bucketOf(21), 'd21_plus');
    assert.equal(bucketOf(30), 'd21_plus');
  });
});

describe('stickiness', () => {
  it('is dau over mau, and 0 without active users', () => {
    assert.equal(stickiness(5, 20), 0.25);
    assert.equal(stickiness(1, 3), 0.3333);
    assert.equal(stickiness(0, 0), 0);
  });
});

function user(uid: string, months: UserActivity['months'], lastActiveOn: string | null = null): UserActivity {
  return { uid, lastActiveOn, months };
}

describe('userWindowStats', () => {
  it('counts days of two months inside the window only', () => {
    // Window of 2026-12-16: 2026-11-17 .. 2026-12-16.
    const stats = userWindowStats(
      user('a', {
        '2026-11': { days: [16, 17, 30], recordedDays: [16, 30], platforms: ['android'] },
        '2026-12': { days: [1, 16, 17], recordedDays: [16], platforms: ['web'] },
      }),
      '2026-12-16',
    );
    assert.equal(stats.activeDays, 4); // 11-17, 11-30, 12-01, 12-16 (11-16 and 12-17 are outside)
    assert.equal(stats.recordedDays, 2); // 11-30, 12-16
    assert.equal(stats.recordedOnDay, true);
    assert.deepEqual(stats.platforms, ['android', 'web']);
  });

  it('ignores numbers outside 1-31, unknown platforms and a month with no day in the window', () => {
    const stats = userWindowStats(
      user('a', {
        '2026-12': { days: [0, 32, 1.5, 16], recordedDays: [], platforms: ['android', 'symbian'] },
        '2026-10': { days: [5], recordedDays: [5], platforms: ['ios'] },
      }),
      '2026-12-16',
    );
    assert.equal(stats.activeDays, 1);
    assert.equal(stats.recordedDays, 0);
    assert.deepEqual(stats.platforms, ['android']);
  });
});

describe('summarizeActivity', () => {
  const day = '2026-12-16';

  function withDays(count: number, recorded: number): UserActivity {
    const days = Array.from({ length: count }, (_, index) => index + 1);
    return user(`u${count}-${recorded}`, {
      '2026-12': {
        days,
        recordedDays: Array.from({ length: recorded }, (_, index) => index + 1),
        platforms: ['android'],
      },
    });
  }

  it('puts users in buckets by active days and recorded days, and leaves the inactive out', () => {
    const inactive = user('inactive', {});
    const old = user('old', { '2026-09': { days: [1, 2], recordedDays: [], platforms: ['ios'] } });
    const summary = summarizeActivity(
      [withDays(1, 0), withDays(2, 1), withDays(7, 0), withDays(8, 2), withDays(15, 8), inactive, old],
      day,
    );
    assert.deepEqual(summary.frequencyBuckets, { d1: 1, d2_7: 2, d8_20: 2, d21_plus: 0 });
    assert.deepEqual(summary.recordingBuckets, { d1: 1, d2_7: 1, d8_20: 1, d21_plus: 0 });
    assert.equal(summary.activeUsers.length, 5);
    assert.deepEqual(summary.platforms, { android: 5, web: 0, ios: 0 });
  });

  it('counts the users who recorded on the day', () => {
    const recorder = user('r', { '2026-12': { days: [16], recordedDays: [16], platforms: ['web'] } });
    const viewer = user('v', { '2026-12': { days: [16], recordedDays: [], platforms: ['web'] } });
    const earlier = user('e', { '2026-12': { days: [15], recordedDays: [15], platforms: ['web'] } });
    const summary = summarizeActivity([recorder, viewer, earlier], day);
    assert.equal(summary.recordersDau, 1);
    assert.deepEqual(summary.platforms, { android: 0, web: 3, ios: 0 });
  });

  it('gives the same result for the same input', () => {
    const users = [withDays(3, 1), withDays(21, 9)];
    assert.deepEqual(summarizeActivity(users, day), summarizeActivity(users, day));
  });
});

describe('premiumBySource', () => {
  const now = new Date('2026-12-16T00:00:00Z');
  const row = (overrides: Partial<SourceRow>): SourceRow => ({
    source: 'grant',
    applied: true,
    startsAt: null,
    expiresAt: null,
    revokedAt: null,
    ...overrides,
  });

  it('counts only the sources in force and applied', () => {
    const counts = premiumBySource(
      [
        row({ source: 'store', expiresAt: new Date('2027-01-01T00:00:00Z') }),
        row({ source: 'grant' }),
        row({ source: 'promo', expiresAt: new Date('2026-12-16T00:00:00Z') }), // ends now: over
        row({ source: 'promo', startsAt: new Date('2026-12-17T00:00:00Z') }), // not started
        row({ source: 'grant', revokedAt: new Date('2026-12-01T00:00:00Z') }),
        row({ source: 'store', applied: false }),
        row({ source: 'promo' }),
      ],
      now,
    );
    assert.deepEqual(counts, { store: 1, grant: 1, promo: 1 });
  });
});

describe('oldestKeptMonth', () => {
  it('goes back 13 months across a year', () => {
    assert.equal(oldestKeptMonth('2026-12-15', 13), '2025-11');
    assert.equal(oldestKeptMonth('2026-01-31', 13), '2024-12');
  });
});
