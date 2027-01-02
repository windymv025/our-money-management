// Tests of the `leaveHousehold` Command (Story 2.7) on the Firestore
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
import { leaveHousehold, parseLeaveHouseholdRequest } from '../src/commands/leave_household.ts';
import { transferOwnership } from '../src/commands/transfer_ownership.ts';
import { purgeJobRef } from '../src/nutrition/purge_profile.ts';
import {
  assertNoNames,
  auditRowsOf,
  existingPaths,
  SEED_PROFILE_NAME,
  seedNutritionProfile,
  householdDoc,
  memberOf,
  membershipOf,
  memberVersion,
  noteSuggestionDocs,
  privateZoneDocs,
  request,
  seedHousehold,
  seedNoteSuggestion,
  seedPrivateZone,
  without,
  type SeededHousehold,
} from './support/members.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callLeave = testEnv.wrap(leaveHousehold);
const callTransfer = testEnv.wrap(transferOwnership);

let logs: CommandLogEntry[] = [];

function leave(seeded: SeededHousehold, caller: string): Promise<unknown> {
  return callLeave(request({ household_id: seeded.hid }, caller));
}

/** A household with an owner, an editor, a locked editor, a viewer and members who left or were removed. */
function seedFamily(): Promise<SeededHousehold> {
  return seedHousehold({
    owner: { role: 'owner' },
    editor: { role: 'editor' },
    locked: { role: 'editor', writeLocked: true },
    viewer: { role: 'viewer' },
    left: { role: 'editor', status: 'left' },
    removed: { role: 'viewer', status: 'removed' },
  });
}

async function seedPrivateZones(seeded: SeededHousehold): Promise<void> {
  for (const membershipId of Object.values(seeded.membershipIds)) {
    await seedPrivateZone(seeded.hid, membershipId);
  }
}

async function zonesOf(seeded: SeededHousehold): Promise<Record<string, string[]>> {
  const zones: Record<string, string[]> = {};
  for (const [name, membershipId] of Object.entries(seeded.membershipIds)) {
    zones[name] = await privateZoneDocs(seeded.hid, membershipId);
  }
  return zones;
}

async function versionsOf(seeded: SeededHousehold): Promise<unknown[]> {
  const household = (await householdDoc(seeded.hid).get()).updateTime?.toDate().toISOString();
  const members = await Promise.all(Object.values(seeded.uids).map((uid) => memberVersion(seeded.hid, uid)));
  const memberships = await Promise.all(
    Object.values(seeded.membershipIds).map(async (id) =>
      (await householdDoc(seeded.hid).collection('memberships').doc(id).get()).updateTime?.toDate().toISOString(),
    ),
  );
  return [household, members, memberships];
}

/**
 * Expects [call] to fail with [code], leaving the household, every member,
 * membership and private zone as they were, with one `failed` audit row
 * for [caller].
 */
async function assertRefused(
  call: () => Promise<unknown>,
  code: string,
  seeded: SeededHousehold,
  caller: string,
): Promise<void> {
  const versions = await versionsOf(seeded);
  const zones = await zonesOf(seeded);
  await assert.rejects(call(), { code });
  assert.deepEqual(await versionsOf(seeded), versions);
  assert.deepEqual(await zonesOf(seeded), zones);
  const rows = await auditRowsOf(caller);
  assert.equal(rows.length, 1);
  assert.equal(rows[0]!.command, 'leaveHousehold');
  assert.equal(rows[0]!.result, 'failed');
  assert.equal(rows[0]!.failure_code, code);
  assert.deepEqual(rows[0]!.target_ids, []);
  assertNoNames(rows);
  assertNoNames(logs);
}

describe('leaveHousehold', () => {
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

  it('purges the profile linked to the member, its items and weights; others stay (Story 23.4)', async () => {
    const seeded = await seedFamily();
    const caller = seeded.uids.viewer!;
    const mine = await seedNutritionProfile(seeded.hid, seeded.membershipIds.viewer);
    const unlinked = await seedNutritionProfile(seeded.hid, undefined);
    const others = await seedNutritionProfile(seeded.hid, seeded.membershipIds.editor);

    assert.deepEqual(await leave(seeded, caller), {});

    assert.deepEqual(await existingPaths([mine.profilePath, ...mine.itemPaths, ...mine.weightPaths]), []);
    assert.equal((await existingPaths([unlinked.profilePath, ...unlinked.itemPaths, ...unlinked.weightPaths])).length, 5);
    assert.equal((await existingPaths([others.profilePath, ...others.itemPaths, ...others.weightPaths])).length, 5);
    const job = (await purgeJobRef(getFirestore(), seeded.hid, mine.profileId).get()).data()!;
    assert.equal(job.status, 'done');
    const rows = await auditRowsOf(caller);
    assert.ok(!JSON.stringify(rows).includes(SEED_PROFILE_NAME));
    assert.ok(!JSON.stringify(logs).includes(SEED_PROFILE_NAME));
  });

  describe('a member who is not the owner', () => {
    for (const name of ['editor', 'locked', 'viewer'] as const) {
      it(`${name === 'locked' ? 'a locked editor' : `a ${name}`} leaves: left, membership ended, private zone deleted`, async () => {
        const seeded = await seedFamily();
        await seedPrivateZones(seeded);
        const caller = seeded.uids[name]!;
        const membershipId = seeded.membershipIds[name]!;
        const previous = (await memberOf(seeded.hid, caller))!;
        const zonesBefore = await zonesOf(seeded);
        assert.equal(zonesBefore[name]!.length, 10);

        assert.deepEqual(await leave(seeded, caller), {});

        const member = (await memberOf(seeded.hid, caller))!;
        assert.equal(member.status, 'left');
        assert.ok(member.ended_at instanceof Timestamp);
        assert.ok(member.server_updated_at instanceof Timestamp);
        assert.deepEqual(without(member, 'status', 'ended_at', 'server_updated_at'), without(previous, 'status'));

        const membership = (await membershipOf(seeded.hid, membershipId))!;
        assert.equal(membership.status, 'left');
        assert.ok(membership.ended_at instanceof Timestamp);
        assert.ok(membership.server_updated_at instanceof Timestamp);

        const zones = await zonesOf(seeded);
        assert.deepEqual(zones[name], []);
        for (const other of Object.keys(seeded.membershipIds)) {
          if (other !== name) assert.deepEqual(zones[other], zonesBefore[other]);
        }

        const rows = await auditRowsOf(caller);
        assert.equal(rows.length, 1);
        assert.equal(rows[0]!.command, 'leaveHousehold');
        assert.equal(rows[0]!.result, 'succeeded');
        assert.equal(rows[0]!.household_id, seeded.hid);
        assert.ok((rows[0]!.target_ids as string[]).includes(caller));
        assertNoNames(rows);
        assertNoNames(logs);
        assert.equal(logs.length, 1);
        assert.equal(logs[0]!.message, 'command_succeeded');
      });
    }

    it("deletes the leaving member's note suggestions for the household only (Story 3.15)", async () => {
      const seeded = await seedFamily();
      const caller = seeded.uids.editor!;
      const owner = seeded.uids.owner!;
      const otherHousehold = uuidv7();
      await seedNoteSuggestion(caller, seeded.hid, 'Học phí Bin');
      const kept = await seedNoteSuggestion(caller, otherHousehold, 'Đi chợ');
      const ownerSuggestions = [await seedNoteSuggestion(owner, seeded.hid, 'Học phí Bin')];

      assert.deepEqual(await leave(seeded, caller), {});

      assert.deepEqual(await noteSuggestionDocs(caller), [kept]);
      assert.deepEqual(await noteSuggestionDocs(owner), ownerSuggestions);
      const rows = await auditRowsOf(caller);
      assert.equal(rows.length, 1);
      assert.equal(rows[0]!.result, 'succeeded');
      assert.ok(!JSON.stringify(rows).includes('Học phí'));
      assert.ok(!JSON.stringify(logs).includes('Học phí'));
    });

    it('leaving twice: the second call is permission-denied', async () => {
      const seeded = await seedFamily();
      const caller = seeded.uids.viewer!;
      await leave(seeded, caller);
      await assert.rejects(leave(seeded, caller), { code: 'permission-denied' });
      assert.equal((await memberOf(seeded.hid, caller))!.status, 'left');
    });

    it('the old owner can leave after transferOwnership', async () => {
      const seeded = await seedFamily();
      await seedPrivateZones(seeded);
      const owner = seeded.uids.owner!;
      await callTransfer(request({ household_id: seeded.hid, member_uid: seeded.uids.editor! }, owner));

      assert.deepEqual(await leave(seeded, owner), {});

      const member = (await memberOf(seeded.hid, owner))!;
      assert.equal(member.status, 'left');
      assert.equal(member.role, 'editor');
      assert.deepEqual(await privateZoneDocs(seeded.hid, seeded.membershipIds.owner!), []);
      assert.equal((await householdDoc(seeded.hid).get()).get('owner_uid'), seeded.uids.editor);
    });
  });

  describe('the owner', () => {
    it('with other members: failed-precondition, nothing written', async () => {
      const seeded = await seedFamily();
      await seedPrivateZones(seeded);
      await assertRefused(() => leave(seeded, seeded.uids.owner!), 'failed-precondition', seeded, seeded.uids.owner!);
    });

    it('alone: failed-precondition, nothing written', async () => {
      const seeded = await seedHousehold({ owner: { role: 'owner' } });
      await seedPrivateZones(seeded);
      await assertRefused(() => leave(seeded, seeded.uids.owner!), 'failed-precondition', seeded, seeded.uids.owner!);
    });
  });

  describe('a caller who is not an active member', () => {
    for (const name of ['left', 'removed'] as const) {
      it(`a member who ${name === 'left' ? 'left' : 'was removed'}: permission-denied`, async () => {
        const seeded = await seedFamily();
        await seedPrivateZones(seeded);
        await assertRefused(() => leave(seeded, seeded.uids[name]!), 'permission-denied', seeded, seeded.uids[name]!);
      });
    }

    it('not a member: permission-denied', async () => {
      const seeded = await seedFamily();
      const stranger = `stranger-${uuidv7()}`;
      await assertRefused(() => leave(seeded, stranger), 'permission-denied', seeded, stranger);
    });

    it('an editor of a deleted household: permission-denied', async () => {
      const seeded = await seedHousehold(
        { owner: { role: 'owner' }, editor: { role: 'editor' } },
        { deleted_at: Timestamp.now() },
      );
      await assertRefused(() => leave(seeded, seeded.uids.editor!), 'permission-denied', seeded, seeded.uids.editor!);
    });
  });

  describe('wrong data', () => {
    const hid = uuidv7();
    const cases: [string, unknown][] = [
      ['a missing household_id', {}],
      ['an extra key', { household_id: hid, member_uid: 'u1' }],
      ['a household_id that is not a UUID v7', { household_id: '019a0000-0000-4000-8000-000000000001' }],
      ['a household_id that is not a string', { household_id: 7 }],
      ['an upper-case household_id', { household_id: hid.toUpperCase() }],
      ['an array', [{ household_id: hid }]],
      ['no data', null],
    ];

    for (const [label, data] of cases) {
      it(`refuses ${label} with invalid-argument`, async () => {
        const caller = `caller-${uuidv7()}`;
        await assert.rejects(callLeave(request(data, caller)), {
          code: 'invalid-argument',
          message: 'Invalid leave request.',
        });
        const rows = await auditRowsOf(caller);
        assert.equal(rows.length, 1);
        assert.equal(rows[0]!.failure_code, 'invalid-argument');
      });
    }

    it('accepts a lowercase UUID v7', () => {
      assert.equal(parseLeaveHouseholdRequest({ household_id: hid }).householdId, hid);
    });
  });

  it('refuses a caller who is not signed in, before any work', async () => {
    const seeded = await seedFamily();
    await assert.rejects(callLeave(request({ household_id: seeded.hid })), { code: 'unauthenticated' });
    assert.equal((await memberOf(seeded.hid, seeded.uids.editor!))!.status, 'active');
    assert.equal(logs.length, 1);
    assert.equal(logs[0]!.message, 'command_rejected');
  });
});
