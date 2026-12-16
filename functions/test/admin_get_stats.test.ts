// Tests of the admin Command `adminGetStats` (Story 18.4, AD-34) on the
// Firestore Emulator: only an admin gets the days, a range over 90 days is cut,
// and the call leaves an audit row.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { before, describe, it } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, type DocumentData } from 'firebase-admin/firestore';
import type { CallableRequest } from 'firebase-functions/https';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { AUDIT_LOG_COLLECTION } from '../src/command/audit_log.ts';
import {
  adminGetStats,
  MAX_STATS_DAYS,
  parseAdminGetStatsRequest,
  type AdminGetStatsResponse,
} from '../src/commands/admin_get_stats.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const call = testEnv.wrap(adminGetStats);

function request(uid: string, token: Record<string, unknown>, data: unknown): CallableRequest {
  return {
    data,
    auth: { uid, token: { uid, ...token }, rawToken: 'test-token' },
    rawRequest: {},
    acceptsStreaming: false,
  } as unknown as CallableRequest;
}

async function auditRowsOf(uid: string): Promise<DocumentData[]> {
  const snapshot = await getFirestore().collection(AUDIT_LOG_COLLECTION).where('uid', '==', uid).get();
  return snapshot.docs.map((doc) => doc.data());
}

function dayOf(base: string, index: number): string {
  const date = new Date(Date.UTC(Number(base), 0, 1 + index));
  return date.toISOString().slice(0, 10);
}

describe('parseAdminGetStatsRequest', () => {
  it('cuts a range over 90 days to the last 90', () => {
    const cut = parseAdminGetStatsRequest({ from: '2026-01-01', to: '2026-12-16' });
    assert.deepEqual(cut, { from: '2026-09-18', to: '2026-12-16' });
    assert.deepEqual(parseAdminGetStatsRequest({ from: '2026-09-18', to: '2026-12-16' }), cut);
    assert.deepEqual(parseAdminGetStatsRequest({ from: '2026-09-19', to: '2026-12-16' }), {
      from: '2026-09-19',
      to: '2026-12-16',
    });
  });

  it('refuses a wrong shape, a fake day and a backwards range', () => {
    for (const data of [
      null,
      {},
      { from: '2026-12-01' },
      { from: '2026-12-01', to: '2026-12-16', extra: 1 },
      { from: '2026-13-01', to: '2026-12-16' },
      { from: '2026-02-30', to: '2026-12-16' },
      { from: '2026-12-17', to: '2026-12-16' },
      { from: 20261201, to: '2026-12-16' },
    ]) {
      assert.throws(
        () => parseAdminGetStatsRequest(data),
        (error: { code?: string }) => error.code === 'invalid-argument',
      );
    }
  });
});

describe('adminGetStats', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
  });

  it('refuses a caller without the claim and writes a failed audit row', async () => {
    const uid = `user-${uuidv7()}`;
    await assert.rejects(
      call(request(uid, {}, { from: '2040-01-01', to: '2040-01-02' })),
      (error: { code?: string }) => error.code === 'permission-denied',
    );
    const [row] = await auditRowsOf(uid);
    assert.equal(row?.result, 'failed');
  });

  it('returns the days of the range, oldest first, without server fields, and audits the call', async () => {
    const db = getFirestore();
    for (const [day, dau] of [
      ['2040-01-02', 2],
      ['2040-01-01', 1],
      ['2040-01-04', 4],
      ['2040-01-03', 3],
    ] as const) {
      await db.collection('admin_stats_daily').doc(day).set({ day, dau, server_updated_at: new Date() });
    }
    const uid = `admin-${uuidv7()}`;
    const result: AdminGetStatsResponse = await call(
      request(uid, { admin: true }, { from: '2040-01-02', to: '2040-01-03' }),
    );
    assert.deepEqual(
      result.days.map((day): [unknown, unknown] => [day.day, day.dau]),
      [
        ['2040-01-02', 2],
        ['2040-01-03', 3],
      ],
    );
    assert.equal('server_updated_at' in (result.days[0] ?? {}), false);
    const [row] = await auditRowsOf(uid);
    assert.equal(row?.result, 'succeeded');
    assert.equal(row?.action, 'adminGetStats');
    assert.equal(row?.target, 'admin_stats_daily');
  });

  it('cuts a range of more than 90 days to the last 90', async () => {
    const db = getFirestore();
    const batch = db.batch();
    for (let index = 0; index < 100; index++) {
      const day = dayOf('2041', index);
      batch.set(db.collection('admin_stats_daily').doc(day), { day, dau: index });
    }
    await batch.commit();
    const result: AdminGetStatsResponse = await call(
      request(`admin-${uuidv7()}`, { admin: true }, { from: '2041-01-01', to: dayOf('2041', 99) }),
    );
    assert.equal(result.days.length, MAX_STATS_DAYS);
    assert.equal(result.days[0]?.day, dayOf('2041', 10));
    assert.equal(result.days.at(-1)?.day, dayOf('2041', 99));
    assert.equal(result.from, dayOf('2041', 10));
  });

  it('returns an empty list when there are no stats yet', async () => {
    const result: AdminGetStatsResponse = await call(
      request(`admin-${uuidv7()}`, { admin: true }, { from: '2050-01-01', to: '2050-01-10' }),
    );
    assert.deepEqual(result.days, []);
  });
});
