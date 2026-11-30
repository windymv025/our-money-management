// Tests of the `changeRole` Command (Story 2.6) on the Firestore Emulator,
// called through firebase-functions-test like the other Command tests. Every
// test seeds its own household and uids (support/members.ts).
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { Timestamp } from 'firebase-admin/firestore';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { commandLog, type CommandLogEntry } from '../src/command/logger.ts';
import { changeRole, parseChangeRoleRequest } from '../src/commands/change_role.ts';
import {
  assertNoNames,
  auditRowsOf,
  memberOf,
  memberVersion,
  request,
  seedHousehold,
  without,
  type SeededHousehold,
} from './support/members.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callChangeRole = testEnv.wrap(changeRole);

let logs: CommandLogEntry[] = [];

function change(seeded: SeededHousehold, caller: string, target: string, role: string): Promise<unknown> {
  return callChangeRole(request({ household_id: seeded.hid, member_uid: target, role }, caller));
}

/** A household with an owner, an editor, a viewer, a locked editor and members who left or were removed. */
function seedFamily(): Promise<SeededHousehold> {
  return seedHousehold({
    owner: { role: 'owner' },
    editor: { role: 'editor' },
    viewer: { role: 'viewer' },
    locked: { role: 'editor', writeLocked: true },
    left: { role: 'editor', status: 'left' },
    removed: { role: 'viewer', status: 'removed' },
  });
}

/**
 * Expects [call], started only after the state is read, to fail with
 * [code]: one `failed` audit row with no target, and the member [target]
 * unchanged.
 */
async function assertRefused(
  call: () => Promise<unknown>,
  code: string,
  seeded: SeededHousehold,
  caller: string,
  target: string,
): Promise<void> {
  const before = await memberVersion(seeded.hid, target);
  await assert.rejects(call(), { code });
  assert.equal(await memberVersion(seeded.hid, target), before);
  const rows = await auditRowsOf(caller);
  assert.equal(rows.length, 1);
  assert.equal(rows[0]!.command, 'changeRole');
  assert.equal(rows[0]!.result, 'failed');
  assert.equal(rows[0]!.failure_code, code);
  assert.deepEqual(rows[0]!.target_ids, []);
  assertNoNames(rows);
  assertNoNames(logs);
}

describe('changeRole', () => {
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
    it('makes an editor a viewer: only role and server_updated_at change, one succeeded audit row', async () => {
      const seeded = await seedFamily();
      const owner = seeded.uids.owner!;
      const editor = seeded.uids.editor!;
      const previous = (await memberOf(seeded.hid, editor))!;

      const answer = await change(seeded, owner, editor, 'viewer');

      assert.deepEqual(answer, {});
      const member = (await memberOf(seeded.hid, editor))!;
      assert.equal(member.role, 'viewer');
      assert.ok(member.server_updated_at instanceof Timestamp);
      assert.deepEqual(without(member, 'role', 'server_updated_at'), without(previous, 'role'));

      const rows = await auditRowsOf(owner);
      assert.equal(rows.length, 1);
      assert.equal(rows[0]!.command, 'changeRole');
      assert.equal(rows[0]!.result, 'succeeded');
      assert.equal(rows[0]!.household_id, seeded.hid);
      assert.deepEqual(rows[0]!.target_ids, [editor]);
      assertNoNames(rows);
      assertNoNames(logs);
      assert.equal(logs.length, 1);
      assert.equal(logs[0]!.message, 'command_succeeded');
    });

    it('makes a viewer an editor', async () => {
      const seeded = await seedFamily();
      await change(seeded, seeded.uids.owner!, seeded.uids.viewer!, 'editor');
      assert.equal((await memberOf(seeded.hid, seeded.uids.viewer!))!.role, 'editor');
    });

    it('keeps write_locked of a locked editor made a viewer', async () => {
      const seeded = await seedFamily();
      await change(seeded, seeded.uids.owner!, seeded.uids.locked!, 'viewer');
      const member = (await memberOf(seeded.hid, seeded.uids.locked!))!;
      assert.equal(member.role, 'viewer');
      assert.equal(member.write_locked, true);
    });

    it('the same role succeeds and leaves the member unwritten', async () => {
      const seeded = await seedFamily();
      const owner = seeded.uids.owner!;
      const editor = seeded.uids.editor!;
      const before = await memberVersion(seeded.hid, editor);

      assert.deepEqual(await change(seeded, owner, editor, 'editor'), {});

      assert.equal(await memberVersion(seeded.hid, editor), before);
      assert.equal((await memberOf(seeded.hid, editor))!.server_updated_at, undefined);
      const rows = await auditRowsOf(owner);
      assert.equal(rows.length, 1);
      assert.equal(rows[0]!.result, 'succeeded');
      assert.deepEqual(rows[0]!.target_ids, []);
    });
  });

  describe('a caller who may not manage members', () => {
    for (const name of ['editor', 'viewer', 'locked'] as const) {
      it(`${name}: permission-denied, nothing written`, async () => {
        const seeded = await seedFamily();
        const caller = seeded.uids[name]!;
        const target = name === 'viewer' ? seeded.uids.editor! : seeded.uids.viewer!;
        await assertRefused(() => change(seeded, caller, target, 'editor'), 'permission-denied', seeded, caller, target);
      });
    }

    it('not a member: permission-denied', async () => {
      const seeded = await seedFamily();
      const stranger = `stranger-${uuidv7()}`;
      await assertRefused(
        () => change(seeded, stranger, seeded.uids.editor!, 'viewer'),
        'permission-denied',
        seeded,
        stranger,
        seeded.uids.editor!,
      );
    });

    it('an owner who left: permission-denied', async () => {
      const seeded = await seedHousehold({ owner: { role: 'owner', status: 'left' }, editor: { role: 'editor' } });
      await assertRefused(
        () => change(seeded, seeded.uids.owner!, seeded.uids.editor!, 'viewer'),
        'permission-denied',
        seeded,
        seeded.uids.owner!,
        seeded.uids.editor!,
      );
    });

    it('the owner of a deleted household: permission-denied', async () => {
      const seeded = await seedHousehold(
        { owner: { role: 'owner' }, editor: { role: 'editor' } },
        { deleted_at: Timestamp.now() },
      );
      await assertRefused(
        () => change(seeded, seeded.uids.owner!, seeded.uids.editor!, 'viewer'),
        'permission-denied',
        seeded,
        seeded.uids.owner!,
        seeded.uids.editor!,
      );
    });

    it('a household that does not exist: permission-denied', async () => {
      const seeded = await seedFamily();
      const caller = seeded.uids.owner!;
      await assert.rejects(
        callChangeRole(request({ household_id: uuidv7(), member_uid: seeded.uids.editor!, role: 'viewer' }, caller)),
        { code: 'permission-denied' },
      );
    });
  });

  describe('the target', () => {
    for (const name of ['left', 'removed'] as const) {
      it(`a member who ${name === 'left' ? 'left' : 'was removed'}: not-found`, async () => {
        const seeded = await seedFamily();
        const owner = seeded.uids.owner!;
        await assertRefused(() => change(seeded, owner, seeded.uids[name]!, 'editor'), 'not-found', seeded, owner, seeded.uids[name]!);
      });
    }

    it('an unknown uid: not-found, and no member is created', async () => {
      const seeded = await seedFamily();
      const owner = seeded.uids.owner!;
      const unknown = `unknown-${uuidv7()}`;
      await assertRefused(() => change(seeded, owner, unknown, 'viewer'), 'not-found', seeded, owner, unknown);
      assert.equal(await memberOf(seeded.hid, unknown), undefined);
    });

    it('the caller: failed-precondition', async () => {
      const seeded = await seedFamily();
      const owner = seeded.uids.owner!;
      await assertRefused(() => change(seeded, owner, owner, 'editor'), 'failed-precondition', seeded, owner, owner);
      assert.equal((await memberOf(seeded.hid, owner))!.role, 'owner');
    });

    it('another owner: failed-precondition', async () => {
      const seeded = await seedHousehold({ owner: { role: 'owner' }, other: { role: 'owner' } });
      const owner = seeded.uids.owner!;
      const other = seeded.uids.other!;
      await assertRefused(() => change(seeded, owner, other, 'viewer'), 'failed-precondition', seeded, owner, other);
      assert.equal((await memberOf(seeded.hid, other))!.role, 'owner');
    });
  });

  describe('wrong data', () => {
    const hid = uuidv7();
    const cases: [string, unknown][] = [
      ['a missing role', { household_id: hid, member_uid: 'u1' }],
      ['a missing member_uid', { household_id: hid, role: 'viewer' }],
      ['a missing household_id', { member_uid: 'u1', role: 'viewer' }],
      ['an extra key', { household_id: hid, member_uid: 'u1', role: 'viewer', write_locked: false }],
      ['role owner', { household_id: hid, member_uid: 'u1', role: 'owner' }],
      ['an unknown role', { household_id: hid, member_uid: 'u1', role: 'admin' }],
      ['an empty member_uid', { household_id: hid, member_uid: '', role: 'viewer' }],
      ['a member_uid with /', { household_id: hid, member_uid: 'a/b', role: 'viewer' }],
      ['a member_uid of 129 characters', { household_id: hid, member_uid: 'u'.repeat(129), role: 'viewer' }],
      ['a member_uid that is not a string', { household_id: hid, member_uid: 42, role: 'viewer' }],
      ['a household_id that is not a UUID v7', { household_id: 'not-a-uuid', member_uid: 'u1', role: 'viewer' }],
      ['a household_id in upper case', { household_id: hid.toUpperCase(), member_uid: 'u1', role: 'viewer' }],
      ['an array', [{ household_id: hid, member_uid: 'u1', role: 'viewer' }]],
      ['no data', null],
    ];

    for (const [label, data] of cases) {
      it(`refuses ${label} with invalid-argument`, async () => {
        const caller = `caller-${uuidv7()}`;
        await assert.rejects(callChangeRole(request(data, caller)), {
          code: 'invalid-argument',
          message: 'Invalid role change request.',
        });
        const rows = await auditRowsOf(caller);
        assert.equal(rows.length, 1);
        assert.equal(rows[0]!.failure_code, 'invalid-argument');
        assert.equal(rows[0]!.household_id, undefined);
      });
    }

    it('accepts a member_uid of 128 characters', () => {
      assert.equal(parseChangeRoleRequest({ household_id: hid, member_uid: 'u'.repeat(128), role: 'editor' }).memberUid.length, 128);
    });
  });

  it('refuses a caller who is not signed in, before any work', async () => {
    const seeded = await seedFamily();
    const before = await memberVersion(seeded.hid, seeded.uids.editor!);
    await assert.rejects(
      callChangeRole(request({ household_id: seeded.hid, member_uid: seeded.uids.editor!, role: 'viewer' })),
      { code: 'unauthenticated' },
    );
    assert.equal(await memberVersion(seeded.hid, seeded.uids.editor!), before);
    assert.equal(logs.length, 1);
    assert.equal(logs[0]!.message, 'command_rejected');
  });
});
