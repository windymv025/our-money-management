// Tests of the `transferOwnership` Command (Story 2.6) on the Firestore
// Emulator, called through firebase-functions-test like the other Command
// tests. Every test seeds its own household and uids (support/members.ts).
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { Timestamp, type DocumentData } from 'firebase-admin/firestore';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { commandLog, type CommandLogEntry } from '../src/command/logger.ts';
import { changeRole } from '../src/commands/change_role.ts';
import { parseTransferOwnershipRequest, transferOwnership } from '../src/commands/transfer_ownership.ts';
import {
  assertNoNames,
  auditRowsOf,
  householdDoc,
  memberOf,
  memberVersion,
  request,
  seedHousehold,
  without,
  type SeededHousehold,
} from './support/members.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callTransfer = testEnv.wrap(transferOwnership);
const callChangeRole = testEnv.wrap(changeRole);

let logs: CommandLogEntry[] = [];

function transfer(seeded: SeededHousehold, caller: string, target: string): Promise<unknown> {
  return callTransfer(request({ household_id: seeded.hid, member_uid: target }, caller));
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

async function householdOf(seeded: SeededHousehold): Promise<DocumentData> {
  return (await householdDoc(seeded.hid).get()).data()!;
}

/** The uids of the active owners of [seeded]. */
async function ownersOf(seeded: SeededHousehold): Promise<string[]> {
  const snapshot = await householdDoc(seeded.hid).collection('members').where('role', '==', 'owner').get();
  return snapshot.docs.filter((doc) => doc.get('status') === 'active').map((doc) => doc.id);
}

/**
 * Expects [call], started only after the state is read, to fail with
 * [code], leaving the household and every member as they were, with one
 * `failed` audit row for [caller].
 */
async function assertRefused(
  call: () => Promise<unknown>,
  code: string,
  seeded: SeededHousehold,
  caller: string,
): Promise<void> {
  const household = (await householdDoc(seeded.hid).get()).updateTime?.toDate().toISOString();
  const versions = await Promise.all(Object.values(seeded.uids).map((uid) => memberVersion(seeded.hid, uid)));
  await assert.rejects(call(), { code });
  assert.equal((await householdDoc(seeded.hid).get()).updateTime?.toDate().toISOString(), household);
  assert.deepEqual(
    await Promise.all(Object.values(seeded.uids).map((uid) => memberVersion(seeded.hid, uid))),
    versions,
  );
  const rows = await auditRowsOf(caller);
  assert.equal(rows.length, 1);
  assert.equal(rows[0]!.command, 'transferOwnership');
  assert.equal(rows[0]!.result, 'failed');
  assert.equal(rows[0]!.failure_code, code);
  assert.deepEqual(rows[0]!.target_ids, []);
  assertNoNames(rows);
  assertNoNames(logs);
}

describe('transferOwnership', () => {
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

  describe('by the owner', () => {
    for (const name of ['viewer', 'editor'] as const) {
      it(`to a ${name}: they become the owner, the owner an editor, owner_uid follows`, async () => {
        const seeded = await seedFamily();
        const owner = seeded.uids.owner!;
        const target = seeded.uids[name]!;
        const previousOwner = (await memberOf(seeded.hid, owner))!;
        const previousTarget = (await memberOf(seeded.hid, target))!;
        const previousHousehold = await householdOf(seeded);

        assert.deepEqual(await transfer(seeded, owner, target), {});

        const newOwner = (await memberOf(seeded.hid, target))!;
        const oldOwner = (await memberOf(seeded.hid, owner))!;
        const household = await householdOf(seeded);
        assert.equal(newOwner.role, 'owner');
        assert.equal(oldOwner.role, 'editor');
        assert.equal(household.owner_uid, target);
        for (const written of [newOwner, oldOwner, household]) {
          assert.ok(written.server_updated_at instanceof Timestamp);
        }
        // Nothing else changes.
        assert.deepEqual(without(newOwner, 'role', 'server_updated_at'), without(previousTarget, 'role'));
        assert.deepEqual(without(oldOwner, 'role', 'server_updated_at'), without(previousOwner, 'role'));
        assert.deepEqual(without(household, 'owner_uid', 'server_updated_at'), without(previousHousehold, 'owner_uid'));
        assert.deepEqual(await ownersOf(seeded), [target]);

        const rows = await auditRowsOf(owner);
        assert.equal(rows.length, 1);
        assert.equal(rows[0]!.command, 'transferOwnership');
        assert.equal(rows[0]!.result, 'succeeded');
        assert.equal(rows[0]!.household_id, seeded.hid);
        assert.deepEqual([...(rows[0]!.target_ids as string[])].sort(), [owner, target, seeded.hid].sort());
        assertNoNames(rows);
        assertNoNames(logs);
        assert.equal(logs.length, 1);
        assert.equal(logs[0]!.message, 'command_succeeded');
      });
    }

    it('after the transfer, the old owner can no longer change roles: permission-denied', async () => {
      const seeded = await seedFamily();
      const owner = seeded.uids.owner!;
      await transfer(seeded, owner, seeded.uids.editor!);

      await assert.rejects(
        callChangeRole(request({ household_id: seeded.hid, member_uid: seeded.uids.viewer!, role: 'editor' }, owner)),
        { code: 'permission-denied' },
      );
      assert.equal((await memberOf(seeded.hid, seeded.uids.viewer!))!.role, 'viewer');
      // The new owner can.
      await callChangeRole(
        request({ household_id: seeded.hid, member_uid: seeded.uids.viewer!, role: 'editor' }, seeded.uids.editor),
      );
      assert.equal((await memberOf(seeded.hid, seeded.uids.viewer!))!.role, 'editor');
    });

    it('two transfers at the same time (A to B, A to C): exactly one succeeds, one owner', async () => {
      const seeded = await seedFamily();
      const owner = seeded.uids.owner!;

      const results = await Promise.allSettled([
        transfer(seeded, owner, seeded.uids.editor!),
        transfer(seeded, owner, seeded.uids.viewer!),
      ]);

      const succeeded = results.filter((result) => result.status === 'fulfilled');
      const refused = results.filter((result) => result.status === 'rejected');
      assert.equal(succeeded.length, 1);
      assert.equal(refused.length, 1);
      assert.equal(((refused[0] as PromiseRejectedResult).reason as { code?: string }).code, 'permission-denied');
      const owners = await ownersOf(seeded);
      assert.equal(owners.length, 1);
      assert.equal((await householdOf(seeded)).owner_uid, owners[0]);
      assert.equal((await memberOf(seeded.hid, owner))!.role, 'editor');
      const loser = owners[0] === seeded.uids.editor ? seeded.uids.viewer! : seeded.uids.editor!;
      const loserRole = loser === seeded.uids.editor ? 'editor' : 'viewer';
      assert.equal((await memberOf(seeded.hid, loser))!.role, loserRole);
    });
  });

  describe('a caller who may not manage members', () => {
    for (const name of ['editor', 'viewer'] as const) {
      it(`${name}: permission-denied, nothing written`, async () => {
        const seeded = await seedFamily();
        const caller = seeded.uids[name]!;
        const target = name === 'viewer' ? seeded.uids.editor! : seeded.uids.viewer!;
        await assertRefused(() => transfer(seeded, caller, target), 'permission-denied', seeded, caller);
      });
    }

    it('a locked editor: permission-denied', async () => {
      const seeded = await seedHousehold({
        owner: { role: 'owner' },
        locked: { role: 'editor', writeLocked: true },
        viewer: { role: 'viewer' },
      });
      await assertRefused(
        () => transfer(seeded, seeded.uids.locked!, seeded.uids.viewer!),
        'permission-denied',
        seeded,
        seeded.uids.locked!,
      );
    });

    it('not a member: permission-denied', async () => {
      const seeded = await seedFamily();
      const stranger = `stranger-${uuidv7()}`;
      await assertRefused(() => transfer(seeded, stranger, seeded.uids.editor!), 'permission-denied', seeded, stranger);
    });

    it('the owner of a deleted household: permission-denied', async () => {
      const seeded = await seedHousehold(
        { owner: { role: 'owner' }, editor: { role: 'editor' } },
        { deleted_at: Timestamp.now() },
      );
      await assertRefused(
        () => transfer(seeded, seeded.uids.owner!, seeded.uids.editor!),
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
        await assertRefused(() => transfer(seeded, seeded.uids.owner!, seeded.uids[name]!), 'not-found', seeded, seeded.uids.owner!);
      });
    }

    it('an unknown uid: not-found', async () => {
      const seeded = await seedFamily();
      const unknown = `unknown-${uuidv7()}`;
      await assertRefused(() => transfer(seeded, seeded.uids.owner!, unknown), 'not-found', seeded, seeded.uids.owner!);
      assert.equal(await memberOf(seeded.hid, unknown), undefined);
    });

    it('the caller: failed-precondition', async () => {
      const seeded = await seedFamily();
      const owner = seeded.uids.owner!;
      await assertRefused(() => transfer(seeded, owner, owner), 'failed-precondition', seeded, owner);
    });

    it('another owner: failed-precondition', async () => {
      const seeded = await seedHousehold({ owner: { role: 'owner' }, other: { role: 'owner' } });
      await assertRefused(
        () => transfer(seeded, seeded.uids.owner!, seeded.uids.other!),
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
      ['an extra key', { household_id: hid, member_uid: 'u1', role: 'owner' }],
      ['an empty member_uid', { household_id: hid, member_uid: '' }],
      ['a member_uid with /', { household_id: hid, member_uid: 'a/b' }],
      ['a member_uid of 129 characters', { household_id: hid, member_uid: 'u'.repeat(129) }],
      ['a member_uid that is not a string', { household_id: hid, member_uid: null }],
      ['a household_id that is not a UUID v7', { household_id: '019a0000-0000-4000-8000-000000000001', member_uid: 'u1' }],
      ['an array', [{ household_id: hid, member_uid: 'u1' }]],
      ['no data', null],
    ];

    for (const [label, data] of cases) {
      it(`refuses ${label} with invalid-argument`, async () => {
        const caller = `caller-${uuidv7()}`;
        await assert.rejects(callTransfer(request(data, caller)), {
          code: 'invalid-argument',
          message: 'Invalid ownership transfer request.',
        });
        const rows = await auditRowsOf(caller);
        assert.equal(rows.length, 1);
        assert.equal(rows[0]!.failure_code, 'invalid-argument');
      });
    }

    it('accepts a member_uid of 128 characters', () => {
      assert.equal(parseTransferOwnershipRequest({ household_id: hid, member_uid: 'u'.repeat(128) }).memberUid.length, 128);
    });
  });

  it('refuses a caller who is not signed in, before any work', async () => {
    const seeded = await seedFamily();
    await assert.rejects(callTransfer(request({ household_id: seeded.hid, member_uid: seeded.uids.editor! })), {
      code: 'unauthenticated',
    });
    assert.equal((await memberOf(seeded.hid, seeded.uids.owner!))!.role, 'owner');
    assert.equal((await householdOf(seeded)).owner_uid, seeded.uids.owner);
    assert.equal(logs.length, 1);
    assert.equal(logs[0]!.message, 'command_rejected');
  });
});
