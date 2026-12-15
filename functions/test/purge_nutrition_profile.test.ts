// Tests of the `purgeNutritionProfile` Command (Story 23.4) on the Firestore
// Emulator, called through firebase-functions-test like the other Command
// tests. Every test seeds its own household and uids (support/members.ts).
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { commandLog, type CommandLogEntry } from '../src/command/logger.ts';
import {
  parsePurgeNutritionProfileRequest,
  purgeNutritionProfile,
} from '../src/commands/purge_nutrition_profile.ts';
import { purgeJobRef, runProfilePurge } from '../src/nutrition/purge_profile.ts';
import {
  assertNoNames,
  auditRowsOf,
  existingPaths,
  request,
  SEED_PROFILE_NAME,
  seedHousehold,
  seedNutritionProfile,
  type SeededHousehold,
} from './support/members.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callPurge = testEnv.wrap(purgeNutritionProfile);

let logs: CommandLogEntry[] = [];

function purge(seeded: SeededHousehold, caller: string, profileId: string): Promise<unknown> {
  return callPurge(request({ household_id: seeded.hid, profile_id: profileId }, caller));
}

function seedFamily(): Promise<SeededHousehold> {
  return seedHousehold({
    owner: { role: 'owner' },
    editor: { role: 'editor' },
    viewer: { role: 'viewer' },
  });
}

function assertNoProfileData(value: unknown): void {
  assertNoNames(value);
  const text = JSON.stringify(value);
  assert.ok(!text.includes(SEED_PROFILE_NAME), 'profile name leaked');
  assert.ok(!text.includes('63.5'), 'weight leaked');
}

function jobOf(seeded: SeededHousehold, profileId: string) {
  return purgeJobRef(getFirestore(), seeded.hid, profileId).get();
}

describe('purgeNutritionProfile', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
  });

  beforeEach(() => {
    logs = [];
    mock.method(commandLog, 'write', (entry: CommandLogEntry) => {
      logs.push(entry);
    });
  });

  afterEach(() => {
    mock.restoreAll();
  });

  after(() => {
    testEnv.cleanup();
  });

  it('parses exactly {household_id, profile_id}', () => {
    const ok = { household_id: uuidv7(), profile_id: uuidv7() };
    assert.deepEqual(parsePurgeNutritionProfileRequest(ok), {
      householdId: ok.household_id,
      profileId: ok.profile_id,
    });
    for (const bad of [null, {}, { ...ok, extra: 1 }, { ...ok, profile_id: 'x' }, { ...ok, household_id: 'x' }]) {
      assert.throws(() => parsePurgeNutritionProfileRequest(bad), { code: 'invalid-argument' });
    }
  });

  it('the owner purges another member profile, its items and weights; other profiles stay', async () => {
    const seeded = await seedFamily();
    const owner = seeded.uids.owner!;
    const target = await seedNutritionProfile(seeded.hid, seeded.membershipIds.viewer);
    const other = await seedNutritionProfile(seeded.hid, seeded.membershipIds.editor);

    assert.deepEqual(await purge(seeded, owner, target.profileId), {});

    assert.deepEqual(await existingPaths([target.profilePath, ...target.itemPaths, ...target.weightPaths]), []);
    assert.equal((await existingPaths([other.profilePath, ...other.itemPaths, ...other.weightPaths])).length, 5);
    const job = (await jobOf(seeded, target.profileId)).data()!;
    assert.equal(job.status, 'done');
    assert.equal(job.kind, 'purge_nutrition');
    assert.equal(job.profile_id, target.profileId);
    assertNoProfileData(job);

    const rows = await auditRowsOf(owner);
    assert.equal(rows.length, 1);
    assert.equal(rows[0]!.command, 'purgeNutritionProfile');
    assert.equal(rows[0]!.result, 'succeeded');
    assertNoProfileData(rows);
    assertNoProfileData(logs);
  });

  it('the profile owner purges their own profile', async () => {
    const seeded = await seedFamily();
    const own = await seedNutritionProfile(seeded.hid, seeded.membershipIds.viewer);
    await purge(seeded, seeded.uids.viewer!, own.profileId);
    assert.deepEqual(await existingPaths([own.profilePath, ...own.itemPaths, ...own.weightPaths]), []);
  });

  it('another member who does not own the profile: permission-denied, nothing written', async () => {
    const seeded = await seedFamily();
    const target = await seedNutritionProfile(seeded.hid, seeded.membershipIds.viewer);
    const caller = seeded.uids.editor!;
    await assert.rejects(purge(seeded, caller, target.profileId), { code: 'permission-denied' });
    assert.equal((await existingPaths([target.profilePath, ...target.itemPaths, ...target.weightPaths])).length, 5);
    assert.equal((await jobOf(seeded, target.profileId)).exists, false);
    const rows = await auditRowsOf(caller);
    assert.equal(rows.length, 1);
    assert.equal(rows[0]!.result, 'failed');
  });

  it('a stranger: permission-denied', async () => {
    const seeded = await seedFamily();
    const target = await seedNutritionProfile(seeded.hid, undefined);
    await assert.rejects(purge(seeded, `stranger-${uuidv7()}`, target.profileId), { code: 'permission-denied' });
    assert.equal((await existingPaths([target.profilePath])).length, 1);
  });

  it('an unknown profile: not-found', async () => {
    const seeded = await seedFamily();
    await assert.rejects(purge(seeded, seeded.uids.owner!, uuidv7()), { code: 'not-found' });
  });

  it('continues a job that stopped: the profile has deleted_at, items are left', async () => {
    const seeded = await seedFamily();
    const owner = seeded.uids.owner!;
    const target = await seedNutritionProfile(seeded.hid, seeded.membershipIds.viewer, 3, 1);
    await getFirestore().doc(target.profilePath).update({ deleted_at: Timestamp.now() });
    await purgeJobRef(getFirestore(), seeded.hid, target.profileId).set({
      kind: 'purge_nutrition',
      household_id: seeded.hid,
      profile_id: target.profileId,
      uid: owner,
      status: 'running',
      created_at: Timestamp.now(),
    });

    await purge(seeded, owner, target.profileId);

    assert.deepEqual(await existingPaths([target.profilePath, ...target.itemPaths, ...target.weightPaths]), []);
    assert.equal((await jobOf(seeded, target.profileId)).data()!.status, 'done');
  });

  it('continues a job whose profile is already gone', async () => {
    const seeded = await seedFamily();
    const owner = seeded.uids.owner!;
    const target = await seedNutritionProfile(seeded.hid, seeded.membershipIds.viewer, 2, 2);
    await getFirestore().doc(target.profilePath).delete();
    await purgeJobRef(getFirestore(), seeded.hid, target.profileId).set({
      kind: 'purge_nutrition',
      household_id: seeded.hid,
      profile_id: target.profileId,
      uid: owner,
      status: 'running',
      created_at: Timestamp.now(),
    });

    await purge(seeded, owner, target.profileId);

    assert.deepEqual(await existingPaths([...target.itemPaths, ...target.weightPaths]), []);
    assert.equal((await jobOf(seeded, target.profileId)).data()!.status, 'done');
  });

  it('a job whose profile is gone is continued only by the owner or its starter', async () => {
    const seeded = await seedFamily();
    const target = await seedNutritionProfile(seeded.hid, seeded.membershipIds.viewer, 1, 1);
    await getFirestore().doc(target.profilePath).delete();
    await purgeJobRef(getFirestore(), seeded.hid, target.profileId).set({
      kind: 'purge_nutrition',
      household_id: seeded.hid,
      profile_id: target.profileId,
      uid: seeded.uids.viewer,
      status: 'running',
      created_at: Timestamp.now(),
    });

    await assert.rejects(purge(seeded, seeded.uids.editor!, target.profileId), { code: 'permission-denied' });
    assert.equal((await existingPaths(target.itemPaths)).length, 1);

    await purge(seeded, seeded.uids.viewer!, target.profileId);
    assert.deepEqual(await existingPaths([...target.itemPaths, ...target.weightPaths]), []);
  });

  it('runProfilePurge deletes more than one batch of items', async () => {
    const seeded = await seedFamily();
    const target = await seedNutritionProfile(seeded.hid, seeded.membershipIds.viewer, 0, 0);
    const items = getFirestore().collection('households').doc(seeded.hid).collection('nutrition_plan_items');
    for (let start = 0; start < 520; start += 260) {
      const batch = getFirestore().batch();
      for (let i = start; i < start + 260; i++) {
        batch.set(items.doc(uuidv7()), { profile_id: target.profileId, n: i });
      }
      await batch.commit();
    }
    await runProfilePurge(getFirestore(), seeded.hid, target.profileId);
    assert.equal((await items.where('profile_id', '==', target.profileId).get()).size, 0);
  });
});
