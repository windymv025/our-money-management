// Tests of the fraud flag Commands (Story 18.7, FR-71, AD-34) on the
// Firestore and Auth Emulators: the flags `redeemCode` raises (and that it
// never revokes, locks or blocks), `adminListFraudFlags`,
// `adminResolveFraudFlag` and `raisePlanMismatch`.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

process.env.PROMO_CODE_PEPPER = 'test-pepper-for-fraud-commands';

import assert from 'node:assert/strict';
import { before, describe, it } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';
import type { CallableRequest } from 'firebase-functions/https';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { AUDIT_LOG_COLLECTION } from '../src/command/audit_log.ts';
import { defineCommand } from '../src/command/define_command.ts';
import { adminListFraudFlags, type ListFraudFlagsResponse } from '../src/commands/admin_list_fraud_flags.ts';
import { adminResolveFraudFlag } from '../src/commands/admin_resolve_fraud_flag.ts';
import { raisePlanMismatch } from '../src/commands/fraud_flags.ts';
import { redeemCode } from '../src/commands/redeem_code.ts';
import { deviceHashOf, generateCode, hmacCode, normalizeCode } from '../src/promo/codes.ts';

const PEPPER = 'test-pepper-for-fraud-commands';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const list = testEnv.wrap(adminListFraudFlags);
const resolve = testEnv.wrap(adminResolveFraudFlag);
const redeem = testEnv.wrap(redeemCode);

const mismatch = testEnv.wrap(
  defineCommand<{ readonly declared: string }, { readonly raised: boolean }>({
    name: 'fraudPlanMismatchProbe',
    parse: (data) => ({ declared: String((data as { declared: unknown }).declared) }),
    async handler({ data, uid, db, writes }) {
      return { raised: await raisePlanMismatch(db, writes, uid, data.declared, 'free', new Date()) };
    },
  }),
);

const db = () => getFirestore();

function nowSeconds(): number {
  return Math.floor(Date.now() / 1000);
}

function adminRequest(uid: string, data: unknown, token: Record<string, unknown> = {}): CallableRequest {
  return {
    data,
    auth: { uid, token: { uid, admin: true, auth_time: nowSeconds(), ...token }, rawToken: 'test-token' },
    rawRequest: {},
    acceptsStreaming: false,
  } as unknown as CallableRequest;
}

function userRequest(uid: string, data: unknown, appCheck = true): CallableRequest {
  return {
    data,
    auth: { uid, token: { uid }, rawToken: 'test-token' },
    app: appCheck ? { appId: 'test-app', token: {} } : undefined,
    rawRequest: {},
    acceptsStreaming: false,
  } as unknown as CallableRequest;
}

function code(error: unknown): string | undefined {
  return (error as { code?: string }).code;
}

async function seedBatch(count: number): Promise<string[]> {
  const batchId = uuidv7();
  await db().collection('promo_batches').doc(batchId).set({
    prefix: 'TET',
    code_count: count,
    months: 1,
    redeem_by: '2099-01-01',
    max_uses: 1,
    redeemed: 0,
    created_by: 'admin',
    created_at: Timestamp.now(),
    disabled_at: null,
  });
  const codes: string[] = [];
  for (let i = 0; i < count; i += 1) {
    const raw = generateCode('TET');
    codes.push(raw);
    await db()
      .collection('promo_codes')
      .doc(hmacCode(PEPPER, normalizeCode(raw)))
      .set({ batch_id: batchId, uses: 0, max_uses: 1, disabled_at: null, created_at: Timestamp.now() });
  }
  return codes;
}

async function flagsOf(uid: string, kind?: string): Promise<{ id: string; data: Record<string, unknown> }[]> {
  const snapshot = await db().collection('fraud_flags').where('uid', '==', uid).get();
  return snapshot.docs
    .map((doc) => ({ id: doc.id, data: doc.data() }))
    .filter((flag) => kind === undefined || flag.data.kind === kind);
}

async function seedFlag(uid: string, kind = 'shared_device', createdAt = Timestamp.now()): Promise<string> {
  const id = uuidv7();
  await db()
    .collection('fraud_flags')
    .doc(id)
    .set({ kind, uid, evidence: { account_count: 3 }, status: 'open', created_at: createdAt });
  return id;
}

before(async () => {
  await requireFirestoreEmulator();
  if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
});

describe('redeemCode flags', () => {
  it('raises shared_device on the third account from one device, once, and takes no action', async () => {
    const device = uuidv7();
    const hash = deviceHashOf(PEPPER, device);
    const codes = await seedBatch(3);
    const users = [0, 1, 2].map(() => `user-${uuidv7()}`);
    for (const [i, uid] of users.entries()) {
      await redeem(userRequest(uid, { code: codes[i], device_id: device, household_id: null }));
    }
    assert.equal((await flagsOf(users[0] ?? '', 'shared_device')).length, 0);
    assert.equal((await flagsOf(users[1] ?? '', 'shared_device')).length, 0);
    const third = await flagsOf(users[2] ?? '', 'shared_device');
    assert.equal(third.length, 1);
    assert.equal(third[0]?.data.status, 'open');
    const evidence = third[0]?.data.evidence as Record<string, unknown>;
    assert.equal(evidence.account_count, 3);
    assert.equal(evidence.device_hash, hash);

    // Nothing was revoked, locked or blocked.
    const entitlements = await db().collection('entitlements').where('owner_uid', '==', users[2]).get();
    assert.equal(entitlements.size, 1);
    assert.equal(entitlements.docs[0]?.get('revoked_at'), null);
    assert.equal((await db().collection('admin_user_meta').doc(users[2] ?? '').get()).exists, false);
  });

  it('does not duplicate an open flag of the same kind and user', async () => {
    const device = uuidv7();
    const codes = await seedBatch(3);
    const first = `user-${uuidv7()}`;
    const second = `user-${uuidv7()}`;
    const third = `user-${uuidv7()}`;
    await redeem(userRequest(first, { code: codes[0], device_id: device, household_id: null }));
    await redeem(userRequest(second, { code: codes[1], device_id: device, household_id: null }));
    await seedFlag(third, 'shared_device');
    await redeem(userRequest(third, { code: codes[2], device_id: device, household_id: null }));
    assert.equal((await flagsOf(third, 'shared_device')).length, 1);
  });

  it('raises redeem_burst on the fifth attempt in ten minutes', async () => {
    const uid = `user-${uuidv7()}`;
    for (let i = 0; i < 4; i += 1) {
      await assert.rejects(redeem(userRequest(uid, { code: 'nothing', device_id: uuidv7(), household_id: null })));
    }
    assert.equal((await flagsOf(uid, 'redeem_burst')).length, 0);
    await assert.rejects(redeem(userRequest(uid, { code: 'nothing', device_id: uuidv7(), household_id: null })));
    const flags = await flagsOf(uid, 'redeem_burst');
    assert.equal(flags.length, 1);
    assert.equal((flags[0]?.data.evidence as Record<string, unknown>).count, 5);
  });

  it('raises app_check_failures on the third failure in 24 hours', async () => {
    const uid = `user-${uuidv7()}`;
    for (let i = 0; i < 3; i += 1) {
      await assert.rejects(
        redeem(userRequest(uid, { code: 'nothing', device_id: uuidv7(), household_id: null }, false)),
        (error) => code(error) === 'permission-denied',
      );
      assert.equal((await flagsOf(uid, 'app_check_failures')).length, i === 2 ? 1 : 0);
    }
  });
});

describe('raisePlanMismatch', () => {
  it('raises plan_mismatch once when the declared Plan differs, never when it matches', async () => {
    const uid = `user-${uuidv7()}`;
    assert.deepEqual(await mismatch(userRequest(uid, { declared: 'free' })), { raised: false });
    assert.equal((await flagsOf(uid)).length, 0);
    assert.deepEqual(await mismatch(userRequest(uid, { declared: 'premium' })), { raised: true });
    assert.deepEqual(await mismatch(userRequest(uid, { declared: 'premium' })), { raised: false });
    const flags = await flagsOf(uid, 'plan_mismatch');
    assert.equal(flags.length, 1);
    assert.deepEqual(flags[0]?.data.evidence, { declared_tier: 'premium', server_tier: 'free' });
  });
});

describe('adminListFraudFlags', () => {
  it('lists open flags newest first with the email and counts, and audits the view', async () => {
    const admin = `admin-${uuidv7()}`;
    const uid = `user-${uuidv7()}`;
    const email = `${uid}@example.com`;
    await getAuth().createUser({ uid, email });
    const old = await seedFlag(uid, 'redeem_burst', Timestamp.fromMillis(Date.now() - 60_000));
    const fresh = await seedFlag(uid, 'shared_device');
    const resolved = await seedFlag(uid, 'plan_mismatch');
    await db().collection('fraud_flags').doc(resolved).update({ status: 'resolved' });

    const result: ListFraudFlagsResponse = await list(adminRequest(admin, {}));
    const mine = result.flags.filter((flag) => flag.uid === uid);
    assert.deepEqual(
      mine.map((flag) => flag.id),
      [fresh, old],
    );
    assert.equal(mine[0]?.email, email);
    assert.equal(mine[0]?.kind, 'shared_device');
    assert.deepEqual(mine[0]?.counts, { account_count: 3 });

    const rows = await db().collection(AUDIT_LOG_COLLECTION).where('uid', '==', admin).get();
    assert.equal(rows.size, 1);
  });

  it('refuses a caller without the admin claim', async () => {
    await assert.rejects(
      list(adminRequest(`user-${uuidv7()}`, {}, { admin: undefined })),
      (error) => code(error) === 'permission-denied',
    );
  });
});

describe('adminResolveFraudFlag', () => {
  it('marks the flag resolved with the note, who and when, and audits it', async () => {
    const admin = `admin-${uuidv7()}`;
    const flag = await seedFlag(`user-${uuidv7()}`);
    await resolve(adminRequest(admin, { id: flag, status: 'resolved', note: 'Revoked the promo' }));
    const doc = await db().collection('fraud_flags').doc(flag).get();
    assert.equal(doc.get('status'), 'resolved');
    assert.equal(doc.get('resolved_by'), admin);
    assert.equal(doc.get('resolution_note'), 'Revoked the promo');
    assert.ok(doc.get('resolved_at') instanceof Timestamp);

    const rows = await db().collection(AUDIT_LOG_COLLECTION).where('uid', '==', admin).get();
    assert.equal(rows.size, 1);
    assert.equal(rows.docs[0]?.get('target'), flag);
    assert.equal(rows.docs[0]?.get('reason'), 'Revoked the promo');
  });

  it('can dismiss a flag', async () => {
    const flag = await seedFlag(`user-${uuidv7()}`);
    await resolve(adminRequest(`admin-${uuidv7()}`, { id: flag, status: 'dismissed', note: 'Family device' }));
    assert.equal((await db().collection('fraud_flags').doc(flag).get()).get('status'), 'dismissed');
  });

  it('refuses without the claim, an empty note, a stale sign-in, a missing or resolved flag', async () => {
    const admin = `admin-${uuidv7()}`;
    const flag = await seedFlag(`user-${uuidv7()}`);
    const data = { id: flag, status: 'resolved', note: 'ok' };
    await assert.rejects(resolve(adminRequest(admin, data, { admin: undefined })), (e) => code(e) === 'permission-denied');
    await assert.rejects(
      resolve(adminRequest(admin, { ...data, note: '  ' })),
      (e) => code(e) === 'invalid-argument',
    );
    await assert.rejects(
      resolve(adminRequest(admin, data, { auth_time: nowSeconds() - 16 * 60 })),
      (e) => code(e) === 'unauthenticated',
    );
    await assert.rejects(resolve(adminRequest(admin, { ...data, id: uuidv7() })), (e) => code(e) === 'not-found');
    assert.equal((await db().collection('fraud_flags').doc(flag).get()).get('status'), 'open');

    await resolve(adminRequest(admin, data));
    await assert.rejects(resolve(adminRequest(admin, data)), (e) => code(e) === 'failed-precondition');
  });
});
