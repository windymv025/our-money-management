// Tests of the FR-5 permission table on the server (Story 2.2): the table and
// `accessOf` against the shared fixture, then `requireHouseholdPermission` on
// the Firestore Emulator through the test-only `checkHouseholdPermission`
// Command, called with firebase-functions-test like the other Command tests.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp, type DocumentData, type DocumentReference } from 'firebase-admin/firestore';
import type { CallableRequest } from 'firebase-functions/https';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { AUDIT_LOG_COLLECTION } from '../src/command/audit_log.ts';
import {
  accessOf,
  hasPermission,
  HOUSEHOLD_PERMISSIONS,
  HOUSEHOLD_ROLES,
  PERMISSIONS_BY_ACCESS,
  requireHouseholdPermission,
  type HouseholdAccess,
} from '../src/command/household_access.ts';
import type { CommandWrites } from '../src/command/define_command.ts';
import { commandLog } from '../src/command/logger.ts';
import { checkHouseholdPermission } from './support/household_access_command.ts';

/** The FR-5 table shared with the app and the rules tests. */
const fixture = JSON.parse(
  readFileSync(new URL('../../test/fixtures/role_permissions.json', import.meta.url), 'utf8'),
) as { permissions: string[]; access: Record<string, string[]> };

const ACCESSES: readonly HouseholdAccess[] = ['owner', 'editor', 'locked_editor', 'viewer'];

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callCheck = testEnv.wrap(checkHouseholdPermission);

function request(data: unknown, uid: string): CallableRequest {
  const auth = { uid, token: { uid }, rawToken: 'test-token' };
  return { data, auth, rawRequest: {}, acceptsStreaming: false } as unknown as CallableRequest;
}

function check(uid: string, householdId: string, permission: string): Promise<unknown> {
  return callCheck(request({ household_id: householdId, permission }, uid));
}

async function assertDenied(uid: string, householdId: string, permission: string): Promise<void> {
  await assert.rejects(
    check(uid, householdId, permission),
    { code: 'permission-denied', message: 'Not allowed in this household.' },
    `${uid} ${permission} in ${householdId}`,
  );
}

async function auditRowsOf(uid: string): Promise<DocumentData[]> {
  const snapshot = await getFirestore().collection(AUDIT_LOG_COLLECTION).where('uid', '==', uid).get();
  return snapshot.docs.map((doc) => doc.data());
}

/** The update time of every document of [householdId] and its sub-collections. */
async function versionsOf(householdId: string): Promise<Map<string, string>> {
  const household = getFirestore().collection('households').doc(householdId);
  const versions = new Map<string, string>();
  const snapshot = await household.get();
  if (snapshot.exists) versions.set(household.path, snapshot.updateTime!.toDate().toISOString());
  for (const collection of await household.listCollections()) {
    for (const doc of (await collection.get()).docs) {
      versions.set(doc.ref.path, doc.updateTime.toDate().toISOString());
    }
  }
  return versions;
}

describe('the FR-5 table (pure)', () => {
  it('lists the permissions of the fixture, in order', () => {
    assert.deepEqual([...HOUSEHOLD_PERMISSIONS], fixture.permissions);
    assert.deepEqual(Object.keys(PERMISSIONS_BY_ACCESS).sort(), Object.keys(fixture.access).sort());
  });

  for (const access of ACCESSES) {
    for (const permission of HOUSEHOLD_PERMISSIONS) {
      const expected = fixture.access[access]!.includes(permission);
      it(`${access} × ${permission}: ${expected}`, () => {
        assert.equal(hasPermission(access, permission), expected);
      });
    }
  }

  it('an editor does not manage categories', () => {
    assert.equal(hasPermission('editor', 'manage_accounts_and_categories'), false);
  });

  it('accessOf locks only an editor', () => {
    assert.equal(accessOf('owner', false), 'owner');
    assert.equal(accessOf('owner', true), 'owner');
    assert.equal(accessOf('editor', false), 'editor');
    assert.equal(accessOf('editor', true), 'locked_editor');
    assert.equal(accessOf('viewer', false), 'viewer');
    assert.equal(accessOf('viewer', true), 'viewer');
    assert.deepEqual([...HOUSEHOLD_ROLES].sort(), ['editor', 'owner', 'viewer']);
  });
});

describe('requireHouseholdPermission (checkHouseholdPermission on the Emulator)', () => {
  const run = uuidv7();
  const LIVE = uuidv7();
  const DELETED = uuidv7();
  /** A household whose `owner_uid` names its viewer. */
  const FORGED = uuidv7();
  const uidOf = (name: string) => `access-${name}-${run}`;

  /** The members of LIVE: name, role, status, write_locked, and the effective role. */
  const MEMBERS: readonly [string, string, string, boolean, HouseholdAccess | null][] = [
    ['owner', 'owner', 'active', false, 'owner'],
    ['editor', 'editor', 'active', false, 'editor'],
    ['locked_editor', 'editor', 'active', true, 'locked_editor'],
    ['viewer', 'viewer', 'active', false, 'viewer'],
    ['locked_owner', 'owner', 'active', true, 'owner'],
    ['locked_viewer', 'viewer', 'active', true, 'viewer'],
    ['left', 'editor', 'left', false, null],
    ['removed', 'editor', 'removed', false, null],
    ['odd_role', 'boss', 'active', false, null],
  ];

  async function seedHousehold(
    hid: string,
    ownerUid: string,
    deletedAt: Timestamp | null,
    members: readonly (readonly [string, string, string, boolean])[],
  ): Promise<void> {
    const db = getFirestore();
    const household = db.collection('households').doc(hid);
    await household.set({ id: hid, name: 'Nhà Minh', owner_uid: ownerUid, deleted_at: deletedAt });
    for (const [uid, role, status, writeLocked] of members) {
      await household.collection('members').doc(uid).set({
        uid,
        role,
        status,
        membership_id: `m-${uid}`,
        write_locked: writeLocked,
        is_child: false,
        display_name: null,
      });
      await household.collection('memberships').doc(`m-${uid}`).set({ id: `m-${uid}`, uid, status });
    }
    await household.collection('settings').doc('period').set({ start_day: 1 });
  }

  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
    await seedHousehold(
      LIVE,
      uidOf('owner'),
      null,
      MEMBERS.map(([name, role, status, writeLocked]) => [uidOf(name), role, status, writeLocked] as const),
    );
    await seedHousehold(DELETED, uidOf('deleted_owner'), Timestamp.fromMillis(2), [
      [uidOf('deleted_owner'), 'owner', 'active', false],
    ]);
    await seedHousehold(FORGED, uidOf('forged_viewer'), null, [
      [uidOf('forged_owner'), 'owner', 'active', false],
      [uidOf('forged_viewer'), 'viewer', 'active', false],
    ]);
  });

  beforeEach(() => {
    // Keep the structured logs out of the test output.
    mock.method(commandLog, 'write', () => {});
  });

  afterEach(() => {
    mock.restoreAll();
  });

  after(() => {
    testEnv.cleanup();
  });

  for (const [name, role, , writeLocked, access] of MEMBERS) {
    it(`${name}: allowed or refused for each permission as the fixture says`, async () => {
      const uid = uidOf(name);
      for (const permission of HOUSEHOLD_PERMISSIONS) {
        const allowed = access !== null && fixture.access[access]!.includes(permission);
        if (allowed) {
          assert.deepEqual(await check(uid, LIVE, permission), {
            role,
            write_locked: writeLocked,
            membership_id: `m-${uid}`,
          });
        } else {
          await assertDenied(uid, LIVE, permission);
        }
      }
      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, HOUSEHOLD_PERMISSIONS.length);
      for (const row of rows) {
        assert.equal(row.command, 'checkHouseholdPermission');
        assert.equal(row.household_id, LIVE);
        assert.deepEqual(row.target_ids, []);
        if (row.result === 'failed') assert.equal(row.failure_code, 'permission-denied');
      }
      const failed = rows.filter((row) => row.result === 'failed').length;
      const expectedFailed = HOUSEHOLD_PERMISSIONS.filter(
        (permission) => access === null || !fixture.access[access]!.includes(permission),
      ).length;
      assert.equal(failed, expectedFailed);
    });
  }

  it('refuses an outsider, a deleted household and a household that does not exist', async () => {
    for (const permission of HOUSEHOLD_PERMISSIONS) {
      await assertDenied(uidOf('outsider'), LIVE, permission);
      await assertDenied(uidOf('deleted_owner'), DELETED, permission);
      await assertDenied(uidOf('owner'), uuidv7(), permission);
    }
  });

  it('refuses an unknown permission, even for the owner', async () => {
    for (const permission of ['', 'manage_everything', 'READ_BOOK', '__proto__', 'toString']) {
      await assertDenied(uidOf('owner'), LIVE, permission);
    }
  });

  it('reads the role from members/{uid}, never from owner_uid', async () => {
    await assertDenied(uidOf('forged_viewer'), FORGED, 'manage_members');
    await assertDenied(uidOf('forged_viewer'), FORGED, 'manage_accounts_and_categories');
    assert.deepEqual(await check(uidOf('forged_viewer'), FORGED, 'read_book'), {
      role: 'viewer',
      write_locked: false,
      membership_id: `m-${uidOf('forged_viewer')}`,
    });
    assert.deepEqual(await check(uidOf('forged_owner'), FORGED, 'manage_members'), {
      role: 'owner',
      write_locked: false,
      membership_id: `m-${uidOf('forged_owner')}`,
    });
  });

  it('writes no household document, allowed or refused; refusals leave a failed audit row', async () => {
    const before = await versionsOf(LIVE);
    const outsider = uidOf('outsider-audit');
    await assertDenied(outsider, LIVE, 'manage_members');
    await assertDenied(uidOf('viewer'), LIVE, 'record_transactions');
    await check(uidOf('owner'), LIVE, 'manage_members');
    assert.deepEqual(await versionsOf(LIVE), before);

    const rows = await auditRowsOf(outsider);
    assert.equal(rows.length, 1);
    assert.equal(rows[0]!.result, 'failed');
    assert.equal(rows[0]!.failure_code, 'permission-denied');
    assert.deepEqual(rows[0]!.target_ids, []);
  });

  it('refuses a request of the wrong shape with invalid-argument', async () => {
    for (const data of [
      null,
      { household_id: LIVE },
      { household_id: LIVE, permission: 'read_book', extra: 1 },
      { household_id: `${LIVE}/members`, permission: 'read_book' },
      { household_id: 1, permission: 'read_book' },
      { household_id: LIVE, permission: 1 },
    ]) {
      await assert.rejects(callCheck(request(data, uidOf('owner'))), {
        code: 'invalid-argument',
      });
    }
  });
});

describe('requireHouseholdPermission (called directly on the Emulator)', () => {
  const run = uuidv7();
  const uidOf = (name: string) => `direct-${name}-${run}`;
  const HID = uuidv7();
  /** A household document with no `deleted_at` field at all. */
  const NO_DELETED_AT = uuidv7();

  /** Runs the check in a transaction, as `defineCommand` does. */
  function direct(uid: string, householdId: string, permission: string) {
    const db = getFirestore();
    return db.runTransaction((tx) =>
      requireHouseholdPermission({
        db,
        writes: { get: (ref: DocumentReference) => tx.get(ref) } as unknown as CommandWrites,
        uid,
        householdId,
        permission,
      }),
    );
  }

  async function assertDirectDenied(uid: string, householdId: string, permission: string): Promise<void> {
    await assert.rejects(
      direct(uid, householdId, permission),
      { code: 'permission-denied', message: 'Not allowed in this household.' },
      `${uid} ${permission} in ${householdId}`,
    );
  }

  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
    const db = getFirestore();
    const household = db.collection('households').doc(HID);
    await household.set({ id: HID, name: 'Nhà Minh', owner_uid: uidOf('owner'), deleted_at: null });
    const member = (uid: string, data: DocumentData) =>
      household
        .collection('members')
        .doc(uid)
        .set({ uid, status: 'active', is_child: false, display_name: null, ...data });
    await member(uidOf('owner'), { role: 'owner', membership_id: `m-${uidOf('owner')}`, write_locked: false });
    // An owner whose member document lacks `membership_id`.
    await member(uidOf('no_membership'), { role: 'owner', write_locked: false });
    await member(uidOf('locked_string'), {
      role: 'editor',
      membership_id: `m-${uidOf('locked_string')}`,
      write_locked: 'true',
    });
    await member(uidOf('locked_number'), {
      role: 'editor',
      membership_id: `m-${uidOf('locked_number')}`,
      write_locked: 1,
    });
    const bare = db.collection('households').doc(NO_DELETED_AT);
    await bare.set({ id: NO_DELETED_AT, name: 'Nhà Lan', owner_uid: uidOf('owner') });
    await bare
      .collection('members')
      .doc(uidOf('owner'))
      .set({ uid: uidOf('owner'), role: 'owner', status: 'active', membership_id: `m-${uidOf('owner')}` });
  });

  it('refuses a household ID that is not a lowercase UUID v7', async () => {
    for (const householdId of ['', `${HID}/members/x`, '..', '.', '__x__', 'not-a-uuid', HID.toUpperCase()]) {
      await assertDirectDenied(uidOf('owner'), householdId, 'read_book');
    }
  });

  it('refuses an active owner whose member document has no membership_id', async () => {
    await assertDirectDenied(uidOf('no_membership'), HID, 'read_book');
  });

  it('treats write_locked that is not exactly true as unlocked', async () => {
    for (const name of ['locked_string', 'locked_number']) {
      assert.deepEqual(await direct(uidOf(name), HID, 'record_transactions'), {
        role: 'editor',
        writeLocked: false,
        membershipId: `m-${uidOf(name)}`,
      });
    }
  });

  it('allows a household document that has no deleted_at field', async () => {
    assert.deepEqual(await direct(uidOf('owner'), NO_DELETED_AT, 'manage_members'), {
      role: 'owner',
      writeLocked: false,
      membershipId: `m-${uidOf('owner')}`,
    });
  });
});
