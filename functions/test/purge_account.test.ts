// Tests of the `purgeAccount` Command (FR-7) on the Firestore Emulator,
// called through firebase-functions-test like the other Command tests.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp, type DocumentReference } from 'firebase-admin/firestore';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { commandLog } from '../src/command/logger.ts';
import { deleteAccountTransactions, parsePurgeAccountRequest, purgeAccount } from '../src/commands/purge_account.ts';
import {
  assertNoNames,
  auditRowsOf,
  existingPaths,
  householdDoc,
  privateZoneDoc,
  request,
  seedHousehold,
  type SeededHousehold,
} from './support/members.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callPurge = testEnv.wrap(purgeAccount);

function purge(seeded: SeededHousehold, caller: string, accountId: string, isPrivate = false): Promise<unknown> {
  return callPurge(request({ household_id: seeded.hid, account_id: accountId, private: isPrivate }, seeded.uids[caller]));
}

function seedFamily(): Promise<SeededHousehold> {
  return seedHousehold({ owner: { role: 'owner' }, editor: { role: 'editor' }, viewer: { role: 'viewer' } });
}

async function seedAccount(zone: DocumentReference, fields: Record<string, unknown> = {}): Promise<string> {
  const id = uuidv7();
  await zone.collection('accounts').doc(id).set({ id, name: 'Minh', deleted_at: Timestamp.now(), ...fields });
  return id;
}

async function seedDoc(zone: DocumentReference, collection: string, fields: Record<string, unknown>) {
  const ref = zone.collection(collection).doc(uuidv7());
  await ref.set({ id: ref.id, ...fields });
  return ref;
}

describe('purgeAccount', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
  });
  beforeEach(() => {
    mock.method(commandLog, 'write', () => {});
  });
  afterEach(() => {
    mock.restoreAll();
  });
  after(() => {
    testEnv.cleanup();
  });

  it('parses exactly {household_id, account_id, private}', () => {
    const ok = { household_id: uuidv7(), account_id: uuidv7(), private: false };
    assert.equal(parsePurgeAccountRequest(ok).isPrivate, false);
    for (const bad of [null, {}, { ...ok, extra: 1 }, { ...ok, account_id: 'x' }, { ...ok, private: 'no' }]) {
      assert.throws(() => parsePurgeAccountRequest(bad), { code: 'invalid-argument' });
    }
  });

  it('erases incomes, expenses and their history; keeps transfers and other accounts', async () => {
    const seeded = await seedFamily();
    const zone = householdDoc(seeded.hid);
    const bank = await seedAccount(zone);
    const card = await seedAccount(zone, { linked_account_id: bank });
    const live = await seedAccount(zone, { deleted_at: null });
    const gone = [];
    for (let i = 0; i < 70; i++) {
      gone.push(await seedDoc(zone, 'transactions', { kind: i % 2 ? 'income' : 'expense', account_id: bank }));
    }
    gone.push(await seedDoc(zone, 'transactions', { kind: 'expense', account_id: card }));
    gone.push(await seedDoc(zone, 'history', { transaction_id: gone[0]!.id }));
    gone.push(await seedDoc(zone, 'attachments', { transaction_id: gone[1]!.id }));
    gone.push(await seedDoc(zone, 'installment_plans', { transaction_id: gone[2]!.id }));
    const kept = [
      await seedDoc(zone, 'transactions', { kind: 'transfer', account_id: bank, to_account_id: live }),
      await seedDoc(zone, 'transactions', { kind: 'expense', account_id: live }),
    ];

    assert.deepEqual(await purge(seeded, 'owner', bank), {});

    assert.deepEqual(await existingPaths(gone.map((ref) => ref.path)), []);
    assert.equal((await existingPaths(kept.map((ref) => ref.path))).length, 2);
    for (const id of [bank, card]) {
      assert.ok((await zone.collection('accounts').doc(id).get()).get('purged_at') instanceof Timestamp);
    }
    assert.equal((await zone.collection('accounts').doc(live).get()).get('purged_at'), undefined);
    const rows = await auditRowsOf(seeded.uids.owner!);
    assert.equal(rows[0]!.command, 'purgeAccount');
    assertNoNames(rows);
    // Calling again is fine.
    assert.deepEqual(await purge(seeded, 'owner', bank), {});
  });

  it('refuses a live account, a missing one, and anyone but the owner', async () => {
    const seeded = await seedFamily();
    const zone = householdDoc(seeded.hid);
    const live = await seedAccount(zone, { deleted_at: null });
    const deleted = await seedAccount(zone);
    await assert.rejects(purge(seeded, 'owner', live), { code: 'failed-precondition' });
    await assert.rejects(purge(seeded, 'owner', uuidv7()), { code: 'not-found' });
    await assert.rejects(purge(seeded, 'editor', deleted), { code: 'permission-denied' });
    await assert.rejects(purge(seeded, 'viewer', deleted), { code: 'permission-denied' });
    assert.equal((await zone.collection('accounts').doc(deleted).get()).get('purged_at'), undefined);
  });

  it('a private fund: only its holder', async () => {
    const seeded = await seedFamily();
    const zone = privateZoneDoc(seeded.hid, seeded.membershipIds.editor!);
    const fund = await seedAccount(zone);
    const expense = await seedDoc(zone, 'transactions', { kind: 'expense', account_id: fund });
    await assert.rejects(purge(seeded, 'owner', fund, true), { code: 'not-found' });
    assert.deepEqual(await purge(seeded, 'editor', fund, true), {});
    assert.deepEqual(await existingPaths([expense.path]), []);
  });

  it('deletes only photos of the zone', async () => {
    const seeded = await seedFamily();
    const zone = householdDoc(seeded.hid);
    const account = await seedAccount(zone);
    const expense = await seedDoc(zone, 'transactions', { kind: 'expense', account_id: account });
    const own = `${zone.path}/attachments/a.jpg`;
    await seedDoc(zone, 'attachments', { transaction_id: expense.id, path: own });
    await seedDoc(zone, 'attachments', { transaction_id: expense.id, path: 'households/other/attachments/b.jpg' });
    const removed: string[] = [];
    await deleteAccountTransactions(getFirestore(), zone, account, (path) => {
      removed.push(path);
      return Promise.resolve();
    });
    assert.deepEqual(removed, [own]);
  });
});
