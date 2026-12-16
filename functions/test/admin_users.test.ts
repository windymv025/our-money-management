// Tests of the user admin Commands (Story 18.5, AD-34) on the Firestore and
// Auth Emulators: `adminSearchUsers`, `adminGetUser`, `adminGrantPlan`,
// `adminRevokeEntitlement`, `adminSetUserDisabled`, `adminSetRedeemBlocked`,
// and the pure helpers in `src/admin/users.ts`.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { before, describe, it } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp, type DocumentData } from 'firebase-admin/firestore';
import type { CallableRequest } from 'firebase-functions/https';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import {
  addMonths,
  emailMatches,
  grantExpiry,
  parseFlagRequest,
  parseGrantPlanRequest,
  parseRevokeRequest,
  parseSearchRequest,
} from '../src/admin/users.ts';
import { AUDIT_LOG_COLLECTION } from '../src/command/audit_log.ts';
import { adminGetUser, type AdminGetUserResponse } from '../src/commands/admin_get_user.ts';
import { adminGrantPlan, type GrantPlanResponse } from '../src/commands/admin_grant_plan.ts';
import { adminRevokeEntitlement } from '../src/commands/admin_revoke_entitlement.ts';
import { adminSearchUsers, type AdminSearchUsersResponse } from '../src/commands/admin_search_users.ts';
import { adminSetRedeemBlocked } from '../src/commands/admin_set_redeem_blocked.ts';
import { adminSetUserDisabled } from '../src/commands/admin_set_user_disabled.ts';
import { seedHousehold, SEED_HOUSEHOLD_NAME, SEED_NAMES } from './support/members.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const search = testEnv.wrap(adminSearchUsers);
const getUser = testEnv.wrap(adminGetUser);
const grant = testEnv.wrap(adminGrantPlan);
const revoke = testEnv.wrap(adminRevokeEntitlement);
const setDisabled = testEnv.wrap(adminSetUserDisabled);
const setBlocked = testEnv.wrap(adminSetRedeemBlocked);

/** A wrapped Command, whatever it returns. */
type AnyCall = (request: CallableRequest) => Promise<unknown>;

function nowSeconds(): number {
  return Math.floor(Date.now() / 1000);
}

/** A request of an admin (claim, fresh sign-in) unless [token] says otherwise. */
function request(uid: string, data: unknown, token: Record<string, unknown> = {}): CallableRequest {
  return {
    data,
    auth: { uid, token: { uid, admin: true, auth_time: nowSeconds(), ...token }, rawToken: 'test-token' },
    rawRequest: {},
    acceptsStreaming: false,
  } as unknown as CallableRequest;
}

function code(error: unknown): string | undefined {
  return (error as { code?: string }).code;
}

async function auditRowsOf(uid: string): Promise<DocumentData[]> {
  const snapshot = await getFirestore().collection(AUDIT_LOG_COLLECTION).where('uid', '==', uid).get();
  return snapshot.docs.map((doc) => doc.data());
}

async function makeUser(prefix = 'user'): Promise<{ uid: string; email: string }> {
  const uid = `${prefix}-${uuidv7()}`;
  const email = `${uid}@example.test`;
  await getAuth().createUser({ uid, email });
  return { uid, email };
}

async function planOf(hid: string): Promise<DocumentData | undefined> {
  const doc = await getFirestore().collection('households').doc(hid).collection('server').doc('plan').get();
  return doc.data();
}

describe('pure helpers', () => {
  it('checks the search query', () => {
    assert.deepEqual(parseSearchRequest({ query: '  AbC ' }), { query: 'abc' });
    for (const data of [{ query: 'ab' }, { query: 3 }, {}, { query: 'abc', extra: 1 }, null]) {
      assert.throws(() => parseSearchRequest(data), (error) => code(error) === 'invalid-argument');
    }
  });

  it('matches an email by prefix without case', () => {
    assert.equal(emailMatches('Lan.Nguyen@Example.com', 'lan.n'), true);
    assert.equal(emailMatches('Lan.Nguyen@Example.com', 'nguyen'), false);
    assert.equal(emailMatches(undefined, 'abc'), false);
  });

  it('turns a duration into an expiry', () => {
    const start = new Date('2026-01-31T10:00:00Z');
    assert.equal(grantExpiry('month_1', start)?.toISOString(), '2026-02-28T10:00:00.000Z');
    assert.equal(grantExpiry('month_3', start)?.toISOString(), '2026-04-30T10:00:00.000Z');
    assert.equal(grantExpiry('month_12', start)?.toISOString(), '2027-01-31T10:00:00.000Z');
    assert.equal(grantExpiry('lifetime', start), null);
    assert.equal(addMonths(new Date('2026-12-16T00:00:00Z'), 1).toISOString(), '2027-01-16T00:00:00.000Z');
  });

  it('checks grant, revoke and flag requests', () => {
    const ok = { uid: 'u1', tier: 'premium', duration: 'month_3', reason: ' gift ' };
    assert.deepEqual(parseGrantPlanRequest(ok), { uid: 'u1', duration: 'month_3', reason: 'gift' });
    for (const bad of [
      { ...ok, reason: '' },
      { ...ok, reason: '   ' },
      { ...ok, reason: 'x'.repeat(201) },
      { ...ok, duration: 'month_2' },
      { ...ok, tier: 'ai_ultra_plus' },
      { ...ok, extra: 1 },
    ]) {
      assert.throws(() => parseGrantPlanRequest(bad), (error) => code(error) === 'invalid-argument');
    }
    assert.equal(parseGrantPlanRequest({ ...ok, reason: 'x'.repeat(200) }).reason.length, 200);
    assert.throws(() => parseRevokeRequest({ entitlement_id: 'nope', reason: 'r' }));
    assert.deepEqual(parseFlagRequest({ uid: 'u1', disabled: true, reason: 'r' }, 'disabled'), {
      uid: 'u1',
      value: true,
      reason: 'r',
    });
    assert.throws(() => parseFlagRequest({ uid: 'u1', disabled: 'yes', reason: 'r' }, 'disabled'));
  });
});

describe('admin user Commands', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
  });

  it('refuses a caller without the claim, with a failed audit row, for every Command', async () => {
    const cases: [AnyCall, unknown][] = [
      [search, { query: 'abc' }],
      [getUser, { uid: 'x' }],
      [grant, { uid: 'x', tier: 'premium', duration: 'month_1', reason: 'r' }],
      [revoke, { entitlement_id: uuidv7(), reason: 'r' }],
      [setDisabled, { uid: 'x', disabled: true, reason: 'r' }],
      [setBlocked, { uid: 'x', blocked: true, reason: 'r' }],
    ];
    for (const [call, data] of cases) {
      const uid = `plain-${uuidv7()}`;
      await assert.rejects(call(request(uid, data, { admin: undefined })), (error) => code(error) === 'permission-denied');
      const [row] = await auditRowsOf(uid);
      assert.equal(row?.result, 'failed');
    }
  });

  it('asks for a new sign-in when auth_time is old, for the Commands that change data', async () => {
    const old = nowSeconds() - 16 * 60;
    const cases: [AnyCall, unknown][] = [
      [grant, { uid: 'x', tier: 'premium', duration: 'month_1', reason: 'r' }],
      [revoke, { entitlement_id: uuidv7(), reason: 'r' }],
      [setDisabled, { uid: 'x', disabled: true, reason: 'r' }],
      [setBlocked, { uid: 'x', blocked: true, reason: 'r' }],
    ];
    for (const [call, data] of cases) {
      await assert.rejects(
        call(request(`admin-${uuidv7()}`, data, { auth_time: old })),
        (error: { code?: string; details?: { reason?: string } }) =>
          error.code === 'unauthenticated' && error.details?.reason === 'reauth',
      );
    }
  });

  it('searches by email prefix without case, at most 20, and refuses a short query', async () => {
    const tag = uuidv7().slice(-12);
    for (let index = 0; index < 22; index++) {
      await getAuth().createUser({ uid: `s${index}-${tag}`, email: `Find.${tag}.${index}@Example.test` });
    }
    const admin = `admin-${uuidv7()}`;
    const result: AdminSearchUsersResponse = await search(request(admin, { query: `FIND.${tag}` }));
    assert.equal(result.users.length, 20);
    assert.ok(result.users.every((user) => user.email.toLowerCase().startsWith(`find.${tag}`)));
    assert.equal(result.users[0]?.plan.tier, 'free');

    const exact: AdminSearchUsersResponse = await search(
      request(admin, { query: `find.${tag}.5@example.test` }),
    );
    assert.deepEqual(exact.users.map((user) => user.uid), [`s5-${tag}`]);

    const none: AdminSearchUsersResponse = await search(request(admin, { query: `zzz-none-${tag}` }));
    assert.deepEqual(none.users, []);

    await assert.rejects(search(request(admin, { query: 'ab' })), (error) => code(error) === 'invalid-argument');
    const [row] = await auditRowsOf(admin);
    assert.equal(row?.action, 'adminSearchUsers');
  });

  it('returns the details of a user without a household name, and not-found for a stranger', async () => {
    const { uid, email } = await makeUser();
    const seeded = await seedHousehold({
      owner: { role: 'owner', uid },
      other: { role: 'editor' },
    });
    const db = getFirestore();
    await db.collection('users').doc(uid).set({ last_active_on: '2026-12-15' });
    await db
      .collection('admin_user_meta')
      .doc(uid)
      .set({ active_days_30: 7, platforms: ['web'], redeem_blocked: true });
    await db.collection('fraud_flags').doc(uuidv7()).set({ kind: 'shared_device', uid, status: 'open', created_at: Timestamp.now() });
    await db.collection('fraud_flags').doc(uuidv7()).set({ kind: 'redeem_burst', uid, status: 'resolved', created_at: Timestamp.now() });

    const admin = `admin-${uuidv7()}`;
    const detail: AdminGetUserResponse = await getUser(request(admin, { uid }));
    assert.equal(detail.email, email);
    assert.equal(detail.last_active_on, '2026-12-15');
    assert.equal(detail.active_days_30, 7);
    assert.deepEqual(detail.platforms, ['web']);
    assert.equal(detail.disabled, false);
    assert.equal(detail.redeem_blocked, true);
    assert.deepEqual(detail.households, [{ id: seeded.hid.slice(0, 8), role: 'owner', member_count: 2 }]);
    assert.deepEqual(detail.fraud_flags.map((flag) => flag.kind), ['shared_device']);
    const text = JSON.stringify(detail);
    assert.equal(text.includes(SEED_HOUSEHOLD_NAME), false);
    for (const name of SEED_NAMES) assert.equal(text.includes(name), false);
    assert.equal(text.includes(seeded.hid), false);

    await assert.rejects(getUser(request(admin, { uid: `ghost-${uuidv7()}` })), (error) => code(error) === 'not-found');
  });

  it('grants Premium, applies it to the only household, recomputes the Plan and audits', async () => {
    const { uid } = await makeUser();
    const { hid } = await seedHousehold({ owner: { role: 'owner', uid } });
    const admin = `admin-${uuidv7()}`;

    const result: GrantPlanResponse = await grant(
      request(admin, { uid, tier: 'premium', duration: 'month_3', reason: 'family gift' }),
    );
    assert.equal(result.applied, true);
    const source = await getFirestore().collection('entitlements').doc(result.entitlement_id).get();
    assert.equal(source.get('source'), 'grant');
    assert.equal(source.get('owner_uid'), uid);
    assert.equal(source.get('applied_hid'), hid);
    assert.equal(source.get('created_by'), admin);
    assert.equal(source.get('reason'), null);
    const note = await getFirestore().collection('entitlement_admin_notes').doc(result.entitlement_id).get();
    assert.equal(note.get('reason'), 'family gift');
    assert.ok(source.get('expires_at') instanceof Timestamp);

    const plan = await planOf(hid);
    assert.equal(plan?.tier, 'premium');
    assert.equal(plan?.source, 'grant');

    const rows = (await auditRowsOf(admin)).filter((row) => row.action === 'adminGrantPlan');
    assert.equal(rows.length, 1);
    assert.equal(rows[0]?.target, uid);
    assert.equal(rows[0]?.reason, 'family gift');
    assert.equal(rows[0]?.actor_uid, admin);
    assert.equal(rows[0]?.result, 'succeeded');

    const detail: AdminGetUserResponse = await getUser(request(admin, { uid }));
    assert.equal(detail.plan.tier, 'premium');
    assert.equal(detail.sources[0]?.id, result.entitlement_id);
    assert.equal(detail.sources[0]?.state, 'active');
    assert.ok(detail.audit.some((row) => row.action === 'adminGrantPlan' && row.reason === 'family gift'));
  });

  it('gives a lifetime grant no expiry, and leaves it unapplied with two households or none', async () => {
    const { uid } = await makeUser();
    const admin = `admin-${uuidv7()}`;
    const none: GrantPlanResponse = await grant(
      request(admin, { uid, tier: 'premium', duration: 'lifetime', reason: 'forever' }),
    );
    assert.equal(none.applied, false);
    const stored = await getFirestore().collection('entitlements').doc(none.entitlement_id).get();
    assert.equal(stored.get('expires_at'), null);
    assert.equal(stored.get('applied_hid'), null);

    const first = await seedHousehold({ owner: { role: 'owner', uid } });
    const second = await seedHousehold({ owner: { role: 'owner', uid } });
    const two: GrantPlanResponse = await grant(
      request(admin, { uid, tier: 'premium', duration: 'month_1', reason: 'two' }),
    );
    assert.equal(two.applied, false);
    assert.equal(await planOf(first.hid), undefined);
    assert.equal(await planOf(second.hid), undefined);
  });

  it('refuses a bad grant: empty or long reason, odd duration, stranger', async () => {
    const { uid } = await makeUser();
    const admin = `admin-${uuidv7()}`;
    for (const bad of [
      { uid, tier: 'premium', duration: 'month_1', reason: '' },
      { uid, tier: 'premium', duration: 'month_1', reason: 'x'.repeat(201) },
      { uid, tier: 'premium', duration: 'month_7', reason: 'r' },
    ]) {
      await assert.rejects(grant(request(admin, bad)), (error) => code(error) === 'invalid-argument');
    }
    await assert.rejects(
      grant(request(admin, { uid: `ghost-${uuidv7()}`, tier: 'premium', duration: 'month_1', reason: 'r' })),
      (error) => code(error) === 'not-found',
    );
    const entitlements = await getFirestore().collection('entitlements').where('created_by', '==', admin).get();
    assert.equal(entitlements.size, 0);
  });

  it('revokes a grant, writes revoked_by and the reason, and the household falls back to Free', async () => {
    const { uid } = await makeUser();
    const { hid } = await seedHousehold({ owner: { role: 'owner', uid } });
    const admin = `admin-${uuidv7()}`;
    const { entitlement_id: id }: GrantPlanResponse = await grant(
      request(admin, { uid, tier: 'premium', duration: 'lifetime', reason: 'gift' }),
    );
    assert.equal((await planOf(hid))?.tier, 'premium');

    await revoke(request(admin, { entitlement_id: id, reason: 'abuse' }));
    const source = await getFirestore().collection('entitlements').doc(id).get();
    assert.ok(source.get('revoked_at') instanceof Timestamp);
    assert.equal(source.get('revoked_by'), admin);
    assert.equal(source.get('reason'), null);
    assert.equal((await getFirestore().collection('entitlement_admin_notes').doc(id).get()).get('reason'), 'abuse');
    assert.equal((await planOf(hid))?.tier, 'free');

    const rows = (await auditRowsOf(admin)).filter((row) => row.action === 'adminRevokeEntitlement');
    assert.equal(rows[0]?.target, uid);
    assert.equal(rows[0]?.reason, 'abuse');
    assert.ok((rows[0]?.target_ids as string[]).includes(id));

    await assert.rejects(
      revoke(request(admin, { entitlement_id: id, reason: 'again' })),
      (error) => code(error) === 'failed-precondition',
    );
    await assert.rejects(
      revoke(request(admin, { entitlement_id: uuidv7(), reason: 'r' })),
      (error) => code(error) === 'not-found',
    );
    await assert.rejects(revoke(request(admin, { entitlement_id: id, reason: '' })), (error) => code(error) === 'invalid-argument');
  });

  it('keeps the other source when one is revoked, and refuses to revoke a store source', async () => {
    const { uid } = await makeUser();
    const { hid } = await seedHousehold({ owner: { role: 'owner', uid } });
    const admin = `admin-${uuidv7()}`;
    const short: GrantPlanResponse = await grant(request(admin, { uid, tier: 'premium', duration: 'month_1', reason: 'a' }));
    const long: GrantPlanResponse = await grant(request(admin, { uid, tier: 'premium', duration: 'month_12', reason: 'b' }));
    await revoke(request(admin, { entitlement_id: long.entitlement_id, reason: 'c' }));
    const plan = await planOf(hid);
    assert.equal(plan?.tier, 'premium');
    assert.ok(short.entitlement_id.length > 0);

    const storeId = uuidv7();
    await getFirestore().collection('entitlements').doc(storeId).set({
      owner_uid: uid,
      source: 'store',
      tier: 'premium',
      applied_hid: hid,
      starts_at: Timestamp.now(),
      expires_at: null,
      revoked_at: null,
    });
    await assert.rejects(
      revoke(request(admin, { entitlement_id: storeId, reason: 'r' })),
      (error) => code(error) === 'failed-precondition',
    );
    const stored = await getFirestore().collection('entitlements').doc(storeId).get();
    assert.equal(stored.get('revoked_at'), null);
  });

  it('locks and unlocks an account in Auth, revokes tokens, and refuses self and strangers', async () => {
    const { uid } = await makeUser();
    const admin = `admin-${uuidv7()}`;

    await setDisabled(request(admin, { uid, disabled: true, reason: 'abuse' }));
    const locked = await getAuth().getUser(uid);
    assert.equal(locked.disabled, true);
    assert.notEqual(locked.tokensValidAfterTime, undefined);

    await setDisabled(request(admin, { uid, disabled: false, reason: 'ok again' }));
    assert.equal((await getAuth().getUser(uid)).disabled, false);

    const rows = (await auditRowsOf(admin)).filter((row) => row.action === 'adminSetUserDisabled');
    assert.equal(rows.length, 2);
    assert.ok(rows.every((row) => row.target === uid));

    const self = await makeUser('self');
    await assert.rejects(
      setDisabled(request(self.uid, { uid: self.uid, disabled: true, reason: 'r' })),
      (error) => code(error) === 'failed-precondition',
    );
    assert.equal((await getAuth().getUser(self.uid)).disabled, false);
    await assert.rejects(
      setDisabled(request(admin, { uid: `ghost-${uuidv7()}`, disabled: true, reason: 'r' })),
      (error) => code(error) === 'not-found',
    );
    await assert.rejects(
      setDisabled(request(admin, { uid, disabled: true, reason: '' })),
      (error) => code(error) === 'invalid-argument',
    );
  });

  it('sets and clears redeem_blocked on admin_user_meta, merged with the stats fields', async () => {
    const { uid } = await makeUser();
    const admin = `admin-${uuidv7()}`;
    const ref = getFirestore().collection('admin_user_meta').doc(uid);
    await ref.set({ active_days_30: 4 });

    await setBlocked(request(admin, { uid, blocked: true, reason: 'code farming' }));
    let meta = await ref.get();
    assert.equal(meta.get('redeem_blocked'), true);
    assert.equal(meta.get('active_days_30'), 4);

    await setBlocked(request(admin, { uid, blocked: false, reason: 'cleared' }));
    meta = await ref.get();
    assert.equal(meta.get('redeem_blocked'), false);

    const rows = (await auditRowsOf(admin)).filter((row) => row.action === 'adminSetRedeemBlocked');
    assert.equal(rows.length, 2);
    assert.equal(rows[0]?.target, uid);

    await assert.rejects(
      setBlocked(request(admin, { uid: admin, blocked: true, reason: 'r' })),
      (error) => code(error) === 'failed-precondition',
    );
    await assert.rejects(
      setBlocked(request(admin, { uid: `ghost-${uuidv7()}`, blocked: true, reason: 'r' })),
      (error) => code(error) === 'not-found',
    );
  });

  it('never names a ledger collection, a household name or a private zone in its sources', () => {
    const files = [
      'admin/users.ts',
      'commands/admin_search_users.ts',
      'commands/admin_get_user.ts',
      'commands/admin_grant_plan.ts',
      'commands/admin_revoke_entitlement.ts',
      'commands/admin_set_user_disabled.ts',
      'commands/admin_set_redeem_blocked.ts',
    ];
    const forbidden = [
      "'transactions'",
      "'accounts'",
      "'categories'",
      "'private'",
      "'budgets'",
      "'transfer_sides'",
      "'funds'",
      "get('name')",
      "get('display_name')",
    ];
    for (const file of files) {
      const source = readFileSync(new URL(`../src/${file}`, import.meta.url), 'utf8');
      for (const word of forbidden) assert.equal(source.includes(word), false, `${file} has ${word}`);
    }
  });
});
