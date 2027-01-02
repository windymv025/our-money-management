// Tests of the `removeMember` Command (Story 2.7) on the Firestore Emulator,
// called through firebase-functions-test like the other Command tests.
// Every test seeds its own household and uids (support/members.ts).
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { randomInt } from 'node:crypto';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { commandLog, type CommandLogEntry } from '../src/command/logger.ts';
import { leaveHousehold } from '../src/commands/leave_household.ts';
import { redeemInvite } from '../src/commands/redeem_invite.ts';
import { parseRemoveMemberRequest, removeMember } from '../src/commands/remove_member.ts';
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
const callRemove = testEnv.wrap(removeMember);
const callLeave = testEnv.wrap(leaveHousehold);
const callRedeem = testEnv.wrap(redeemInvite);

const CODE_ALPHABET = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

let logs: CommandLogEntry[] = [];

function remove(seeded: SeededHousehold, caller: string, target: string): Promise<unknown> {
  return callRemove(request({ household_id: seeded.hid, member_uid: target }, caller));
}

/** A household with an owner, an editor, a viewer and members who left or were removed. */
function seedFamily(): Promise<SeededHousehold> {
  return seedHousehold({
    owner: { role: 'owner' },
    editor: { role: 'editor' },
    viewer: { role: 'viewer' },
    left: { role: 'editor', status: 'left' },
    removed: { role: 'viewer', status: 'removed' },
  });
}

/** Seeds the private zone of every member of [seeded]. */
async function seedPrivateZones(seeded: SeededHousehold): Promise<void> {
  for (const membershipId of Object.values(seeded.membershipIds)) {
    await seedPrivateZone(seeded.hid, membershipId);
  }
}

/** The documents of every private zone of [seeded], by member name. */
async function zonesOf(seeded: SeededHousehold): Promise<Record<string, string[]>> {
  const zones: Record<string, string[]> = {};
  for (const [name, membershipId] of Object.entries(seeded.membershipIds)) {
    zones[name] = await privateZoneDocs(seeded.hid, membershipId);
  }
  return zones;
}

/** The update times of the household and of every member and membership of [seeded]. */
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
 * Expects [call], started only after the state is read, to fail with
 * [code], leaving the household, every member, membership and private zone
 * as they were, with one `failed` audit row for [caller].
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
  assert.equal(rows[0]!.command, 'removeMember');
  assert.equal(rows[0]!.result, 'failed');
  assert.equal(rows[0]!.failure_code, code);
  assert.deepEqual(rows[0]!.target_ids, []);
  assertNoNames(rows);
  assertNoNames(logs);
}

/** A random invite code, as the owner's app makes one. */
function newCode(): string {
  let code = '';
  for (let i = 0; i < 28; i++) code += CODE_ALPHABET[randomInt(CODE_ALPHABET.length)];
  return code;
}

/** Seeds an editor invite of [seeded] made by its owner; returns its code. */
async function seedInvite(seeded: SeededHousehold): Promise<string> {
  const id = uuidv7();
  const code = newCode();
  const now = Timestamp.now();
  await householdDoc(seeded.hid)
    .collection('invites')
    .doc(id)
    .set({ id, code, role: 'editor', created_by: seeded.uids.owner, created_at: now, server_updated_at: now });
  return code;
}

describe('removeMember', () => {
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

  it('purges the profile linked to the removed member, its items and weights; others stay (Story 23.4)', async () => {
    const seeded = await seedFamily();
    const owner = seeded.uids.owner!;
    const mine = await seedNutritionProfile(seeded.hid, seeded.membershipIds.viewer);
    const unlinked = await seedNutritionProfile(seeded.hid, undefined);
    const others = await seedNutritionProfile(seeded.hid, seeded.membershipIds.editor);

    assert.deepEqual(await remove(seeded, owner, seeded.uids.viewer!), {});

    assert.deepEqual(await existingPaths([mine.profilePath, ...mine.itemPaths, ...mine.weightPaths]), []);
    assert.equal((await existingPaths([unlinked.profilePath, ...unlinked.itemPaths, ...unlinked.weightPaths])).length, 5);
    assert.equal((await existingPaths([others.profilePath, ...others.itemPaths, ...others.weightPaths])).length, 5);
    const job = (await purgeJobRef(getFirestore(), seeded.hid, mine.profileId).get()).data()!;
    assert.equal(job.status, 'done');
    const rows = await auditRowsOf(owner);
    assert.ok(!JSON.stringify(rows).includes(SEED_PROFILE_NAME));
    assert.ok(!JSON.stringify(logs).includes(SEED_PROFILE_NAME));
  });

  describe('by the owner', () => {
    for (const name of ['editor', 'viewer'] as const) {
      it(`removes a ${name}: removed, membership ended, their private zone deleted`, async () => {
        const seeded = await seedFamily();
        await seedPrivateZones(seeded);
        const owner = seeded.uids.owner!;
        const target = seeded.uids[name]!;
        const membershipId = seeded.membershipIds[name]!;
        const previous = (await memberOf(seeded.hid, target))!;
        const previousMembership = (await membershipOf(seeded.hid, membershipId))!;
        const zonesBefore = await zonesOf(seeded);
        assert.equal(zonesBefore[name]!.length, 10);

        assert.deepEqual(await remove(seeded, owner, target), {});

        const member = (await memberOf(seeded.hid, target))!;
        assert.equal(member.status, 'removed');
        assert.ok(member.ended_at instanceof Timestamp);
        assert.ok(member.server_updated_at instanceof Timestamp);
        // role, display_name and membership_id stay; the document is kept.
        assert.deepEqual(without(member, 'status', 'ended_at', 'server_updated_at'), without(previous, 'status'));
        assert.equal(member.display_name, previous.display_name);

        const membership = (await membershipOf(seeded.hid, membershipId))!;
        assert.equal(membership.status, 'removed');
        assert.ok(membership.ended_at instanceof Timestamp);
        assert.ok(membership.server_updated_at instanceof Timestamp);
        assert.deepEqual(
          without(membership, 'status', 'ended_at', 'server_updated_at'),
          without(previousMembership, 'status'),
        );

        // Only the target's private zone is gone.
        const zones = await zonesOf(seeded);
        assert.deepEqual(zones[name], []);
        for (const other of Object.keys(seeded.membershipIds)) {
          if (other !== name) assert.deepEqual(zones[other], zonesBefore[other]);
        }

        const rows = await auditRowsOf(owner);
        assert.equal(rows.length, 1);
        assert.equal(rows[0]!.command, 'removeMember');
        assert.equal(rows[0]!.result, 'succeeded');
        assert.equal(rows[0]!.household_id, seeded.hid);
        const targets = rows[0]!.target_ids as string[];
        assert.ok(targets.includes(target));
        assert.ok(targets.includes(membershipId));
        assertNoNames(rows);
        assertNoNames(logs);
        assert.equal(logs.length, 1);
        assert.equal(logs[0]!.message, 'command_succeeded');
      });
    }

    it("deletes the removed member's note suggestions for the household only (Story 3.15)", async () => {
      const seeded = await seedFamily();
      const owner = seeded.uids.owner!;
      const target = seeded.uids.editor!;
      const otherHousehold = uuidv7();
      await seedNoteSuggestion(target, seeded.hid, 'Học phí Bin');
      await seedNoteSuggestion(target, seeded.hid, 'Đi chợ');
      const kept = await seedNoteSuggestion(target, otherHousehold, 'Đi chợ');
      const ownerSuggestions = [await seedNoteSuggestion(owner, seeded.hid, 'Đi chợ')];

      assert.deepEqual(await remove(seeded, owner, target), {});

      assert.deepEqual(await noteSuggestionDocs(target), [kept]);
      assert.deepEqual(await noteSuggestionDocs(owner), ownerSuggestions);
      const rows = await auditRowsOf(owner);
      assert.equal(rows.length, 1);
      assert.equal(rows[0]!.result, 'succeeded');
      // The audit row and logs hold IDs only, never a note.
      assert.ok(!JSON.stringify(rows).includes('Học phí'));
      assert.ok(!JSON.stringify(logs).includes('Học phí'));
    });

    it('removes a member who has no private zone and no membership document', async () => {
      const seeded = await seedFamily();
      const membershipId = seeded.membershipIds.editor!;
      await householdDoc(seeded.hid).collection('memberships').doc(membershipId).delete();

      await remove(seeded, seeded.uids.owner!, seeded.uids.editor!);

      assert.equal((await memberOf(seeded.hid, seeded.uids.editor!))!.status, 'removed');
      assert.equal(await membershipOf(seeded.hid, membershipId), undefined);
    });

    it('the removed member is refused afterwards: leaveHousehold permission-denied', async () => {
      const seeded = await seedFamily();
      await remove(seeded, seeded.uids.owner!, seeded.uids.editor!);
      await assert.rejects(callLeave(request({ household_id: seeded.hid }, seeded.uids.editor)), {
        code: 'permission-denied',
      });
      assert.equal((await memberOf(seeded.hid, seeded.uids.editor!))!.status, 'removed');
    });

    it('a removal and the target leaving at the same time: exactly one succeeds', async () => {
      const seeded = await seedFamily();
      await seedPrivateZones(seeded);
      const target = seeded.uids.editor!;

      const results = await Promise.allSettled([
        remove(seeded, seeded.uids.owner!, target),
        callLeave(request({ household_id: seeded.hid }, target)),
      ]);
      const removal = results[0];
      const leaving = results[1];

      assert.equal(results.filter((result) => result.status === 'fulfilled').length, 1);
      const status = (await memberOf(seeded.hid, target))!.status as string;
      if (removal.status === 'fulfilled') {
        assert.equal(status, 'removed');
        assert.equal(((leaving as PromiseRejectedResult).reason as { code?: string }).code, 'permission-denied');
      } else {
        assert.equal(status, 'left');
        assert.equal((removal.reason as { code?: string }).code, 'not-found');
      }
      assert.equal((await membershipOf(seeded.hid, seeded.membershipIds.editor!))!.status, status);
      assert.deepEqual(await privateZoneDocs(seeded.hid, seeded.membershipIds.editor!), []);
    });

    it('joining again with a new invite: a new membership_id, the name kept, no old private zone', async () => {
      const seeded = await seedFamily();
      await seedPrivateZones(seeded);
      const target = seeded.uids.editor!;
      const oldMembershipId = seeded.membershipIds.editor!;
      const name = (await memberOf(seeded.hid, target))!.display_name as string;
      await remove(seeded, seeded.uids.owner!, target);

      const code = await seedInvite(seeded);
      const answer = (await callRedeem(request({ code, join: true }, target))) as { status: string };
      assert.equal(answer.status, 'joined');

      const member = (await memberOf(seeded.hid, target))!;
      assert.equal(member.status, 'active');
      assert.equal(member.display_name, name);
      assert.equal(typeof member.membership_id, 'string');
      assert.notEqual(member.membership_id, oldMembershipId);
      assert.deepEqual(member.past_membership_ids, [oldMembershipId]);
      assert.equal(member.ended_at, undefined);
      assert.deepEqual(await privateZoneDocs(seeded.hid, oldMembershipId), []);
      assert.deepEqual(await privateZoneDocs(seeded.hid, member.membership_id as string), []);
      assert.equal((await membershipOf(seeded.hid, oldMembershipId))!.status, 'removed');
      assert.equal((await membershipOf(seeded.hid, member.membership_id as string))!.status, 'active');
    });
  });

  describe('a caller who may not manage members', () => {
    for (const name of ['editor', 'viewer'] as const) {
      it(`${name}: permission-denied, nothing written`, async () => {
        const seeded = await seedFamily();
        await seedPrivateZones(seeded);
        const caller = seeded.uids[name]!;
        const target = name === 'viewer' ? seeded.uids.editor! : seeded.uids.viewer!;
        await assertRefused(() => remove(seeded, caller, target), 'permission-denied', seeded, caller);
      });
    }

    it('a locked editor: permission-denied', async () => {
      const seeded = await seedHousehold({
        owner: { role: 'owner' },
        locked: { role: 'editor', writeLocked: true },
        viewer: { role: 'viewer' },
      });
      await assertRefused(
        () => remove(seeded, seeded.uids.locked!, seeded.uids.viewer!),
        'permission-denied',
        seeded,
        seeded.uids.locked!,
      );
    });

    it('not a member: permission-denied', async () => {
      const seeded = await seedFamily();
      const stranger = `stranger-${uuidv7()}`;
      await assertRefused(() => remove(seeded, stranger, seeded.uids.editor!), 'permission-denied', seeded, stranger);
    });

    it('an owner who was removed: permission-denied', async () => {
      const seeded = await seedHousehold({
        owner: { role: 'owner', status: 'removed' },
        editor: { role: 'editor' },
      });
      await assertRefused(
        () => remove(seeded, seeded.uids.owner!, seeded.uids.editor!),
        'permission-denied',
        seeded,
        seeded.uids.owner!,
      );
    });

    it('the owner of a deleted household: permission-denied', async () => {
      const seeded = await seedHousehold(
        { owner: { role: 'owner' }, editor: { role: 'editor' } },
        { deleted_at: Timestamp.now() },
      );
      await assertRefused(
        () => remove(seeded, seeded.uids.owner!, seeded.uids.editor!),
        'permission-denied',
        seeded,
        seeded.uids.owner!,
      );
    });
  });

  describe('the target', () => {
    for (const name of ['left', 'removed'] as const) {
      it(`a member who ${name === 'left' ? 'left' : 'was removed'}: not-found`, async () => {
        const seeded = await seedFamily();
        await seedPrivateZones(seeded);
        await assertRefused(() => remove(seeded, seeded.uids.owner!, seeded.uids[name]!), 'not-found', seeded, seeded.uids.owner!);
      });
    }

    it('an unknown uid: not-found', async () => {
      const seeded = await seedFamily();
      const unknown = `unknown-${uuidv7()}`;
      await assertRefused(() => remove(seeded, seeded.uids.owner!, unknown), 'not-found', seeded, seeded.uids.owner!);
      assert.equal(await memberOf(seeded.hid, unknown), undefined);
    });

    it('the caller: failed-precondition', async () => {
      const seeded = await seedFamily();
      await seedPrivateZones(seeded);
      const owner = seeded.uids.owner!;
      await assertRefused(() => remove(seeded, owner, owner), 'failed-precondition', seeded, owner);
    });

    it('an owner: failed-precondition', async () => {
      const seeded = await seedHousehold({ owner: { role: 'owner' }, other: { role: 'owner' } });
      await assertRefused(
        () => remove(seeded, seeded.uids.owner!, seeded.uids.other!),
        'failed-precondition',
        seeded,
        seeded.uids.owner!,
      );
    });
  });

  describe('wrong data', () => {
    const hid = uuidv7();
    const cases: [string, unknown][] = [
      ['a missing member_uid', { household_id: hid }],
      ['a missing household_id', { member_uid: 'u1' }],
      ['an extra key', { household_id: hid, member_uid: 'u1', status: 'removed' }],
      ['an empty member_uid', { household_id: hid, member_uid: '' }],
      ['a member_uid with /', { household_id: hid, member_uid: 'a/b' }],
      ['a member_uid of 129 characters', { household_id: hid, member_uid: 'u'.repeat(129) }],
      ['a member_uid that is not a string', { household_id: hid, member_uid: 7 }],
      ['a household_id that is not a UUID v7', { household_id: '019a0000-0000-4000-8000-000000000001', member_uid: 'u1' }],
      ['an upper-case household_id', { household_id: hid.toUpperCase(), member_uid: 'u1' }],
      ['an array', [{ household_id: hid, member_uid: 'u1' }]],
      ['no data', null],
    ];

    for (const [label, data] of cases) {
      it(`refuses ${label} with invalid-argument`, async () => {
        const caller = `caller-${uuidv7()}`;
        await assert.rejects(callRemove(request(data, caller)), {
          code: 'invalid-argument',
          message: 'Invalid member removal request.',
        });
        const rows = await auditRowsOf(caller);
        assert.equal(rows.length, 1);
        assert.equal(rows[0]!.failure_code, 'invalid-argument');
      });
    }

    it('accepts a member_uid of 128 characters', () => {
      assert.equal(parseRemoveMemberRequest({ household_id: hid, member_uid: 'u'.repeat(128) }).memberUid.length, 128);
    });
  });

  it('refuses a caller who is not signed in, before any work', async () => {
    const seeded = await seedFamily();
    await assert.rejects(callRemove(request({ household_id: seeded.hid, member_uid: seeded.uids.editor! })), {
      code: 'unauthenticated',
    });
    assert.equal((await memberOf(seeded.hid, seeded.uids.editor!))!.status, 'active');
    assert.equal(logs.length, 1);
    assert.equal(logs[0]!.message, 'command_rejected');
  });
});
