// Tests of the nightly job `aggregateAdminStats` (Story 18.4, AD-34) on the
// Firestore Emulator. The clock is a year in the future so that only the users
// seeded here fall in the `last_active_on` ranges.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { before, describe, it } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp, type Firestore } from 'firebase-admin/firestore';
import { v7 as uuidv7 } from 'uuid';

import { aggregateAdminStatsFor } from '../src/commands/aggregate_admin_stats.ts';

// 01:00 on 2031-03-11 in Vietnam is 18:00 UTC on 2031-03-10; the job reports 2031-03-10.
const NOW = new Date('2031-03-10T18:00:00Z');
const DAY = '2031-03-10';
const signups = () => Promise.resolve(4);

async function seedUser(
  db: Firestore,
  uid: string,
  lastActiveOn: string | null,
  months: Record<string, { days: number[]; recorded_days?: number[]; platforms: string[] }>,
  extra: Record<string, unknown> = {},
): Promise<void> {
  await db
    .collection('users')
    .doc(uid)
    .set({ ...(lastActiveOn === null ? {} : { last_active_on: lastActiveOn }), ...extra });
  for (const [month, data] of Object.entries(months)) {
    await db.collection('users').doc(uid).collection('activity').doc(month).set(data);
  }
}

describe('aggregateAdminStats', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
    // The Emulator keeps earlier runs: clear the users of the year the clock is in.
    const db = getFirestore();
    const old = await db
      .collection('users')
      .where('last_active_on', '>=', '2031-01-01')
      .where('last_active_on', '<=', '2031-12-31')
      .get();
    for (const doc of old.docs) await db.recursiveDelete(doc.ref);
  });

  it('writes the day of yesterday from 20 seeded users, in the right buckets', async () => {
    const db = getFirestore();
    const prefix = uuidv7();
    const uid = (n: number) => `${prefix}-${n}`;
    // 1: today-1 recorder on android; 2: seven days, web; 3: eight days, ios and android;
    // 4: 21 days; 5: only 2031-03-04 (6 days before the day: counts for the week).
    await seedUser(db, uid(1), DAY, { '2031-03': { days: [10], recorded_days: [10], platforms: ['android'] } });
    await seedUser(db, uid(2), DAY, { '2031-03': { days: [4, 5, 6, 7, 8, 9, 10], platforms: ['web'] } });
    await seedUser(db, uid(3), DAY, {
      '2031-03': { days: [1, 2, 3, 4, 5, 6, 7, 10], recorded_days: [1, 2], platforms: ['ios', 'android'] },
    });
    await seedUser(db, uid(4), DAY, {
      '2031-02': { days: [20, 21, 22, 23, 24, 25, 26, 27, 28], platforms: ['web'] },
      '2031-03': { days: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12], recorded_days: [10], platforms: ['web'] },
    });
    await seedUser(db, uid(5), '2031-03-04', { '2031-03': { days: [4], platforms: ['android'] } });
    // 6: active 20 days ago only: in the month count, not the week; 7: 40 days ago: nowhere.
    await seedUser(db, uid(6), '2031-02-18', { '2031-02': { days: [18], platforms: ['web'] } });
    await seedUser(db, uid(7), '2031-01-29', { '2031-01': { days: [29], platforms: ['web'] } });
    // Eight more users active on the day, with one day each.
    for (let n = 8; n <= 20; n++) {
      await seedUser(db, uid(n), n <= 15 ? DAY : '2031-03-09', { '2031-03': { days: [n <= 15 ? 10 : 9], platforms: ['android'] } });
    }
    // A deleted account never counts as a user.
    await seedUser(db, uid(21), null, {}, { deleted_at: Timestamp.fromMillis(1) });

    const result = await aggregateAdminStatsFor(db, NOW, signups);

    assert.equal(result.day, DAY);
    assert.equal(result.signups, 4);
    assert.ok(result.users_total >= 20);
    assert.equal(result.dau, 4 + 8); // users 1-4 and 8-15
    assert.equal(result.wau, 12 + 1 + 5); // + user 5 (03-04) and 16-20 (03-09)
    assert.equal(result.mau, 18 + 1); // + user 6 (02-18, 20 days ago); user 7 is 40 days ago
    assert.equal(result.stickiness, Math.round((result.dau / result.mau) * 10000) / 10000);
    assert.equal(result.recorders_dau, 2); // users 1 and 4 recorded on 03-10
    // Active days in the window 2031-02-09 .. 2031-03-10:
    //   u1: 1, u2: 7, u3: 8, u4: 9 (Feb 20-28) + 10 (Mar 1-10 only: 11 and 12 are future) = 19,
    //   u5: 1, u6: 1, u8-u15: 1 each (8), u16-u20: 1 each (5).
    const frequency = result.frequency_buckets;
    assert.equal(frequency.d1, 1 + 1 + 1 + 8 + 5); // u1, u5, u6, u8-15, u16-20 = 16
    assert.equal(frequency.d2_7, 1); // u2
    assert.equal(frequency.d8_20, 2); // u3, u4
    assert.equal(frequency.d21_plus, 0);
    const recording = result.recording_buckets;
    assert.equal(recording.d1, 2); // u1, u4
    assert.equal(recording.d2_7, 1); // u3
    assert.equal((recording.d8_20 ?? 0) + (recording.d21_plus ?? 0), 0);
    assert.equal(result.platforms.ios, 1);
    assert.equal(result.platforms.web, 3); // u2, u4 (both months count once), u6
  });

  it('stores the same numbers when it runs again, plus admin_user_meta for active people', async () => {
    const db = getFirestore();
    const first = await aggregateAdminStatsFor(db, NOW, signups);
    const second = await aggregateAdminStatsFor(db, NOW, signups);
    assert.deepEqual(second, first);

    const stored = await db.collection('admin_stats_daily').doc(DAY).get();
    assert.equal(stored.get('dau'), first.dau);
    assert.deepEqual(stored.get('frequency_buckets'), first.frequency_buckets);
    assert.deepEqual(stored.get('premium_by_source') !== undefined, true);
    assert.ok(stored.get('server_updated_at') instanceof Timestamp);

    const meta = await db
      .collection('admin_user_meta')
      .where('last_active_on', '==', DAY)
      .where('active_days_30', '==', 8)
      .get();
    assert.ok(meta.size >= 1);
    const doc = meta.docs[0];
    assert.equal(doc?.get('recorded_days_30'), 2);
    assert.deepEqual(doc?.get('platforms'), ['android', 'ios']);
    // Only counts and the platform names: no other field.
    assert.deepEqual(Object.keys(doc?.data() ?? {}).sort(), [
      'active_days_30',
      'last_active_on',
      'platforms',
      'recorded_days_30',
      'server_updated_at',
    ]);
  });

  it('counts premium sources in force by kind', async () => {
    const db = getFirestore();
    const before = await aggregateAdminStatsFor(db, NOW, signups);
    const hour = 3_600_000;
    const source = (kind: string, fields: Record<string, unknown>) =>
      db
        .collection('entitlements')
        .doc(uuidv7())
        .set({
          source: kind,
          applied_hid: uuidv7(),
          starts_at: Timestamp.fromMillis(NOW.getTime() - 24 * hour),
          expires_at: null,
          revoked_at: null,
          ...fields,
        });
    await source('promo', {});
    await source('promo', { revoked_at: Timestamp.fromMillis(NOW.getTime() - hour) });
    await source('grant', { applied_hid: null });
    const after = await aggregateAdminStatsFor(db, NOW, signups);
    assert.equal(after.premium_by_source.promo, before.premium_by_source.promo + 1);
    assert.equal(after.premium_by_source.grant, before.premium_by_source.grant);
  });

  it('deletes activity documents older than 13 months and keeps the rest', async () => {
    const db = getFirestore();
    const uid = `${uuidv7()}-old`;
    await seedUser(db, uid, '2031-03-10', {
      '2029-12': { days: [1], platforms: ['web'] }, // 15 months before 2031-03
      '2030-01': { days: [1], platforms: ['web'] }, // 14 months
      '2030-02': { days: [1], platforms: ['web'] }, // 13 months: kept
      '2031-03': { days: [10], platforms: ['web'] },
    });
    await aggregateAdminStatsFor(db, NOW, signups);
    const left = (await db.collection('users').doc(uid).collection('activity').get()).docs.map((doc) => doc.id).sort();
    assert.deepEqual(left, ['2030-02', '2031-03']);
  });
});
