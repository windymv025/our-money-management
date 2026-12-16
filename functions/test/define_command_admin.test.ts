// Tests of `requireAdmin` and `requireRecentAuthMinutes` of `defineCommand`
// (Story 18.3, AD-34) through the first admin Command, `adminGetSession`, on
// the Firestore Emulator.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { before, describe, it } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, type DocumentData } from 'firebase-admin/firestore';
import type { CallableRequest } from 'firebase-functions/https';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { AUDIT_LOG_COLLECTION, auditLogDocument } from '../src/command/audit_log.ts';
import { defineCommand } from '../src/command/define_command.ts';
import { adminGetSession } from '../src/commands/admin_get_session.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callSession = testEnv.wrap(adminGetSession);

const reauthProbe = defineCommand({
  name: 'reauthProbe',
  requireAdmin: true,
  requireRecentAuthMinutes: 15,
  parse: () => null,
  handler: () => Promise.resolve({ ok: true }),
});
const callReauthProbe = testEnv.wrap(reauthProbe);

function request(uid: string, token: Record<string, unknown>): CallableRequest {
  return {
    data: null,
    auth: { uid, token: { uid, ...token }, rawToken: 'test-token' },
    rawRequest: {},
    acceptsStreaming: false,
  } as unknown as CallableRequest;
}

async function auditRowsOf(uid: string): Promise<DocumentData[]> {
  const snapshot = await getFirestore().collection(AUDIT_LOG_COLLECTION).where('uid', '==', uid).get();
  return snapshot.docs.map((doc) => doc.data());
}

function minutesAgo(minutes: number): number {
  return Math.floor(Date.now() / 1000) - minutes * 60;
}

describe('requireAdmin', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
  });

  it('runs for admin === true and writes the admin audit row', async () => {
    const uid = `admin-${uuidv7()}`;
    const result = await callSession(request(uid, { admin: true }));
    assert.deepEqual(result, { admin: true });
    const [row] = await auditRowsOf(uid);
    assert.equal(row?.result, 'succeeded');
    assert.equal(row?.actor_uid, uid);
    assert.equal(row?.action, 'adminGetSession');
    assert.equal(row?.target, uid);
    assert.equal(row?.reason, 'session');
  });

  for (const [label, token] of [
    ['no claim', {}],
    ['admin: "true" (string)', { admin: 'true' }],
    ['admin: false', { admin: false }],
  ] as const) {
    it(`refuses ${label} with permission-denied and a failed audit row`, async () => {
      const uid = `user-${uuidv7()}`;
      await assert.rejects(
        callSession(request(uid, token)),
        (error: { code?: string }) => error.code === 'permission-denied',
      );
      const [row] = await auditRowsOf(uid);
      assert.equal(row?.result, 'failed');
      assert.equal(row?.failure_code, 'permission-denied');
    });
  }

  it('refuses a caller that is not signed in', async () => {
    const unauthenticated = { data: null, rawRequest: {}, acceptsStreaming: false } as unknown as CallableRequest;
    await assert.rejects(
      callSession(unauthenticated),
      (error: { code?: string }) => error.code === 'unauthenticated',
    );
  });
});

describe('requireRecentAuthMinutes', () => {
  it('runs when auth_time is 14 minutes old', async () => {
    const uid = `admin-${uuidv7()}`;
    const result = await callReauthProbe(request(uid, { admin: true, auth_time: minutesAgo(14) }));
    assert.deepEqual(result, { ok: true });
  });

  it('refuses 16 minutes with unauthenticated and reason reauth', async () => {
    const uid = `admin-${uuidv7()}`;
    await assert.rejects(
      callReauthProbe(request(uid, { admin: true, auth_time: minutesAgo(16) })),
      (error: { code?: string; details?: { reason?: string } }) =>
        error.code === 'unauthenticated' && error.details?.reason === 'reauth',
    );
    const [row] = await auditRowsOf(uid);
    assert.equal(row?.result, 'failed');
    assert.equal(row?.failure_code, 'unauthenticated');
  });

  it('refuses a token with no auth_time', async () => {
    await assert.rejects(
      callReauthProbe(request(`admin-${uuidv7()}`, { admin: true })),
      (error: { code?: string }) => error.code === 'unauthenticated',
    );
  });
});

describe('admin audit row', () => {
  it('refuses a free-text target and a reason over 200 characters', () => {
    const base = { command: 'x', uid: 'u1', targetIds: [], result: 'succeeded' } as const;
    assert.throws(() => auditLogDocument({ ...base, admin: { target: 'a name with spaces' } }));
    assert.throws(() => auditLogDocument({ ...base, admin: { reason: 'x'.repeat(201) } }));
    assert.doesNotThrow(() => auditLogDocument({ ...base, admin: { target: 'u2', reason: 'x'.repeat(200) } }));
  });
});
