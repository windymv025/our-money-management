// Tests of the promo code Commands (Story 18.6, AD-33, AD-34) on the
// Firestore and Auth Emulators: `adminCreatePromoBatch`,
// `adminListPromoBatches`, `adminSetPromoDisabled` and `redeemCode`.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

process.env.PROMO_CODE_PEPPER = 'test-pepper-for-promo-commands';

import assert from 'node:assert/strict';
import { before, describe, it } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp, type DocumentData } from 'firebase-admin/firestore';
import type { CallableRequest } from 'firebase-functions/https';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { AUDIT_LOG_COLLECTION } from '../src/command/audit_log.ts';
import { adminCreatePromoBatch, type CreatePromoBatchResponse } from '../src/commands/admin_create_promo_batch.ts';
import { adminListPromoBatches, type ListPromoBatchesResponse } from '../src/commands/admin_list_promo_batches.ts';
import { adminSetPromoDisabled } from '../src/commands/admin_set_promo_disabled.ts';
import { redeemCode, type RedeemCodeResponse } from '../src/commands/redeem_code.ts';
import { deviceHashOf, generateCode, hmacCode, normalizeCode } from '../src/promo/codes.ts';
import { seedHousehold } from './support/members.ts';

const PEPPER = 'test-pepper-for-promo-commands';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const create = testEnv.wrap(adminCreatePromoBatch);
const list = testEnv.wrap(adminListPromoBatches);
const setDisabled = testEnv.wrap(adminSetPromoDisabled);
const redeem = testEnv.wrap(redeemCode);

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

/** A redeem call; [appCheck] false leaves out the App Check data. */
function redeemRequest(uid: string, data: unknown, appCheck = true): CallableRequest {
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

function kindOf(error: unknown): string | undefined {
  return (error as { details?: { kind?: string } }).details?.kind;
}

function redeemData(rawCode: string, householdId: string | null = null, deviceId = uuidv7()) {
  return { code: rawCode, device_id: deviceId, household_id: householdId };
}

const db = () => getFirestore();

/** Seeds a batch and its codes directly; returns the batch ID and raw codes. */
async function seedBatch(
  options: {
    count?: number;
    maxUses?: number;
    months?: number;
    redeemBy?: string;
    batchDisabled?: boolean;
    codeDisabled?: boolean;
  } = {},
): Promise<{ batchId: string; codes: string[] }> {
  const batchId = uuidv7();
  const count = options.count ?? 1;
  await db()
    .collection('promo_batches')
    .doc(batchId)
    .set({
      prefix: 'TET',
      code_count: count,
      months: options.months ?? 3,
      redeem_by: options.redeemBy ?? '2099-01-01',
      max_uses: options.maxUses ?? 1,
      redeemed: 0,
      created_by: 'admin',
      created_at: Timestamp.now(),
      disabled_at: options.batchDisabled === true ? Timestamp.now() : null,
    });
  const codes: string[] = [];
  for (let i = 0; i < count; i += 1) {
    const raw = generateCode('TET');
    codes.push(raw);
    await db()
      .collection('promo_codes')
      .doc(hmacCode(PEPPER, normalizeCode(raw)))
      .set({
        batch_id: batchId,
        uses: 0,
        max_uses: options.maxUses ?? 1,
        disabled_at: options.codeDisabled === true ? Timestamp.now() : null,
        created_at: Timestamp.now(),
      });
  }
  return { batchId, codes };
}

async function attemptsOf(uid: string): Promise<DocumentData[]> {
  const snapshot = await db().collection('promo_attempts').where('uid', '==', uid).get();
  return snapshot.docs.map((doc) => doc.data());
}

async function auditRowsOf(uid: string): Promise<DocumentData[]> {
  const snapshot = await db().collection(AUDIT_LOG_COLLECTION).where('uid', '==', uid).get();
  return snapshot.docs.map((doc) => doc.data());
}

const OK_CREATE = {
  prefix: 'TET',
  count: 2,
  duration: 'month_3',
  redeem_by: '2099-01-31',
  max_uses: 1,
  reason: 'Tet campaign',
};

before(async () => {
  await requireFirestoreEmulator();
  if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
});

describe('adminCreatePromoBatch', () => {
  it('creates the batch and the hashed codes, returns the raw codes once, audits without them', async () => {
    const admin = `admin-${uuidv7()}`;
    const result: CreatePromoBatchResponse = await create(adminRequest(admin, OK_CREATE));
    assert.equal(result.codes.length, 2);
    assert.equal(new Set(result.codes).size, 2);
    for (const raw of result.codes) assert.match(raw, /^TET-[0-9A-Z]{4}-[0-9A-Z]{4}-[0-9A-Z]{4}$/);

    const batch = await db().collection('promo_batches').doc(result.batch_id).get();
    assert.equal(batch.get('prefix'), 'TET');
    assert.equal(batch.get('code_count'), 2);
    assert.equal(batch.get('months'), 3);
    assert.equal(batch.get('redeem_by'), '2099-01-31');
    assert.equal(batch.get('max_uses'), 1);
    assert.equal(batch.get('redeemed'), 0);
    assert.equal(batch.get('created_by'), admin);
    assert.equal(batch.get('disabled_at'), null);

    for (const raw of result.codes) {
      const doc = await db()
        .collection('promo_codes')
        .doc(hmacCode(PEPPER, normalizeCode(raw)))
        .get();
      assert.equal(doc.get('batch_id'), result.batch_id);
      assert.equal(doc.get('uses'), 0);
      assert.equal(doc.get('max_uses'), 1);
      assert.ok(doc.get('server_updated_at') instanceof Timestamp);
    }

    const rows = await auditRowsOf(admin);
    assert.equal(rows.length, 1);
    assert.equal(rows[0]?.target, result.batch_id);
    assert.equal(rows[0]?.reason, 'Tet campaign');
    const text = JSON.stringify(rows);
    for (const raw of result.codes) {
      assert.equal(text.includes(raw), false);
      assert.equal(text.includes(normalizeCode(raw)), false);
    }
  });

  it('writes nothing and refuses a wrong request', async () => {
    const admin = `admin-${uuidv7()}`;
    const before = (await db().collection('promo_batches').get()).size;
    await assert.rejects(
      create(adminRequest(admin, OK_CREATE, { admin: undefined })),
      (error) => code(error) === 'permission-denied',
    );
    for (const data of [
      { ...OK_CREATE, count: 0 },
      { ...OK_CREATE, count: 10_001 },
      { ...OK_CREATE, prefix: 'T' },
      { ...OK_CREATE, duration: 'month_2' },
      { ...OK_CREATE, redeem_by: '2020-01-01' },
      { ...OK_CREATE, max_uses: 1001 },
      { ...OK_CREATE, reason: '' },
    ]) {
      await assert.rejects(create(adminRequest(admin, data)), (error) => code(error) === 'invalid-argument');
    }
    await assert.rejects(
      create(adminRequest(admin, OK_CREATE, { auth_time: nowSeconds() - 16 * 60 })),
      (error: { code?: string; details?: { reason?: string } }) =>
        error.code === 'unauthenticated' && error.details?.reason === 'reauth',
    );
    assert.equal((await db().collection('promo_batches').get()).size, before);
  });
});

describe('adminListPromoBatches', () => {
  it('lists batches with the redeemed count and the redemptions of one batch with emails', async () => {
    const { batchId } = await seedBatch({ count: 1 });
    await db().collection('promo_batches').doc(batchId).update({ redeemed: 1 });
    const uid = `user-${uuidv7()}`;
    const email = `${uid}@example.test`;
    await getAuth().createUser({ uid, email });
    await db().collection('promo_redemptions').doc(uuidv7()).set({
      uid,
      batch_id: batchId,
      code_hmac: 'x',
      device_hash: 'y',
      redeemed_at: Timestamp.now(),
      entitlement_id: uuidv7(),
    });

    const admin = `admin-${uuidv7()}`;
    const all: ListPromoBatchesResponse = await list(adminRequest(admin, { batch_id: null }));
    assert.ok(all.batches.length <= 50);
    assert.deepEqual(all.redemptions, []);
    const row = all.batches.find((batch) => batch.id === batchId);
    assert.equal(row?.redeemed, 1);
    assert.equal(JSON.stringify(all).includes('"code"'), false);

    const one: ListPromoBatchesResponse = await list(adminRequest(admin, { batch_id: batchId }));
    assert.deepEqual(one.redemptions.map((r) => r.email), [email]);

    await assert.rejects(
      list(adminRequest(admin, { batch_id: uuidv7() })),
      (error) => code(error) === 'not-found',
    );
    await assert.rejects(
      list(adminRequest(admin, { batch_id: null }, { admin: undefined })),
      (error) => code(error) === 'permission-denied',
    );
  });
});

describe('adminSetPromoDisabled', () => {
  it('disables a batch and a code, keeps an already disabled one, and refuses wrong requests', async () => {
    const admin = `admin-${uuidv7()}`;
    const { batchId, codes } = await seedBatch({ count: 2 });
    const [first, second] = codes as [string, string];

    assert.deepEqual(await setDisabled(adminRequest(admin, { batch_id: batchId, code: null, reason: 'oops' })), {});
    const batch = await db().collection('promo_batches').doc(batchId).get();
    assert.ok(batch.get('disabled_at') instanceof Timestamp);
    const firstAt = batch.get('disabled_at') as Timestamp;
    await setDisabled(adminRequest(admin, { batch_id: batchId, code: null, reason: 'again' }));
    const again = await db().collection('promo_batches').doc(batchId).get();
    assert.ok(firstAt.isEqual(again.get('disabled_at') as Timestamp));

    const lower = second.toLowerCase().replaceAll('-', ' ');
    await setDisabled(adminRequest(admin, { batch_id: null, code: lower, reason: 'leaked' }));
    const codeDoc = await db()
      .collection('promo_codes')
      .doc(hmacCode(PEPPER, normalizeCode(second)))
      .get();
    assert.ok(codeDoc.get('disabled_at') instanceof Timestamp);
    const other = await db()
      .collection('promo_codes')
      .doc(hmacCode(PEPPER, normalizeCode(first)))
      .get();
    assert.equal(other.get('disabled_at'), null);

    for (const data of [
      { batch_id: batchId, code: first, reason: 'r' },
      { batch_id: null, code: null, reason: 'r' },
    ]) {
      await assert.rejects(setDisabled(adminRequest(admin, data)), (error) => code(error) === 'invalid-argument');
    }
    await assert.rejects(
      setDisabled(adminRequest(admin, { batch_id: uuidv7(), code: null, reason: 'r' })),
      (error) => code(error) === 'not-found',
    );
    await assert.rejects(
      setDisabled(adminRequest(admin, { batch_id: null, code: generateCode('TET'), reason: 'r' })),
      (error) => code(error) === 'not-found',
    );

    const rows = (await auditRowsOf(admin)).filter((row) => row.result === 'succeeded');
    assert.ok(rows.some((row) => row.target === batchId && row.reason === 'oops'));
    assert.equal(JSON.stringify(rows).includes(normalizeCode(second)), false);
  });

  it('does not revoke Premium already redeemed', async () => {
    const uid = `user-${uuidv7()}`;
    const { hid } = await seedHousehold({ owner: { role: 'owner', uid } });
    const { batchId, codes } = await seedBatch();
    await redeem(redeemRequest(uid, redeemData(codes[0] ?? '')));
    await setDisabled(adminRequest(`admin-${uuidv7()}`, { batch_id: batchId, code: null, reason: 'stop' }));
    const plan = await db().collection('households').doc(hid).collection('server').doc('plan').get();
    assert.equal(plan.get('tier'), 'premium');
  });
});

describe('redeemCode', () => {
  it('redeems, applies to the only household, and records usage, redemption and the plan', async () => {
    const uid = `user-${uuidv7()}`;
    const { hid } = await seedHousehold({ owner: { role: 'owner', uid } });
    const { batchId, codes } = await seedBatch({ months: 3 });
    const raw = codes[0] ?? '';

    const result: RedeemCodeResponse = await redeem(
      redeemRequest(uid, redeemData(` ${raw.toLowerCase().replaceAll('-', ' ')} `)),
    );
    assert.deepEqual(result, { applied_household_id: hid, months: 3 });

    const codeDoc = await db()
      .collection('promo_codes')
      .doc(hmacCode(PEPPER, normalizeCode(raw)))
      .get();
    assert.equal(codeDoc.get('uses'), 1);
    assert.equal((await db().collection('promo_batches').doc(batchId).get()).get('redeemed'), 1);

    const redemptions = await db().collection('promo_redemptions').where('uid', '==', uid).get();
    assert.equal(redemptions.size, 1);
    const redemption = redemptions.docs[0];
    assert.equal(redemption?.get('batch_id'), batchId);
    const entitlement = await db().collection('entitlements').doc(String(redemption?.get('entitlement_id'))).get();
    assert.equal(entitlement.get('source'), 'promo');
    assert.equal(entitlement.get('tier'), 'premium');
    assert.equal(entitlement.get('applied_hid'), hid);
    assert.equal(entitlement.get('promo_batch_id'), batchId);
    const months = ((entitlement.get('expires_at') as Timestamp).toMillis() - Date.now()) / 86_400_000;
    assert.ok(months > 88 && months < 93, `expires in ${months} days`);

    const plan = await db().collection('households').doc(hid).collection('server').doc('plan').get();
    assert.equal(plan.get('tier'), 'premium');
    assert.equal(plan.get('source'), 'promo');

    const audit = JSON.stringify(await auditRowsOf(uid));
    assert.equal(audit.includes(normalizeCode(raw)), false);
  });

  it('leaves the source unapplied with two households, and applies to the one named', async () => {
    const uid = `user-${uuidv7()}`;
    const first = await seedHousehold({ owner: { role: 'owner', uid } });
    const second = await seedHousehold({ owner: { role: 'owner', uid } });
    const { codes } = await seedBatch({ count: 2 });

    const open: RedeemCodeResponse = await redeem(redeemRequest(uid, redeemData(codes[0] ?? '')));
    assert.equal(open.applied_household_id, null);

    const other = `user-${uuidv7()}`;
    const mine = await seedHousehold({ owner: { role: 'owner', uid: other } });
    const stranger = await seedHousehold({ owner: { role: 'owner', uid: `x-${uuidv7()}` } });
    const named: RedeemCodeResponse = await redeem(
      redeemRequest(other, redeemData(codes[1] ?? '', mine.hid)),
    );
    assert.equal(named.applied_household_id, mine.hid);
    assert.ok(first.hid !== second.hid && stranger.hid !== mine.hid);
  });

  it('refuses with the fixed kinds', async () => {
    const wrong = async (
      uid: string,
      raw: string,
      kind: string,
      options?: { appCheck?: boolean },
    ): Promise<void> => {
      await assert.rejects(
        redeem(redeemRequest(uid, redeemData(raw), options?.appCheck ?? true)),
        (error) => code(error) === 'failed-precondition' && kindOf(error) === kind,
      );
    };
    const uid = () => `user-${uuidv7()}`;

    const user = uid();
    await wrong(user, 'not a code', 'invalid');
    await wrong(user, generateCode('TET'), 'invalid');
    const disabledCode = await seedBatch({ codeDisabled: true });
    await wrong(user, disabledCode.codes[0] ?? '', 'invalid');
    const disabledBatch = await seedBatch({ batchDisabled: true });
    await wrong(user, disabledBatch.codes[0] ?? '', 'invalid');
    assert.equal((await attemptsOf(user)).length, 4);

    const expired = await seedBatch({ redeemBy: '2020-01-01' });
    await wrong(uid(), expired.codes[0] ?? '', 'expired');

    const single = await seedBatch({ count: 2 });
    await redeem(redeemRequest(uid(), redeemData(single.codes[0] ?? '')));
    await wrong(uid(), single.codes[0] ?? '', 'used_up');

    const second = uid();
    const shared = await seedBatch({ count: 2 });
    await redeem(redeemRequest(second, redeemData(shared.codes[0] ?? '')));
    await wrong(second, shared.codes[1] ?? '', 'already_redeemed');

    const blocked = uid();
    await db().collection('admin_user_meta').doc(blocked).set({ redeem_blocked: true });
    const fresh = await seedBatch();
    await wrong(blocked, fresh.codes[0] ?? '', 'blocked');
    assert.equal(
      (await db().collection('promo_codes').doc(hmacCode(PEPPER, normalizeCode(fresh.codes[0] ?? ''))).get()).get('uses'),
      0,
    );
  });

  it('limits a user to 5 attempts an hour, counting failures but not refusals', async () => {
    const uid = `user-${uuidv7()}`;
    for (let i = 0; i < 5; i += 1) {
      await assert.rejects(
        redeem(redeemRequest(uid, redeemData('nothing'))),
        (error) => kindOf(error) === 'invalid',
      );
    }
    const good = await seedBatch();
    await assert.rejects(
      redeem(redeemRequest(uid, redeemData(good.codes[0] ?? ''))),
      (error) => kindOf(error) === 'rate_limited',
    );
    assert.equal((await attemptsOf(uid)).length, 5);

    // An attempt of more than an hour ago no longer counts.
    const old = `user-${uuidv7()}`;
    const stale = Timestamp.fromMillis(Date.now() - 2 * 3_600_000);
    for (let i = 0; i < 5; i += 1) {
      await db().collection('promo_attempts').doc(uuidv7()).set({ uid: old, device_hash: 'h', kind: 'redeem', at: stale });
    }
    await assert.rejects(
      redeem(redeemRequest(old, redeemData('nothing'))),
      (error) => kindOf(error) === 'invalid',
    );
  });

  it('limits a device to 10 attempts a day across users', async () => {
    const device = uuidv7();
    const hash = deviceHashOf(PEPPER, device);
    for (let i = 0; i < 10; i += 1) {
      await db().collection('promo_attempts').doc(uuidv7()).set({
        uid: `other-${i}`,
        device_hash: hash,
        kind: 'redeem',
        at: Timestamp.now(),
      });
    }
    await assert.rejects(
      redeem(redeemRequest(`user-${uuidv7()}`, redeemData('nothing', null, device))),
      (error) => kindOf(error) === 'rate_limited',
    );
  });

  it('counts a missing App Check token and refuses', async () => {
    const uid = `user-${uuidv7()}`;
    const { codes } = await seedBatch();
    await assert.rejects(
      redeem(redeemRequest(uid, redeemData(codes[0] ?? ''), false)),
      (error) => code(error) === 'permission-denied' && kindOf(error) === 'app_check',
    );
    const attempts = await attemptsOf(uid);
    assert.equal(attempts.length, 1);
    assert.equal(attempts[0]?.kind, 'app_check_failed');
    assert.equal(
      (await db().collection('promo_codes').doc(hmacCode(PEPPER, normalizeCode(codes[0] ?? ''))).get()).get('uses'),
      0,
    );
  });

  it('lets exactly one of two parallel redeems win the last use', async () => {
    const { codes } = await seedBatch({ maxUses: 1 });
    const results = await Promise.allSettled([
      redeem(redeemRequest(`user-${uuidv7()}`, redeemData(codes[0] ?? ''))),
      redeem(redeemRequest(`user-${uuidv7()}`, redeemData(codes[0] ?? ''))),
    ]);
    const won = results.filter((result) => result.status === 'fulfilled');
    const lost = results.filter((result) => result.status === 'rejected');
    assert.equal(won.length, 1);
    assert.equal(lost.length, 1);
    assert.equal(kindOf((lost[0] as PromiseRejectedResult).reason), 'used_up');
    assert.equal(
      (await db().collection('promo_codes').doc(hmacCode(PEPPER, normalizeCode(codes[0] ?? ''))).get()).get('uses'),
      1,
    );
  });
});
