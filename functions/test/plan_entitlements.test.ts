// Tests of the plan entitlement sources (Story 18.1, AD-33) on the Firestore
// and Auth Emulators: `applyEntitlement`, `server/plan` recomputed by the
// member Commands, and the `expireEntitlements` job core. Every test seeds
// its own households, uids and sources.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { before, describe, it, mock } from 'node:test';
import { randomInt } from 'node:crypto';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp, type DocumentData } from 'firebase-admin/firestore';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { applyEntitlement, parseApplyEntitlementRequest } from '../src/commands/apply_entitlement.ts';
import { changeRole } from '../src/commands/change_role.ts';
import { commandLog, type CommandLogEntry } from '../src/command/logger.ts';
import { createHousehold } from '../src/commands/create_household.ts';
import { deleteAccount } from '../src/commands/delete_account.ts';
import { deleteHousehold } from '../src/commands/delete_household.ts';
import { expireEntitlementPlans, jobWrites } from '../src/commands/expire_entitlements.ts';
import { leaveHousehold } from '../src/commands/leave_household.ts';
import { redeemInvite } from '../src/commands/redeem_invite.ts';
import { removeMember } from '../src/commands/remove_member.ts';
import { transferOwnership } from '../src/commands/transfer_ownership.ts';
import { recomputeHouseholdPlan } from '../src/plan/recompute_household_plan.ts';
import { auditRowsOf, request, seedHousehold, type SeededHousehold } from './support/members.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callApply = testEnv.wrap(applyEntitlement);
const callLeave = testEnv.wrap(leaveHousehold);
const callRemove = testEnv.wrap(removeMember);
const callChangeRole = testEnv.wrap(changeRole);
const callDeleteHousehold = testEnv.wrap(deleteHousehold);
const callDeleteAccount = testEnv.wrap(deleteAccount);
const callCreateHousehold = testEnv.wrap(createHousehold);
const callRedeemInvite = testEnv.wrap(redeemInvite);
const callTransfer = testEnv.wrap(transferOwnership);

const DAY_MS = 24 * 60 * 60 * 1000;

before(async () => {
  await requireFirestoreEmulator();
  if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
});

interface SourceOptions {
  readonly source?: string;
  readonly tier?: string;
  readonly appliedHid?: string | null;
  readonly expiresInDays?: number | null;
  readonly revoked?: boolean;
  /** `starts_at` in days from now; a day ago when unset. */
  readonly startsInDays?: number;
}

/** Seeds one entitlement of [owner]; returns its ID. */
async function seedSource(owner: string, options: SourceOptions = {}): Promise<string> {
  const id = uuidv7();
  const expiresInDays = options.expiresInDays === undefined ? null : options.expiresInDays;
  await getFirestore()
    .collection('entitlements')
    .doc(id)
    .set({
      owner_uid: owner,
      source: options.source ?? 'grant',
      tier: options.tier ?? 'premium',
      applied_hid: options.appliedHid ?? null,
      starts_at: Timestamp.fromMillis(Date.now() + (options.startsInDays ?? -1) * DAY_MS),
      expires_at: expiresInDays === null ? null : Timestamp.fromMillis(Date.now() + expiresInDays * DAY_MS),
      revoked_at: options.revoked === true ? Timestamp.fromMillis(Date.now() - 1000) : null,
      reason: 'test',
      created_by: 'admin',
    });
  return id;
}

async function sourceOf(id: string): Promise<DocumentData> {
  return (await getFirestore().collection('entitlements').doc(id).get()).data()!;
}

async function planOf(hid: string): Promise<DocumentData | undefined> {
  return (await getFirestore().doc(`households/${hid}/server/plan`).get()).data();
}

/** Seeds a plan summary as the server wrote it, by recomputing it. */
async function recompute(hid: string): Promise<void> {
  await getFirestore().runTransaction(async (transaction) => {
    await recomputeHouseholdPlan(getFirestore(), jobWrites(transaction), hid, new Date());
  });
}

/** Two households, `home` (owner) and `other` (editor), with one shared user [shared]. */
async function seedTwoHouseholds(role: string = 'editor'): Promise<{
  readonly shared: string;
  readonly home: SeededHousehold;
  readonly other: SeededHousehold;
}> {
  const shared = `shared-${uuidv7()}`;
  const home = await seedHousehold({ owner: { role: 'owner', uid: shared }, mate: { role: 'viewer' } });
  const other = await seedHousehold({ owner: { role: 'owner' }, shared: { role, uid: shared } });
  return { shared, home, other };
}

/** A new invite of a household to join as [role]; returns its code and household. */
async function seedInvite(role: string): Promise<{ readonly hid: string; readonly code: string }> {
  const house = await seedHousehold({ owner: { role: 'owner' } });
  const alphabet = 'ABCDEFGHJKMNPQRSTVWXYZ012345';
  let code = '';
  for (let i = 0; i < 28; i++) code += alphabet[randomInt(alphabet.length)];
  const id = uuidv7();
  await getFirestore()
    .doc(`households/${house.hid}/invites/${id}`)
    .set({
      id,
      code,
      role,
      created_by: house.uids.owner,
      created_at: Timestamp.now(),
      server_updated_at: Timestamp.now(),
    });
  return { hid: house.hid, code };
}

const nowSeconds = () => Math.floor(Date.now() / 1000);

describe('parseApplyEntitlementRequest', () => {
  it('takes exactly two UUID v7 values', () => {
    const entitlementId = uuidv7();
    const householdId = uuidv7();
    assert.deepEqual(parseApplyEntitlementRequest({ entitlement_id: entitlementId, household_id: householdId }), {
      entitlementId,
      householdId,
    });
    for (const bad of [
      null,
      {},
      { entitlement_id: entitlementId },
      { entitlement_id: entitlementId, household_id: 'x' },
      { entitlement_id: 'x', household_id: householdId },
      { entitlement_id: entitlementId, household_id: householdId, extra: 1 },
    ]) {
      assert.throws(() => parseApplyEntitlementRequest(bad), { code: 'invalid-argument' });
    }
  });
});

describe('applyEntitlement', () => {
  it('moves a source to another household of its owner and recomputes both, with one audit row', async () => {
    const { shared, home, other } = await seedTwoHouseholds();
    const id = await seedSource(shared, { appliedHid: home.hid });
    await recompute(home.hid);
    assert.equal((await planOf(home.hid))?.tier, 'premium');

    await callApply(request({ entitlement_id: id, household_id: other.hid }, shared));

    assert.equal((await sourceOf(id)).applied_hid, other.hid);
    assert.equal((await planOf(home.hid))?.tier, 'free');
    assert.equal((await planOf(home.hid))?.source, null);
    const plan = (await planOf(other.hid))!;
    assert.equal(plan.tier, 'premium');
    assert.equal(plan.source, 'grant');
    assert.equal(plan.expires_at, null);
    assert.deepEqual(
      (plan.sources as DocumentData[]).map((one): unknown[] => [one.tier as unknown, one.source as unknown, one.owner_uid as unknown]),
      [['premium', 'grant', shared]],
    );
    assert.ok(plan.server_updated_at instanceof Timestamp);
    const audit = (await auditRowsOf(shared)).filter((row) => row.command === 'applyEntitlement');
    assert.equal(audit.length, 1);
    assert.equal(audit[0]?.result, 'succeeded');
    assert.equal(audit[0]?.household_id, other.hid);
  });

  it('applies an unapplied source, and a locked editor may do it', async () => {
    const shared = `shared-${uuidv7()}`;
    const house = await seedHousehold({
      owner: { role: 'owner' },
      shared: { role: 'editor', writeLocked: true, uid: shared },
    });
    const id = await seedSource(shared, { expiresInDays: 30 });
    await callApply(request({ entitlement_id: id, household_id: house.hid }, shared));
    assert.equal((await sourceOf(id)).applied_hid, house.hid);
    assert.equal((await planOf(house.hid))?.tier, 'premium');
    assert.ok((await planOf(house.hid))?.expires_at instanceof Timestamp);
  });

  it('applying to the same household again changes nothing', async () => {
    const { shared, home } = await seedTwoHouseholds();
    const id = await seedSource(shared, { appliedHid: home.hid });
    await callApply(request({ entitlement_id: id, household_id: home.hid }, shared));
    assert.equal((await sourceOf(id)).applied_hid, home.hid);
    assert.equal(await planOf(home.hid), undefined);
  });

  it('refuses a caller who is not signed in', async () => {
    const { shared, home } = await seedTwoHouseholds();
    const id = await seedSource(shared);
    await assert.rejects(callApply(request({ entitlement_id: id, household_id: home.hid })), {
      code: 'unauthenticated',
    });
    assert.equal((await sourceOf(id)).applied_hid, null);
  });

  it('refuses a caller who does not own the source', async () => {
    const { shared, home } = await seedTwoHouseholds();
    const id = await seedSource(`someone-${uuidv7()}`);
    await assert.rejects(callApply(request({ entitlement_id: id, household_id: home.hid }, shared)), {
      code: 'permission-denied',
    });
    await assert.rejects(callApply(request({ entitlement_id: uuidv7(), household_id: home.hid }, shared)), {
      code: 'permission-denied',
    });
    assert.equal((await sourceOf(id)).applied_hid, null);
  });

  it('refuses a viewer and an outsider', async () => {
    const viewer = `viewer-${uuidv7()}`;
    const house = await seedHousehold({ owner: { role: 'owner' }, viewer: { role: 'viewer', uid: viewer } });
    const id = await seedSource(viewer);
    await assert.rejects(callApply(request({ entitlement_id: id, household_id: house.hid }, viewer)), {
      code: 'permission-denied',
    });
    const outsider = `outsider-${uuidv7()}`;
    const mine = await seedSource(outsider);
    await assert.rejects(callApply(request({ entitlement_id: mine, household_id: house.hid }, outsider)), {
      code: 'permission-denied',
    });
    assert.equal((await sourceOf(id)).applied_hid, null);
    assert.equal(await planOf(house.hid), undefined);
  });

  it('refuses a revoked source and an expired one', async () => {
    const { shared, home } = await seedTwoHouseholds();
    const revoked = await seedSource(shared, { revoked: true });
    const expired = await seedSource(shared, { expiresInDays: -1 });
    for (const id of [revoked, expired]) {
      await assert.rejects(callApply(request({ entitlement_id: id, household_id: home.hid }, shared)), {
        code: 'failed-precondition',
      });
      assert.equal((await sourceOf(id)).applied_hid, null);
    }
  });
});

describe('member Commands recompute the household plan', () => {
  it('leaveHousehold un-applies the leaver source and auto-applies it to their only other household', async () => {
    const { shared, home, other } = await seedTwoHouseholds();
    // `shared` is the owner of home; make them an editor there instead.
    await getFirestore().doc(`households/${home.hid}/members/${shared}`).update({ role: 'editor' });
    const id = await seedSource(shared, { appliedHid: home.hid });
    await recompute(home.hid);

    await callLeave(request({ household_id: home.hid }, shared));

    assert.equal((await sourceOf(id)).applied_hid, other.hid);
    assert.equal((await planOf(home.hid))?.tier, 'free');
    assert.equal((await planOf(other.hid))?.tier, 'premium');
  });

  it('leaveHousehold leaves the source unapplied when the owner has several other households', async () => {
    const shared = `shared-${uuidv7()}`;
    const a = await seedHousehold({ owner: { role: 'owner' }, shared: { role: 'editor', uid: shared } });
    const b = await seedHousehold({ owner: { role: 'owner' }, shared: { role: 'editor', uid: shared } });
    const c = await seedHousehold({ owner: { role: 'owner' }, shared: { role: 'editor', uid: shared } });
    const id = await seedSource(shared, { appliedHid: a.hid });
    await recompute(a.hid);

    await callLeave(request({ household_id: a.hid }, shared));

    assert.equal((await sourceOf(id)).applied_hid, null);
    assert.equal((await planOf(a.hid))?.tier, 'free');
    assert.equal(await planOf(b.hid), undefined);
    assert.equal(await planOf(c.hid), undefined);
  });

  it('leaveHousehold keeps another member source in the plan', async () => {
    const mate = `mate-${uuidv7()}`;
    const leaver = `leaver-${uuidv7()}`;
    const house = await seedHousehold({
      owner: { role: 'owner' },
      mate: { role: 'editor', uid: mate },
      leaver: { role: 'editor', uid: leaver },
    });
    await seedSource(mate, { appliedHid: house.hid, tier: 'premium', expiresInDays: 10 });
    await seedSource(leaver, { appliedHid: house.hid, tier: 'ai_ultra_plus' });
    await recompute(house.hid);
    assert.equal((await planOf(house.hid))?.tier, 'ai_ultra_plus');

    await callLeave(request({ household_id: house.hid }, leaver));

    const plan = (await planOf(house.hid))!;
    assert.equal(plan.tier, 'premium');
    assert.equal((plan.sources as unknown[]).length, 1);
  });

  it('removeMember un-applies the removed member source', async () => {
    const member = `member-${uuidv7()}`;
    const house = await seedHousehold({ owner: { role: 'owner' }, member: { role: 'editor', uid: member } });
    const id = await seedSource(member, { appliedHid: house.hid });
    await recompute(house.hid);

    await callRemove(request({ household_id: house.hid, member_uid: member }, house.uids.owner));

    assert.equal((await sourceOf(id)).applied_hid, null);
    assert.equal((await planOf(house.hid))?.tier, 'free');
  });

  it('changeRole to viewer un-applies, and back to editor applies again', async () => {
    const member = `member-${uuidv7()}`;
    const house = await seedHousehold({ owner: { role: 'owner' }, member: { role: 'editor', uid: member } });
    const id = await seedSource(member, { appliedHid: house.hid });
    await recompute(house.hid);
    const owner = house.uids.owner!;

    await callChangeRole(request({ household_id: house.hid, member_uid: member, role: 'viewer' }, owner));
    assert.equal((await sourceOf(id)).applied_hid, null);
    assert.equal((await planOf(house.hid))?.tier, 'free');

    await callChangeRole(request({ household_id: house.hid, member_uid: member, role: 'editor' }, owner));
    assert.equal((await sourceOf(id)).applied_hid, house.hid);
    assert.equal((await planOf(house.hid))?.tier, 'premium');
  });

  it('createHousehold applies the owner unapplied source to the new household', async () => {
    const uid = `maker-${uuidv7()}`;
    const id = await seedSource(uid);
    const hid = uuidv7();
    await callCreateHousehold(
      request({ household_id: hid, name: 'Nhà Mới', period_start_day: 1, main_currency: 'VND', locale: 'vi' }, uid),
    );
    assert.equal((await sourceOf(id)).applied_hid, hid);
    assert.equal((await planOf(hid))?.tier, 'premium');
  });

  it('deleteHousehold un-applies its sources and applies them to the only other household', async () => {
    const { shared, home, other } = await seedTwoHouseholds();
    const id = await seedSource(shared, { appliedHid: home.hid });
    await recompute(home.hid);

    await callDeleteHousehold(request({ household_id: home.hid }, shared, { authTime: nowSeconds() }));

    assert.equal((await sourceOf(id)).applied_hid, other.hid);
    assert.equal((await planOf(other.hid))?.tier, 'premium');
  });

  it('deleteHousehold merges the changes of two members that share one other household', async () => {
    const a = `a-${uuidv7()}`;
    const b = `b-${uuidv7()}`;
    const doomed = await seedHousehold({
      owner: { role: 'owner', uid: a },
      mate: { role: 'editor', uid: b },
    });
    const target = await seedHousehold({
      owner: { role: 'owner' },
      a: { role: 'editor', uid: a },
      b: { role: 'editor', uid: b },
    });
    const sourceA = await seedSource(a, { appliedHid: doomed.hid });
    const sourceB = await seedSource(b, { appliedHid: doomed.hid, tier: 'ai_ultra_plus' });
    await recompute(doomed.hid);

    await callDeleteHousehold(request({ household_id: doomed.hid }, a, { authTime: nowSeconds() }));

    assert.equal((await sourceOf(sourceA)).applied_hid, target.hid);
    assert.equal((await sourceOf(sourceB)).applied_hid, target.hid);
    const plan = (await planOf(target.hid))!;
    assert.equal(plan.tier, 'ai_ultra_plus');
    assert.deepEqual(
      (plan.sources as DocumentData[]).map((one) => one.owner_uid as string).sort(),
      [a, b].sort(),
    );
  });

  it('deleteHousehold writes no server/plan for the household that goes away', async () => {
    const { shared, home } = await seedTwoHouseholds();
    await seedSource(shared, { appliedHid: home.hid });
    await callDeleteHousehold(request({ household_id: home.hid }, shared, { authTime: nowSeconds() }));
    assert.equal(await planOf(home.hid), undefined);
  });

  it('redeemInvite as an editor applies the unapplied source to the joined household', async () => {
    const uid = `joiner-${uuidv7()}`;
    const id = await seedSource(uid);
    const invite = await seedInvite('editor');
    await callRedeemInvite(request({ code: invite.code, join: true }, uid));
    assert.equal((await sourceOf(id)).applied_hid, invite.hid);
    assert.equal((await planOf(invite.hid))?.tier, 'premium');
  });

  it('redeemInvite as a viewer applies nothing', async () => {
    const uid = `joiner-${uuidv7()}`;
    const id = await seedSource(uid);
    const invite = await seedInvite('viewer');
    await callRedeemInvite(request({ code: invite.code, join: true }, uid));
    assert.equal((await sourceOf(id)).applied_hid, null);
    assert.equal(await planOf(invite.hid), undefined);
  });

  it('transferOwnership applies the source of a viewer who becomes the owner', async () => {
    const viewer = `viewer-${uuidv7()}`;
    const house = await seedHousehold({ owner: { role: 'owner' }, viewer: { role: 'viewer', uid: viewer } });
    const id = await seedSource(viewer);
    await callTransfer(request({ household_id: house.hid, member_uid: viewer }, house.uids.owner));
    assert.equal((await sourceOf(id)).applied_hid, house.hid);
    assert.equal((await planOf(house.hid))?.tier, 'premium');
  });

  it('deleteAccount un-applies every source and recomputes the households that live on', async () => {
    const uid = `me-${uuidv7()}`;
    await getAuth().createUser({ uid });
    const mate = `mate-${uuidv7()}`;
    const house = await seedHousehold({
      owner: { role: 'owner', uid: mate },
      me: { role: 'editor', uid },
    });
    const id = await seedSource(uid, { appliedHid: house.hid });
    const other = await seedSource(mate, { appliedHid: house.hid, expiresInDays: 5 });
    await recompute(house.hid);

    await callDeleteAccount(request({ new_owners: {} }, uid, { authTime: nowSeconds() }));

    const source = await sourceOf(id);
    assert.equal(source.applied_hid, null);
    assert.equal((await sourceOf(other)).applied_hid, house.hid);
    const plan = (await planOf(house.hid))!;
    assert.equal(plan.tier, 'premium');
    assert.equal((plan.sources as unknown[]).length, 1);
  });
});

describe('expireEntitlementPlans', () => {
  it('recomputes a household whose source just expired, once, and deletes nothing', async () => {
    const owner = `owner-${uuidv7()}`;
    const house = await seedHousehold({ owner: { role: 'owner', uid: owner } });
    const hid = house.hid;
    const id = await seedSource(owner, { appliedHid: hid, expiresInDays: 1 });
    await recompute(hid);
    assert.equal((await planOf(hid))?.tier, 'premium');

    const later = new Date(Date.now() + 2 * DAY_MS);
    assert.ok((await expireEntitlementPlans(getFirestore(), later)) >= 1);
    assert.equal((await planOf(hid))?.tier, 'free');
    assert.equal((await planOf(hid))?.source, null);
    assert.equal((await sourceOf(id)).applied_hid, hid);

    // The summary is right now: the same run writes nothing for it.
    const version = (await getFirestore().doc(`households/${hid}/server/plan`).get()).updateTime;
    await expireEntitlementPlans(getFirestore(), later);
    assert.deepEqual((await getFirestore().doc(`households/${hid}/server/plan`).get()).updateTime, version);
  });

  it('recomputes a household whose source started after the summary was written', async () => {
    const owner = `owner-${uuidv7()}`;
    const house = await seedHousehold({ owner: { role: 'owner', uid: owner } });
    await seedSource(owner, { appliedHid: house.hid, startsInDays: 1 });
    await recompute(house.hid);
    // Not started yet: the summary has no source.
    assert.equal((await planOf(house.hid))?.tier, 'free');

    await expireEntitlementPlans(getFirestore(), new Date(Date.now() + 2 * DAY_MS));

    assert.equal((await planOf(house.hid))?.tier, 'premium');
  });

  it('goes on after a household fails, and logs the count only', async () => {
    const owner = `owner-${uuidv7()}`;
    const house = await seedHousehold({ owner: { role: 'owner', uid: owner } });
    await seedSource(owner, { appliedHid: house.hid, expiresInDays: 1 });
    await recompute(house.hid);
    // An applied_hid that is not a document ID makes that household fail.
    await seedSource(owner, { appliedHid: 'bad/id', expiresInDays: 1 });
    const logs: CommandLogEntry[] = [];
    const write = mock.method(commandLog, 'write', (entry: CommandLogEntry) => {
      logs.push(entry);
    });
    try {
      await expireEntitlementPlans(getFirestore(), new Date(Date.now() + 2 * DAY_MS));
    } finally {
      write.mock.restore();
    }

    assert.equal((await planOf(house.hid))?.tier, 'free');
    const failure = logs.find((entry) => entry.failed_count !== undefined);
    assert.equal(failure?.failed_count, 1);
    assert.equal(failure?.command, 'expireEntitlements');
    assert.deepEqual(Object.keys(failure ?? {}).sort(), ['command', 'failed_count', 'message', 'severity']);
  });

  it('leaves a household whose source has not expired', async () => {
    const owner = `owner-${uuidv7()}`;
    const house = await seedHousehold({ owner: { role: 'owner', uid: owner } });
    await seedSource(owner, { appliedHid: house.hid, expiresInDays: 10 });
    await recompute(house.hid);
    await expireEntitlementPlans(getFirestore(), new Date());
    assert.equal((await planOf(house.hid))?.tier, 'premium');
  });
});
