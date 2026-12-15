// Tests of the `deleteHousehold` Command (Story 5.3) on the Firestore
// Emulator, called through firebase-functions-test like the other Command
// tests. Every test seeds its own household and uids (support/members.ts).
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp, type DocumentReference } from 'firebase-admin/firestore';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { commandLog, type CommandLogEntry } from '../src/command/logger.ts';
import {
  DELETE_HOUSEHOLD_TIMEOUT_SECONDS,
  deleteHousehold,
  deleteHouseholdJobRef,
  parseDeleteHouseholdRequest,
  signedInRecently,
} from '../src/commands/delete_household.ts';
import {
  assertNoNames,
  auditRowsOf,
  householdDoc,
  memberOf,
  noteSuggestionDocs,
  privateZoneDoc,
  request,
  seedHousehold,
  seedNoteSuggestion,
  seedPrivateZone,
  type SeededHousehold,
} from './support/members.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callDelete = testEnv.wrap(deleteHousehold);

let logs: CommandLogEntry[] = [];

/** `auth_time` [minutes] ago, in seconds. */
function minutesAgo(minutes: number): number {
  return Math.floor(Date.now() / 1000) - minutes * 60;
}

/** Calls the Command for [seeded] as [caller]; [authTime] `null` sends a token without `auth_time`. */
function remove(seeded: SeededHousehold, caller: string, authTime: number | null = minutesAgo(1)): Promise<unknown> {
  return callDelete(request({ household_id: seeded.hid }, caller, authTime === null ? {} : { authTime }));
}

/** A household with an owner, an editor, a viewer and a member who left. */
function seedFamily(): Promise<SeededHousehold> {
  return seedHousehold({
    owner: { role: 'owner' },
    editor: { role: 'editor' },
    viewer: { role: 'viewer' },
    left: { role: 'editor', status: 'left' },
  });
}

/** The Ăn uống collections of a household (Story 21.2, AD-35). */
const NUTRITION_COLLECTIONS = [
  'nutrition_foods',
  'nutrition_profiles',
  'nutrition_plan_items',
  'nutrition_weights',
  'nutrition_shopping_ticks',
] as const;

/**
 * Seeds the book of [seeded]: an account, a category, a transaction, a
 * setting and an invite; the private zone of the owner (with its own
 * document) and of the editor (only its sub-collections).
 */
async function seedBook(seeded: SeededHousehold): Promise<void> {
  const household = householdDoc(seeded.hid);
  const now = Timestamp.now();
  for (const name of [
    'accounts',
    'categories',
    'transactions',
    'invites',
    'events',
    'event_guests',
    ...NUTRITION_COLLECTIONS,
  ]) {
    const id = uuidv7();
    await household.collection(name).doc(id).set({ id, created_at: now, deleted_at: null });
  }
  await household.collection('settings').doc('period').set({ start_day: 1 });
  await household.collection('settings').doc('nutrition').set({ enabled: true, consent_id: uuidv7() });
  await seedPrivateZone(seeded.hid, seeded.membershipIds.owner!);
  const editorZone = privateZoneDoc(seeded.hid, seeded.membershipIds.editor!);
  const id = uuidv7();
  await editorZone.collection('transactions').doc(id).set({ id, created_at: now });
}

/** The paths of every document under [ref], [ref] included when it exists. */
async function docsUnder(ref: DocumentReference): Promise<string[]> {
  const paths: string[] = [];
  if ((await ref.get()).exists) paths.push(ref.path);
  for (const collection of await ref.listCollections()) {
    for (const doc of await collection.listDocuments()) paths.push(...(await docsUnder(doc)));
  }
  return paths.sort();
}

async function jobOf(seeded: SeededHousehold) {
  return (await deleteHouseholdJobRef(getFirestore(), seeded.hid).get()).data();
}

describe('deleteHousehold', () => {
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

  it('runs for up to 540 seconds', () => {
    assert.equal(deleteHousehold.__endpoint.timeoutSeconds, DELETE_HOUSEHOLD_TIMEOUT_SECONDS);
    assert.equal(DELETE_HOUSEHOLD_TIMEOUT_SECONDS, 540);
  });

  it('the owner deletes everything under the household, and the note suggestions of its members', async () => {
    const seeded = await seedFamily();
    await seedBook(seeded);
    const owner = seeded.uids.owner!;
    const editor = seeded.uids.editor!;
    await seedNoteSuggestion(owner, seeded.hid, 'Học phí Bin');
    await seedNoteSuggestion(editor, seeded.hid, 'Học phí Bin');
    const otherHousehold = uuidv7();
    const kept = await seedNoteSuggestion(editor, otherHousehold, 'Đi chợ');
    const before = await docsUnder(householdDoc(seeded.hid));
    assert.ok(before.length > 20);
    // The events and their guests (Story 15.1) are part of the tree.
    assert.ok(before.some((path) => path.includes('/events/')));
    assert.ok(before.some((path) => path.includes('/event_guests/')));
    // The Ăn uống data (Story 21.2) goes with the household, `settings/nutrition` included.
    for (const name of NUTRITION_COLLECTIONS) {
      assert.ok(
        before.some((path) => path.includes(`/${name}/`)),
        name,
      );
    }
    assert.ok(before.some((path) => path.endsWith('/settings/nutrition')));

    assert.deepEqual(await remove(seeded, owner), {});

    assert.deepEqual(await docsUnder(householdDoc(seeded.hid)), []);
    for (const name of NUTRITION_COLLECTIONS) {
      assert.equal((await householdDoc(seeded.hid).collection(name).count().get()).data().count, 0, name);
    }
    assert.equal((await householdDoc(seeded.hid).collection('settings').doc('nutrition').get()).exists, false);
    assert.deepEqual(await docsUnder(privateZoneDoc(seeded.hid, seeded.membershipIds.editor!)), []);
    assert.deepEqual(await noteSuggestionDocs(owner), []);
    assert.deepEqual(await noteSuggestionDocs(editor), [kept]);

    const job = (await jobOf(seeded))!;
    assert.equal(job.kind, 'delete_household');
    assert.equal(job.household_id, seeded.hid);
    assert.equal(job.uid, owner);
    assert.equal(job.status, 'done');
    assert.equal(job.member_uids, undefined);
    assert.ok(job.created_at instanceof Timestamp);
    assert.ok(job.finished_at instanceof Timestamp);
    assert.ok(job.server_updated_at instanceof Timestamp);
    assertNoNames(job);

    const rows = await auditRowsOf(owner);
    assert.equal(rows.length, 1);
    assert.equal(rows[0]!.command, 'deleteHousehold');
    assert.equal(rows[0]!.result, 'succeeded');
    assert.equal(rows[0]!.household_id, seeded.hid);
    assertNoNames(rows);
    assertNoNames(logs);
    assert.ok(!JSON.stringify(rows).includes('Học phí'));
    assert.ok(!JSON.stringify(logs).includes('Học phí'));
    assert.deepEqual(
      logs.map((entry) => entry.message),
      ['command_succeeded'],
    );
  });

  it('an owner alone deletes the household', async () => {
    const seeded = await seedHousehold({ owner: { role: 'owner' } });
    await seedPrivateZone(seeded.hid, seeded.membershipIds.owner!);

    assert.deepEqual(await remove(seeded, seeded.uids.owner!), {});

    assert.deepEqual(await docsUnder(householdDoc(seeded.hid)), []);
  });

  describe('a caller who is not the owner', () => {
    for (const name of ['editor', 'viewer', 'left'] as const) {
      it(`${name}: permission-denied, nothing changes`, async () => {
        const seeded = await seedFamily();
        await seedBook(seeded);
        const before = await docsUnder(householdDoc(seeded.hid));
        const caller = seeded.uids[name]!;

        await assert.rejects(remove(seeded, caller), { code: 'permission-denied' });

        assert.deepEqual(await docsUnder(householdDoc(seeded.hid)), before);
        assert.equal((await householdDoc(seeded.hid).get()).get('deleted_at'), null);
        assert.equal(await jobOf(seeded), undefined);
        const rows = await auditRowsOf(caller);
        assert.equal(rows.length, 1);
        assert.equal(rows[0]!.result, 'failed');
        assert.equal(rows[0]!.failure_code, 'permission-denied');
        assertNoNames(rows);
        assertNoNames(logs);
      });
    }

    it('a stranger: permission-denied', async () => {
      const seeded = await seedFamily();
      const stranger = `stranger-${uuidv7()}`;
      await assert.rejects(remove(seeded, stranger), { code: 'permission-denied' });
      assert.equal((await householdDoc(seeded.hid).get()).get('deleted_at'), null);
      assert.equal((await auditRowsOf(stranger)).length, 1);
    });
  });

  describe('a sign-in that is not recent', () => {
    for (const [label, authTime] of [
      ['6 minutes ago', minutesAgo(6)],
      ['missing', null],
    ] as const) {
      it(`auth_time ${label}: unauthenticated, nothing changes`, async () => {
        const seeded = await seedFamily();
        await seedBook(seeded);
        const before = await docsUnder(householdDoc(seeded.hid));
        const owner = seeded.uids.owner!;

        await assert.rejects(remove(seeded, owner, authTime), {
          code: 'unauthenticated',
          message: 'Sign in again to continue.',
        });

        assert.deepEqual(await docsUnder(householdDoc(seeded.hid)), before);
        assert.equal(await jobOf(seeded), undefined);
        assert.equal((await memberOf(seeded.hid, owner))!.household_deleted_at, undefined);
        const rows = await auditRowsOf(owner);
        assert.equal(rows.length, 1);
        assert.equal(rows[0]!.failure_code, 'unauthenticated');
      });
    }

    it('signedInRecently takes up to 300 seconds', () => {
      const now = 1_800_000_000_000;
      const auth = (authTime: unknown) => ({ uid: 'u', token: { auth_time: authTime }, rawToken: 't' }) as never;
      assert.equal(signedInRecently(auth(now / 1000 - 300), now), true);
      assert.equal(signedInRecently(auth(now / 1000 - 301), now), false);
      assert.equal(signedInRecently(auth('1800000000'), now), false);
      assert.equal(signedInRecently(auth(undefined), now), false);
    });
  });

  describe('an interrupted deletion', () => {
    it('keeps the tombstones and a running job, and a second call finishes it without a recent sign-in', async () => {
      const seeded = await seedFamily();
      await seedBook(seeded);
      const owner = seeded.uids.owner!;
      const db = getFirestore();
      const recursiveDelete = mock.method(db, 'recursiveDelete');
      recursiveDelete.mock.mockImplementationOnce(() => Promise.reject(new Error('Deadline exceeded')));

      await assert.rejects(remove(seeded, owner), { code: 'internal', message: 'Internal error.' });

      const household = await householdDoc(seeded.hid).get();
      assert.ok(household.get('deleted_at') instanceof Timestamp);
      for (const uid of Object.values(seeded.uids)) {
        const member = (await memberOf(seeded.hid, uid))!;
        assert.ok(member.household_deleted_at instanceof Timestamp, `${uid} has no tombstone`);
        assert.ok(member.server_updated_at instanceof Timestamp);
      }
      const running = (await jobOf(seeded))!;
      assert.equal(running.status, 'running');
      assert.deepEqual([...(running.member_uids as string[])].sort(), Object.values(seeded.uids).sort());
      const failed = logs.find((entry) => entry.message === 'command_failed')!;
      assert.equal(failed.severity, 'ERROR');
      assert.equal(failed.failure_code, 'internal');
      assert.equal(failed.error_type, 'Error');
      assert.ok(failed.stack !== undefined);
      assert.ok(!logs.some((entry) => entry.message === 'command_succeeded'));
      assert.equal((await auditRowsOf(owner)).length, 1);

      assert.deepEqual(await remove(seeded, owner, minutesAgo(30)), {});

      assert.deepEqual(await docsUnder(householdDoc(seeded.hid)), []);
      assert.equal((await jobOf(seeded))!.status, 'done');
      const rows = await auditRowsOf(owner);
      assert.equal(rows.length, 2);
      assert.ok(rows.every((row) => row.household_id === seeded.hid));
      assertNoNames(rows);
      assertNoNames(logs);
    });

    it('a call after the job is done writes nothing but its audit row', async () => {
      const seeded = await seedFamily();
      const owner = seeded.uids.owner!;
      await remove(seeded, owner);
      const job = await deleteHouseholdJobRef(getFirestore(), seeded.hid).get();

      assert.deepEqual(await remove(seeded, owner, null), {});

      const again = await deleteHouseholdJobRef(getFirestore(), seeded.hid).get();
      assert.equal(again.updateTime?.toMillis(), job.updateTime?.toMillis());
      assert.deepEqual(await docsUnder(householdDoc(seeded.hid)), []);
      const rows = await auditRowsOf(owner);
      assert.equal(rows.length, 2);
      assert.ok(rows.every((row) => row.result === 'succeeded'));
    });
  });

  describe('a household already deleted', () => {
    it('another member who calls: permission-denied', async () => {
      const seeded = await seedFamily();
      const db = getFirestore();
      const recursiveDelete = mock.method(db, 'recursiveDelete');
      recursiveDelete.mock.mockImplementationOnce(() => Promise.reject(new Error('Deadline exceeded')));
      await assert.rejects(remove(seeded, seeded.uids.owner!));

      const editor = seeded.uids.editor!;
      await assert.rejects(remove(seeded, editor), { code: 'permission-denied' });

      assert.equal((await jobOf(seeded))!.status, 'running');
    });

    it('no job (deleted some other way): permission-denied, even for the owner', async () => {
      const seeded = await seedHousehold({ owner: { role: 'owner' } }, { deleted_at: Timestamp.now() });
      await assert.rejects(remove(seeded, seeded.uids.owner!), { code: 'permission-denied' });
      assert.equal(await jobOf(seeded), undefined);
    });

    it('a household that never existed: permission-denied', async () => {
      const caller = `caller-${uuidv7()}`;
      await assert.rejects(callDelete(request({ household_id: uuidv7() }, caller, { authTime: minutesAgo(1) })), {
        code: 'permission-denied',
      });
    });
  });

  describe('wrong data', () => {
    const hid = uuidv7();
    const cases: [string, unknown][] = [
      ['a missing household_id', {}],
      ['an extra key', { household_id: hid, confirm: true }],
      ['a household_id that is not a UUID v7', { household_id: '019a0000-0000-4000-8000-000000000001' }],
      ['a household_id that is not a string', { household_id: 7 }],
      ['an upper-case household_id', { household_id: hid.toUpperCase() }],
      ['an array', [{ household_id: hid }]],
      ['no data', null],
    ];

    for (const [label, data] of cases) {
      it(`refuses ${label} with invalid-argument`, async () => {
        const caller = `caller-${uuidv7()}`;
        await assert.rejects(callDelete(request(data, caller, { authTime: minutesAgo(1) })), {
          code: 'invalid-argument',
          message: 'Invalid delete request.',
        });
        const rows = await auditRowsOf(caller);
        assert.equal(rows.length, 1);
        assert.equal(rows[0]!.failure_code, 'invalid-argument');
      });
    }

    it('accepts a lowercase UUID v7', () => {
      assert.equal(parseDeleteHouseholdRequest({ household_id: hid }).householdId, hid);
    });
  });

  it('refuses a caller who is not signed in, before any work', async () => {
    const seeded = await seedFamily();
    await assert.rejects(callDelete(request({ household_id: seeded.hid })), { code: 'unauthenticated' });
    assert.equal((await householdDoc(seeded.hid).get()).get('deleted_at'), null);
    assert.equal(logs.length, 1);
    assert.equal(logs[0]!.message, 'command_rejected');
  });
});
