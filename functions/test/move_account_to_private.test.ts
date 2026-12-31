// Tests of the `moveAccountToPrivate` Command (FR-7, FR-13) on the
// Firestore Emulator, called through firebase-functions-test like the other
// Command tests.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp, type DocumentData, type DocumentReference } from 'firebase-admin/firestore';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { commandLog } from '../src/command/logger.ts';
import {
  moveAccountToPrivate,
  parseMoveAccountRequest,
  resumeAccountMoves,
  runAccountMove,
} from '../src/commands/move_account_to_private.ts';
import {
  assertNoNames,
  auditRowsOf,
  householdDoc,
  memberDoc,
  privateZoneDoc,
  request,
  seedHousehold,
  type SeededHousehold,
} from './support/members.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callMove = testEnv.wrap(moveAccountToPrivate);

async function move(seeded: SeededHousehold, caller: string, accountId: string): Promise<string> {
  const result = (await callMove(request({ household_id: seeded.hid, account_id: accountId }, seeded.uids[caller])));
  return result.fund_id;
}

async function seedDoc(zone: DocumentReference, collection: string, fields: DocumentData, id = uuidv7()) {
  const ref = zone.collection(collection).doc(id);
  await ref.set({ id, schema_version: 1, deleted_at: null, created_by: 'someone', created_at: Timestamp.now(), ...fields });
  return ref;
}

const account = (fields: DocumentData = {}) => ({
  name: 'Lương của Minh',
  type: 'bank',
  currency: 'VND',
  initial_balance: 500,
  hidden: false,
  group_id: 'g-bank',
  created_by: 'someone',
  created_at: Timestamp.now(),
  ...fields,
});

const dataOf = async (ref: DocumentReference): Promise<DocumentData> => (await ref.get()).data()!;

describe('moveAccountToPrivate', () => {
  let seeded: SeededHousehold;
  let shared: DocumentReference;
  let zone: DocumentReference;
  let alias: string;

  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
  });
  beforeEach(async () => {
    mock.method(commandLog, 'write', () => {});
    seeded = await seedHousehold({ owner: { role: 'owner' }, editor: { role: 'editor' } });
    shared = householdDoc(seeded.hid);
    zone = privateZoneDoc(seeded.hid, seeded.membershipIds.owner!);
    alias = `pf:${seeded.membershipIds.owner}`;
  });
  afterEach(() => {
    mock.restoreAll();
  });
  after(() => {
    testEnv.cleanup();
  });

  it('parses exactly {household_id, account_id}', () => {
    const ok = { household_id: uuidv7(), account_id: uuidv7() };
    assert.equal(parseMoveAccountRequest(ok).accountId, ok.account_id);
    for (const bad of [null, {}, { ...ok, extra: 1 }, { ...ok, account_id: 'x' }]) {
      assert.throws(() => parseMoveAccountRequest(bad), { code: 'invalid-argument' });
    }
  });

  it('moves the account and its incomes and expenses, and hides them from the shared book', async () => {
    const group = await seedDoc(shared, 'account_groups', { default_for_type: 'bank' });
    const old = await seedDoc(shared, 'accounts', account({ type: 'bank', group_id: group.id }));
    const kept = await seedDoc(shared, 'accounts', account());
    const refs = [];
    for (let i = 0; i < 70; i++) {
      refs.push(
        await seedDoc(shared, 'transactions', {
          kind: i % 2 ? 'income' : 'expense',
          account_id: old.id,
          amount: i + 1,
          note: 'Bí mật',
          created_by: seeded.uids.editor,
          created_at: Timestamp.now(),
          deleted_at: i === 0 ? Timestamp.now() : null,
        }),
      );
    }
    const other = await seedDoc(shared, 'transactions', { kind: 'expense', account_id: kept.id, amount: 9 });
    const entry = await seedDoc(shared, 'history', {
      transaction_id: refs[1]!.id,
      before: { account_id: kept.id },
      after: { account_id: old.id, note: 'Bí mật' },
    });

    const fundId = await move(seeded, 'owner', old.id);

    const fund = await dataOf(zone.collection('accounts').doc(fundId));
    assert.deepEqual(
      [fund.id, fund.name, fund.type, fund.initial_balance, fund.group_id, fund.deleted_at],
      [fundId, 'Lương của Minh', 'bank', 500, group.id, null],
    );
    const tombstone = await dataOf(old);
    assert.equal(tombstone.name, 'Tài khoản riêng');
    assert.equal(tombstone.initial_balance, 0);
    assert.ok(tombstone.purged_at instanceof Timestamp);
    assert.ok(tombstone.deleted_at instanceof Timestamp);

    const moved = await zone.collection('transactions').get();
    assert.equal(moved.size, 70);
    for (const doc of moved.docs) {
      assert.equal(doc.get('account_id'), fundId);
      assert.equal(doc.get('created_by'), seeded.uids.editor);
    }
    assert.equal(moved.docs.filter((doc) => doc.get('deleted_at') !== null).length, 1);
    for (const ref of refs) {
      const left = await dataOf(ref);
      assert.equal(left.moved, true);
      assert.deepEqual([left.amount, left.note, left.account_id], [undefined, undefined, undefined]);
    }
    assert.equal((await dataOf(other)).amount, 9);
    assert.equal((await entry.get()).exists, false);
    const history = await dataOf(zone.collection('history').doc(entry.id));
    assert.deepEqual([history.before, history.after], [{ account_id: kept.id }, { account_id: fundId, note: 'Bí mật' }]);

    // The first private fund receives the transfers of the others.
    assert.equal((await dataOf(zone)).default_receiving_fund_id, fundId);
    const member = await dataOf(memberDoc(seeded.hid, seeded.uids.owner!));
    assert.deepEqual([member.accepts_private_transfers, member.private_receiving_currency], [true, 'VND']);
    const rows = await auditRowsOf(seeded.uids.owner!);
    assertNoNames(rows);
    assert.doesNotMatch(JSON.stringify(rows), /Lương|Bí mật/);
    // Calling again changes nothing.
    assert.equal(await move(seeded, 'owner', old.id), fundId);
    assert.equal((await zone.collection('accounts').get()).size, 1);
  });

  it('an account that does not receive money is never made the default one', async () => {
    const old = await seedDoc(shared, 'accounts', account({ type: 'investment' }));
    const fundId = await move(seeded, 'owner', old.id);
    assert.equal((await dataOf(zone.collection('accounts').doc(fundId))).type, 'investment');
    assert.equal((await zone.get()).get('default_receiving_fund_id') ?? null, null);
  });

  it('a transfer stays shared under the alias; one with another own fund goes private', async () => {
    const old = await seedDoc(shared, 'accounts', account());
    const cash = await seedDoc(shared, 'accounts', account());
    const own = await seedDoc(zone, 'accounts', account({ type: 'fund', name: 'Tiết kiệm' }));
    await zone.set({ id: zone.id, default_receiving_fund_id: own.id });
    const editorAlias = `pf:${seeded.membershipIds.editor}`;
    const transfer = (from: string, to: string) =>
      seedDoc(shared, 'transactions', { kind: 'transfer', account_id: from, to_account_id: to, amount: 7 });
    const out = await transfer(old.id, cash.id);
    const into = await transfer(cash.id, old.id);
    const toEditor = await transfer(old.id, editorAlias);
    const toOwn = await transfer(old.id, alias);
    await seedDoc(zone, 'transfer_sides', { side: 'dest', fund_id: own.id, to_amount: 3, to_currency: 'USD', to_fx_to_main: '26000' }, toOwn.id);
    const entry = await seedDoc(shared, 'history', { transaction_id: out.id, before: null, after: { account_id: old.id, to_account_id: cash.id } });

    const fundId = await move(seeded, 'owner', old.id);

    const ends = async (ref: DocumentReference): Promise<unknown[]> => {
      const data = await dataOf(ref);
      return [data.account_id as unknown, data.to_account_id as unknown];
    };
    assert.deepEqual(await ends(out), [alias, cash.id]);
    assert.deepEqual(await ends(into), [cash.id, alias]);
    assert.deepEqual(await ends(toEditor), [alias, editorAlias]);
    assert.deepEqual((await dataOf(entry)).after, { account_id: alias, to_account_id: cash.id });
    for (const [ref, side] of [[out, 'source'], [into, 'dest'], [toEditor, 'source']] as const) {
      const pin = await dataOf(zone.collection('transfer_sides').doc(ref.id));
      assert.deepEqual([pin.side, pin.fund_id], [side, fundId]);
    }
    assert.equal((await dataOf(toOwn)).moved, true);
    const inside = await dataOf(zone.collection('transactions').doc(toOwn.id));
    assert.deepEqual(
      [inside.account_id, inside.to_account_id, inside.to_amount, inside.to_currency, inside.to_fx_to_main],
      [fundId, own.id, 3, 'USD', '26000'],
    );
    assert.equal((await zone.collection('transfer_sides').doc(toOwn.id).get()).exists, false);
    // The default receiving fund stays the one it was.
    assert.equal((await dataOf(zone)).default_receiving_fund_id, own.id);
  });

  it('moves templates and rules, and a second run keeps them', async () => {
    const old = await seedDoc(shared, 'accounts', account());
    const cash = await seedDoc(shared, 'accounts', account());
    const rule = await seedDoc(shared, 'recurring_rules', { kind: 'transfer', account_id: old.id, to_account_id: cash.id, amount: 50, note: 'Bí mật' });
    const template = await seedDoc(shared, 'templates', { kind: 'expense', name: 'Cà phê', account_id: old.id, amount: 5, currency: 'VND', note: '' });
    const fundId = await move(seeded, 'owner', old.id);
    const job = getFirestore().collection('jobs').doc(`move_to_private:${seeded.hid}:${old.id}`);
    // As if the last step had been cut short.
    await job.update({ status: 'running', created_at: Timestamp.fromMillis(0) });
    await resumeAccountMoves(getFirestore());
    assert.equal((await job.get()).get('status'), 'done');

    const moved = await dataOf(zone.collection('recurring_rules').doc(rule.id));
    assert.deepEqual([moved.account_id, moved.to_account_id, moved.amount, moved.deleted_at], [fundId, cash.id, 50, null]);
    assert.equal((await dataOf(zone.collection('templates').doc(template.id))).name, 'Cà phê');
    for (const ref of [rule, template]) {
      const left = await dataOf(ref);
      assert.ok(left.deleted_at instanceof Timestamp);
      assert.doesNotMatch(JSON.stringify(left), /Bí mật|Cà phê/);
    }
  });

  it('copies the photos of what goes private, and only files of this household', async () => {
    const old = await seedDoc(shared, 'accounts', account());
    const fundId = uuidv7();
    const expense = await seedDoc(shared, 'transactions', { kind: 'expense', account_id: old.id });
    const photo = (path: string, status = 'uploaded') =>
      seedDoc(shared, 'attachments', { transaction_id: expense.id, status, path });
    const good = await photo(`${shared.path}/attachments/a.jpg`);
    await photo('households/other/attachments/b.jpg');
    await photo(`${shared.path}/attachments/c.jpg`, 'pending_upload');
    const job = getFirestore().collection('jobs').doc(uuidv7());
    await job.set({
      status: 'running',
      household_id: seeded.hid,
      membership_id: seeded.membershipIds.owner,
      account_id: old.id,
      fund_id: fundId,
      uid: seeded.uids.owner,
    });
    const copied: string[] = [];
    const removed: string[] = [];
    await runAccountMove(getFirestore(), job, {
      copy: (from) => {
        copied.push(from);
        return Promise.resolve(true);
      },
      remove: (path) => {
        removed.push(path);
        return Promise.resolve();
      },
    });
    assert.deepEqual(copied, [`${shared.path}/attachments/a.jpg`]);
    assert.deepEqual(removed.sort(), [`${shared.path}/attachments/a.jpg`, `${shared.path}/attachments/c.jpg`]);
    const photos = await zone.collection('attachments').get();
    assert.equal(photos.size, 1);
    assert.equal(photos.docs[0]!.get('path'), `${zone.path}/attachments/${photos.docs[0]!.id}.jpg`);
    assert.ok((await dataOf(good)).deleted_at instanceof Timestamp);
  });

  it('refuses what cannot be a private fund, and anyone but the owner', async () => {
    const live = await seedDoc(shared, 'accounts', account());
    await assert.rejects(move(seeded, 'editor', live.id), { code: 'permission-denied' });
    await assert.rejects(move(seeded, 'owner', uuidv7()), { code: 'not-found' });
    const refused = [
      account({ deleted_at: Timestamp.now() }),
      account({ type: 'credit_card' }),
      account({ type: 'gold', currency: 'XAU-CHI-1' }),
      account({ type: 'savings', transfer_as_expense: true }),
    ];
    for (const fields of refused) {
      const ref = await seedDoc(shared, 'accounts', fields);
      await assert.rejects(move(seeded, 'owner', ref.id), { code: 'failed-precondition' });
    }
    for (const link of ['linked_account_id', 'paying_account_id']) {
      const bank = await seedDoc(shared, 'accounts', account());
      await seedDoc(shared, 'accounts', account({ [link]: bank.id }));
      await assert.rejects(move(seeded, 'owner', bank.id), { code: 'failed-precondition' });
    }
    assert.equal((await zone.collection('accounts').get()).size, 0);
    assert.equal((await dataOf(live)).name, 'Lương của Minh');
  });

  it('finishes the history of a page cut short, and takes an entry without `after`', async () => {
    const old = await seedDoc(shared, 'accounts', account());
    const expense = await seedDoc(shared, 'transactions', { kind: 'expense', account_id: old.id });
    const fundId = await move(seeded, 'owner', old.id);
    // The run stopped after the transaction moved, before its history did.
    const entry = await seedDoc(shared, 'history', { transaction_id: expense.id, before: { account_id: old.id } });
    const job = getFirestore().collection('jobs').doc(`move_to_private:${seeded.hid}:${old.id}`);
    await job.collection('pages').doc('p').set({ moved: { [expense.id]: { leaves: true, own: fundId } } });
    await job.update({ status: 'running' });
    await runAccountMove(getFirestore(), job);
    assert.equal((await entry.get()).exists, false);
    const kept = await dataOf(zone.collection('history').doc(entry.id));
    assert.deepEqual([kept.before, kept.after], [{ account_id: fundId }, null]);
    assert.equal((await job.collection('pages').get()).size, 0);
  });

  it('a transfer without a side goes to a fund of its currency, never another one', async () => {
    const old = await seedDoc(shared, 'accounts', account());
    const usd = await seedDoc(zone, 'accounts', account({ currency: 'USD' }));
    const vnd = await seedDoc(zone, 'accounts', account());
    await zone.set({ id: zone.id, default_receiving_fund_id: usd.id });
    const transfer = await seedDoc(shared, 'transactions', {
      kind: 'transfer', account_id: old.id, to_account_id: alias, amount: 7, currency: 'VND',
    });
    await move(seeded, 'owner', old.id);
    assert.equal((await dataOf(zone.collection('transactions').doc(transfer.id))).to_account_id, vnd.id);
  });

  it('one move that fails does not stop the others', async () => {
    const jobs = getFirestore().collection('jobs');
    const old = await seedDoc(shared, 'accounts', account());
    const base = { kind: 'move_to_private', status: 'running', household_id: seeded.hid, created_at: Timestamp.fromMillis(0) };
    const broken = jobs.doc(`a-${uuidv7()}`);
    await broken.set(base);
    const good = jobs.doc(`b-${uuidv7()}`);
    await good.set({ ...base, membership_id: seeded.membershipIds.owner, account_id: old.id, fund_id: uuidv7(), uid: 'x' });
    await resumeAccountMoves(getFirestore());
    assert.equal((await good.get()).get('status'), 'done');
    await broken.delete();
  });

  it('writes nothing to the zone of a member who left', async () => {
    const old = await seedDoc(shared, 'accounts', account());
    await seedDoc(shared, 'transactions', { kind: 'expense', account_id: old.id });
    await shared.collection('memberships').doc(seeded.membershipIds.owner!).update({ status: 'left' });
    const job = getFirestore().collection('jobs').doc(uuidv7());
    await job.set({ status: 'running', household_id: seeded.hid, membership_id: seeded.membershipIds.owner, account_id: old.id, fund_id: uuidv7(), uid: 'x' });
    await runAccountMove(getFirestore(), job);
    assert.equal((await job.get()).get('status'), 'abandoned');
    assert.equal((await zone.collection('transactions').get()).size, 0);
  });
});
