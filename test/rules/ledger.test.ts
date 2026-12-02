// Tests of the ledger rules of firestore.rules (Story 3.2, 3.4, 3.6, 3.14;
// AD-3, AD-4, AD-6, AD-12) on the Firestore Emulator: who reads and writes
// the shared book (`transactions`, `history`, `accounts`, `account_groups`,
// `categories`, `templates`) and the private zones
// (`private/{membershipId}/…`), every check of the write protocol with a
// case it takes and a case it refuses, and the account references of the
// shared book.
// "Admin" seeds run with the rules disabled, as the Commands do.
import { after, before, describe, it } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';

import { serverTimestamp, setLogLevel, Timestamp } from 'firebase/firestore';

import { firestoreEmulator, PROJECT_ID, rulesFile } from './emulator.ts';
import {
  ACCOUNT_MANAGERS,
  expectRoleAccess,
  membershipIdOf,
  NOBODY,
  OTHER_MEMBER_UID,
  PRIVATE_FUND_MANAGERS,
  READERS,
  RECORDERS,
  ROLE_CATEGORY_ID,
  ROLE_UIDS,
  seedRoleHousehold,
  type AdminDb,
  type RoleDb,
} from './roles.ts';

// Refused writes are the point of these tests; keep the SDK from logging each one.
setLogLevel('error');

let testEnv: RulesTestEnvironment;

/** Makes the household IDs of this run unique on a reused Emulator. */
const RUN_ID = Date.now().toString(36);

const OWNER = ROLE_UIDS.owner;
const EDITOR = ROLE_UIDS.editor;

/** A shared account every test household has. */
const ACCOUNT_A = 'acc-a';
const ACCOUNT_B = 'acc-b';

/** A transaction, an entry and a fund seeded where a test needs them. */
const TX = 'tx-1';
const FUND = 'fund-1';

/** A shared fund (an account of type fund in the shared book). */
const SHARED_FUND = 'fund-shared';

const MINUTE = 60 * 1000;
const DAY = 24 * 60 * MINUTE;

function ago(ms: number): Timestamp {
  return Timestamp.fromMillis(Date.now() - ms);
}

let writeCount = 0;

/** The protocol fields of a client write (AD-12), with a new `write_id` unless given. */
function stamp(
  op: string,
  uid: string,
  { writeId = `w-${op}-${++writeCount}`, editedAt = ago(0) }: { writeId?: string; editedAt?: Timestamp } = {},
): Record<string, unknown> {
  return {
    write_op: op,
    write_id: writeId,
    edited_at: editedAt,
    updated_by: uid,
    schema_version: 1,
    server_updated_at: serverTimestamp(),
  };
}

/** The content of an expense on [account], created by [createdBy]. */
function expenseContent(id: string, createdBy: string, account = ACCOUNT_A): Record<string, unknown> {
  return {
    id,
    kind: 'expense',
    amount: 50000,
    currency: 'VND',
    occurred_on: '2026-11-30',
    occurred_at: Timestamp.fromMillis(Date.UTC(2026, 10, 30, 3)),
    account_id: account,
    to_account_id: null,
    category_id: ROLE_CATEGORY_ID,
    note: '',
    tags: [],
    origin: 'normal',
    fx_to_main: null,
    fee_of: null,
    to_amount: null,
    to_currency: null,
    to_fx_to_main: null,
    deleted_at: null,
    created_by: createdBy,
    created_at: Timestamp.fromMillis(Date.UTC(2026, 10, 30, 3)),
  };
}

/** The content of a transfer [from] → [to], created by [createdBy]. */
function transferContent(id: string, createdBy: string, from: string, to: string): Record<string, unknown> {
  return { ...expenseContent(id, createdBy, from), kind: 'transfer', to_account_id: to, category_id: null };
}

/** A new expense as the app creates it. */
function newExpense(id: string, uid: string, account = ACCOUNT_A): Record<string, unknown> {
  return { ...expenseContent(id, uid, account), ...stamp('create', uid) };
}

/** A new account as the app creates it. */
function newAccount(id: string, uid: string): Record<string, unknown> {
  return {
    id,
    name: 'Ví',
    type: 'cash',
    initial_balance: 0,
    currency: 'VND',
    group_id: null,
    linked_account_id: null,
    include_in_total: true,
    hidden: false,
    deleted_at: null,
    created_by: uid,
    created_at: ago(0),
    ...stamp('create', uid),
  };
}

/** A group the role-table households have. */
const GROUP = 'group-1';

/** A new account group as the app creates it. */
function newAccountGroup(id: string, uid: string): Record<string, unknown> {
  return {
    id,
    name: 'Ngân hàng',
    sort_order: 0,
    default_for_type: 'bank',
    deleted_at: null,
    created_by: uid,
    created_at: ago(0),
    ...stamp('create', uid),
  };
}

/** A new category as the app creates it. */
function newCategory(id: string, uid: string, kind = 'expense'): Record<string, unknown> {
  return {
    id,
    name: 'Xăng xe',
    kind,
    parent_id: null,
    sort_order: 13,
    hidden: false,
    deleted_at: null,
    created_by: uid,
    created_at: ago(0),
    ...stamp('create', uid),
  };
}

/** A template the role-table households have. */
const TEMPLATE = 'tpl-1';

/** A new transaction template of [kind] as the app creates it. */
function newTemplate(
  id: string,
  uid: string,
  kind = 'expense',
  extra: Record<string, unknown> = {},
): Record<string, unknown> {
  return {
    id,
    name: 'Đi chợ',
    kind,
    amount: 45000,
    currency: 'VND',
    account_id: ACCOUNT_A,
    to_account_id: kind === 'transfer' ? ACCOUNT_B : null,
    category_id: kind === 'transfer' ? null : ROLE_CATEGORY_ID,
    note: '',
    tags: [],
    sort_order: 0,
    deleted_at: null,
    created_by: uid,
    created_at: ago(0),
    ...stamp('create', uid),
    ...extra,
  };
}

/** A new history entry of [transactionId] as the app creates it. */
function newHistory(id: string, uid: string, transactionId = TX, op = 'update'): Record<string, unknown> {
  return {
    id,
    transaction_id: transactionId,
    before: expenseContent(transactionId, uid),
    after: expenseContent(transactionId, uid),
    created_by: uid,
    created_at: ago(0),
    ...stamp(op, uid),
  };
}

/** The stored protocol fields of a seeded document. */
function stored(
  op: string,
  uid: string,
  { writeId = 'w-stored', editedAt = ago(10 * MINUTE), serverAt = ago(10 * MINUTE), schema = 1 } = {},
): Record<string, unknown> {
  return {
    write_op: op,
    write_id: writeId,
    edited_at: editedAt,
    updated_by: uid,
    schema_version: schema,
    server_updated_at: serverAt,
  };
}

/** Seeds the two shared accounts of every test household. */
async function seedAccounts(admin: AdminDb, hid: string): Promise<void> {
  for (const id of [ACCOUNT_A, ACCOUNT_B]) {
    await admin.doc(`households/${hid}/accounts/${id}`).set({
      ...newAccount(id, OWNER),
      created_at: ago(DAY),
      ...stored('create', OWNER),
    });
  }
}

/** The household of one test, seeded with the shared accounts and [seed]. */
async function household(name: string, seed?: (admin: AdminDb, hid: string) => Promise<void>): Promise<string> {
  const hid = `ledger-${name}-${RUN_ID}`;
  await seedRoleHousehold(testEnv, hid, {
    seed: async (admin, id) => {
      await seedAccounts(admin, id);
      if (seed !== undefined) await seed(admin, id);
    },
  });
  return hid;
}

function dbOf(uid: string): RoleDb {
  return testEnv.authenticatedContext(uid).firestore();
}

/** Seeds expense [TX] created by [createdBy] in the shared book. */
function seedExpense(
  createdBy = OWNER,
  extra: Record<string, unknown> = {},
): (admin: AdminDb, hid: string) => Promise<void> {
  return (admin, hid) =>
    admin.doc(`households/${hid}/transactions/${TX}`).set({
      ...expenseContent(TX, createdBy),
      ...stored('create', createdBy),
      ...extra,
    });
}

async function setMinWriteSchema(value: number): Promise<void> {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await context.firestore().doc('config/app').set({ min_write_schema: value }, { merge: true });
  });
}

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: rulesFile('firestore.rules'), ...firestoreEmulator() },
  });
  await testEnv.clearFirestore();
  await setMinWriteSchema(1);
});

after(async () => {
  await testEnv.cleanup();
});

describe('ledger role table (Story 3.2)', () => {
  const seed = async (admin: AdminDb, hid: string): Promise<void> => {
    await seedAccounts(admin, hid);
    await seedExpense(OTHER_MEMBER_UID)(admin, hid);
    await admin.doc(`households/${hid}/history/h-1`).set({ ...newHistory('h-1', OTHER_MEMBER_UID), ...stored('update', OTHER_MEMBER_UID) });
    await admin
      .doc(`households/${hid}/account_groups/${GROUP}`)
      .set({ ...newAccountGroup(GROUP, OWNER), created_at: ago(DAY), ...stored('create', OWNER) });
    await admin
      .doc(`households/${hid}/templates/${TEMPLATE}`)
      .set({ ...newTemplate(TEMPLATE, OTHER_MEMBER_UID), created_at: ago(DAY), ...stored('create', OTHER_MEMBER_UID) });
  };
  /** Seeds a fund, a transaction and a history entry in every member's private zone. */
  const seedZones = async (admin: AdminDb, hid: string): Promise<void> => {
    await seed(admin, hid);
    for (const uid of Object.values(ROLE_UIDS)) {
      const zone = `households/${hid}/private/${membershipIdOf(uid)}`;
      await admin.doc(`${zone}/accounts/${FUND}`).set({ ...newAccount(FUND, uid), ...stored('create', uid) });
      await admin.doc(`${zone}/transactions/${TX}`).set({ ...expenseContent(TX, uid, FUND), ...stored('create', uid) });
    }
  };
  /** Seeds an account deleted 400 days ago, on top of [seed] (Story 3.16). */
  const seedDeletedAccount = async (admin: AdminDb, hid: string): Promise<void> => {
    await seed(admin, hid);
    await admin.doc(`households/${hid}/accounts/acc-gone`).set({
      ...newAccount('acc-gone', OWNER),
      created_at: ago(500 * DAY),
      deleted_at: ago(400 * DAY),
      ...stored('delete', OWNER, { serverAt: ago(400 * DAY), editedAt: ago(400 * DAY) }),
    });
  };
  /** Seeds a shared fund in the shared book, on top of [seed]. */
  const seedSharedFund = async (admin: AdminDb, hid: string): Promise<void> => {
    await seed(admin, hid);
    await admin.doc(`households/${hid}/accounts/${SHARED_FUND}`).set({
      ...newAccount(SHARED_FUND, OWNER),
      name: 'Quỹ du lịch',
      type: 'fund',
      group_id: GROUP,
      created_at: ago(DAY),
      ...stored('create', OWNER),
    });
  };
  const zoneOf = (hid: string, uid: string): string => `households/${hid}/private/${membershipIdOf(uid)}`;

  const cases: [string, readonly ('owner' | 'editor' | 'locked_editor' | 'viewer')[], Parameters<typeof expectRoleAccess>[1]['attempt'], ((admin: AdminDb, hid: string) => Promise<void>)?][] = [
    // The shared book.
    ['get-transaction', READERS, ({ db, hid }) => db.doc(`households/${hid}/transactions/${TX}`).get(), seed],
    ['list-transactions', READERS, ({ db, hid }) => db.collection(`households/${hid}/transactions`).get(), seed],
    [
      'create-transaction',
      RECORDERS,
      ({ db, hid, uid }) => db.doc(`households/${hid}/transactions/tx-new`).set(newExpense('tx-new', uid)),
      seed,
    ],
    [
      'create-income',
      RECORDERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/transactions/tx-income`)
          .set({ ...newExpense('tx-income', uid), kind: 'income', category_id: 'cat-income' }),
      seed,
    ],
    [
      // Story 3.9: a transfer and its fee expense, one batch with one write_id.
      'create-transfer-with-fee',
      RECORDERS,
      ({ db, hid, uid }) => {
        const writeId = `w-transfer-fee-${++writeCount}`;
        const batch = db.batch();
        batch.set(db.doc(`households/${hid}/transactions/tx-transfer`), {
          ...transferContent('tx-transfer', uid, ACCOUNT_A, ACCOUNT_B),
          amount: 2000000,
          ...stamp('create', uid, { writeId }),
        });
        batch.set(db.doc(`households/${hid}/transactions/tx-transfer-fee`), {
          ...expenseContent('tx-transfer-fee', uid, ACCOUNT_A),
          amount: 3300,
          origin: 'fee',
          fee_of: 'tx-transfer',
          ...stamp('create', uid, { writeId }),
        });
        return batch.commit();
      },
      seed,
    ],
    [
      'update-transaction',
      RECORDERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/transactions/${TX}`)
          .set({ note: 'Cơm trưa', ...stamp('update', uid) }, { merge: true }),
      seed,
    ],
    [
      'delete-transaction-for-real',
      NOBODY,
      ({ db, hid }) => db.doc(`households/${hid}/transactions/${TX}`).delete(),
      seed,
    ],
    ['get-history', READERS, ({ db, hid }) => db.doc(`households/${hid}/history/h-1`).get(), seed],
    [
      'create-history',
      RECORDERS,
      ({ db, hid, uid }) => db.doc(`households/${hid}/history/h-new`).set(newHistory('h-new', uid)),
      seed,
    ],
    ['get-account', READERS, ({ db, hid }) => db.doc(`households/${hid}/accounts/${ACCOUNT_A}`).get(), seed],
    [
      'create-account',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) => db.doc(`households/${hid}/accounts/acc-new`).set(newAccount('acc-new', uid)),
      seed,
    ],
    [
      'update-account',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/accounts/${ACCOUNT_A}`)
          .set({ name: 'Ví mới', ...stamp('update', uid) }, { merge: true }),
      seed,
    ],
    // Delete and restore a money account (Story 3.16): the owner only.
    [
      'soft-delete-account',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/accounts/${ACCOUNT_A}`)
          .set({ deleted_at: ago(0), ...stamp('delete', uid) }, { merge: true }),
      seed,
    ],
    [
      'restore-account',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) =>
        db.doc(`households/${hid}/accounts/acc-gone`).set({ deleted_at: null, ...stamp('restore', uid) }, { merge: true }),
      seedDeletedAccount,
    ],
    // Shared funds (Story 3.5): accounts of type fund; archiving is hiding.
    [
      'create-fund',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/accounts/fund-new`)
          .set({ ...newAccount('fund-new', uid), name: 'Quỹ chi tiêu nhà', type: 'fund', group_id: GROUP }),
      seed,
    ],
    [
      'archive-fund',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/accounts/${SHARED_FUND}`)
          .set({ hidden: true, ...stamp('update', uid) }, { merge: true }),
      seedSharedFund,
    ],
    // Account groups (Story 3.4).
    ['get-account-group', READERS, ({ db, hid }) => db.doc(`households/${hid}/account_groups/${GROUP}`).get(), seed],
    ['list-account-groups', READERS, ({ db, hid }) => db.collection(`households/${hid}/account_groups`).get(), seed],
    [
      'create-account-group',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) => db.doc(`households/${hid}/account_groups/group-new`).set(newAccountGroup('group-new', uid)),
      seed,
    ],
    [
      'update-account-group',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/account_groups/${GROUP}`)
          .set({ name: 'Thẻ', sort_order: 2, ...stamp('update', uid) }, { merge: true }),
      seed,
    ],
    [
      'soft-delete-account-group',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/account_groups/${GROUP}`)
          .set({ deleted_at: ago(0), ...stamp('delete', uid) }, { merge: true }),
      seed,
    ],
    [
      'delete-account-group-for-real',
      NOBODY,
      ({ db, hid }) => db.doc(`households/${hid}/account_groups/${GROUP}`).delete(),
      seed,
    ],
    // Categories (Story 3.6); every household has ROLE_CATEGORY_ID, seeded
    // with the write protocol as `createHousehold` does.
    ['get-category', READERS, ({ db, hid }) => db.doc(`households/${hid}/categories/${ROLE_CATEGORY_ID}`).get(), seed],
    ['list-categories', READERS, ({ db, hid }) => db.collection(`households/${hid}/categories`).get(), seed],
    [
      'create-category',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) => db.doc(`households/${hid}/categories/cat-new`).set(newCategory('cat-new', uid)),
      seed,
    ],
    [
      'create-subcategory',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/categories/cat-sub`)
          .set({ ...newCategory('cat-sub', uid), name: 'Đi chợ', parent_id: ROLE_CATEGORY_ID, sort_order: 0 }),
      seed,
    ],
    [
      'update-category',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/categories/${ROLE_CATEGORY_ID}`)
          .set({ name: 'Ăn ngoài', sort_order: 3, ...stamp('update', uid) }, { merge: true }),
      seed,
    ],
    [
      'hide-category',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/categories/${ROLE_CATEGORY_ID}`)
          .set({ hidden: true, ...stamp('update', uid) }, { merge: true }),
      seed,
    ],
    [
      'delete-category-for-real',
      NOBODY,
      ({ db, hid }) => db.doc(`households/${hid}/categories/${ROLE_CATEGORY_ID}`).delete(),
      seed,
    ],
    // Transaction templates (Story 3.14), written like transactions; the
    // seeded template is another member's, so any recorder edits any one.
    ['get-template', READERS, ({ db, hid }) => db.doc(`households/${hid}/templates/${TEMPLATE}`).get(), seed],
    ['list-templates', READERS, ({ db, hid }) => db.collection(`households/${hid}/templates`).get(), seed],
    [
      'create-template',
      RECORDERS,
      ({ db, hid, uid }) => db.doc(`households/${hid}/templates/tpl-new`).set(newTemplate('tpl-new', uid)),
      seed,
    ],
    [
      'update-template',
      RECORDERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/templates/${TEMPLATE}`)
          .set({ name: 'Đổ xăng', amount: 60000, ...stamp('update', uid) }, { merge: true }),
      seed,
    ],
    [
      'soft-delete-template',
      RECORDERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/templates/${TEMPLATE}`)
          .set({ deleted_at: ago(0), ...stamp('delete', uid) }, { merge: true }),
      seed,
    ],
    [
      'delete-template-for-real',
      NOBODY,
      ({ db, hid }) => db.doc(`households/${hid}/templates/${TEMPLATE}`).delete(),
      seed,
    ],
    // Each actor's own private zone.
    ['get-own-private-transaction', READERS, ({ db, hid, uid }) => db.doc(`${zoneOf(hid, uid)}/transactions/${TX}`).get(), seedZones],
    ['list-own-private-accounts', READERS, ({ db, hid, uid }) => db.collection(`${zoneOf(hid, uid)}/accounts`).get(), seedZones],
    [
      'create-own-private-transaction',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) => db.doc(`${zoneOf(hid, uid)}/transactions/tx-new`).set(newExpense('tx-new', uid, FUND)),
      seedZones,
    ],
    [
      'update-own-private-transaction',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) =>
        db.doc(`${zoneOf(hid, uid)}/transactions/${TX}`).set({ note: 'Riêng', ...stamp('update', uid) }, { merge: true }),
      seedZones,
    ],
    [
      'create-own-private-fund',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) => db.doc(`${zoneOf(hid, uid)}/accounts/fund-new`).set(newAccount('fund-new', uid)),
      seedZones,
    ],
    [
      'update-own-private-fund',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) =>
        db.doc(`${zoneOf(hid, uid)}/accounts/${FUND}`).set({ name: 'Quỹ mới', ...stamp('update', uid) }, { merge: true }),
      seedZones,
    ],
    [
      'delete-own-private-fund',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) =>
        db.doc(`${zoneOf(hid, uid)}/accounts/${FUND}`).set({ deleted_at: ago(0), ...stamp('delete', uid) }, { merge: true }),
      seedZones,
    ],
    [
      'create-own-private-history',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) => db.doc(`${zoneOf(hid, uid)}/history/h-new`).set(newHistory('h-new', uid)),
      seedZones,
    ],
    [
      'create-own-transfer-side',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) =>
        db.doc(`${zoneOf(hid, uid)}/transfer_sides/tx-new`).set({
          id: 'tx-new',
          side: 'source',
          fund_id: FUND,
          created_by: uid,
          created_at: ago(0),
          ...stamp('create', uid),
        }),
      seedZones,
    ],
    [
      'delete-own-private-transaction-for-real',
      NOBODY,
      ({ db, hid, uid }) => db.doc(`${zoneOf(hid, uid)}/transactions/${TX}`).delete(),
      seedZones,
    ],
    [
      'write-own-zone-document',
      NOBODY,
      ({ db, hid, uid }) => db.doc(zoneOf(hid, uid)).set({ default_receiving_fund_id: FUND }),
      seedZones,
    ],
  ];

  for (const [prefix, allowed, attempt, seedCase] of cases) {
    it(`${prefix}: ${allowed.length === 0 ? 'nobody' : allowed.join(', ')}`, async () => {
      await expectRoleAccess(testEnv, { prefix: `ledger-${prefix}`, allowed, attempt, seed: seedCase });
    });
  }
});

describe('private zone of another member (AD-3)', () => {
  it('refuses the owner reading or writing an editor zone; the editor may', async () => {
    const transferSide = (uid: string, id: string): Record<string, unknown> => ({
      id,
      side: 'source',
      fund_id: FUND,
      created_by: uid,
      created_at: ago(0),
      ...stamp('create', uid),
    });
    const hid = await household('other-zone', async (admin, id) => {
      const zone = `households/${id}/private/${membershipIdOf(EDITOR)}`;
      await admin.doc(`${zone}/accounts/${FUND}`).set({ ...newAccount(FUND, EDITOR), ...stored('create', EDITOR) });
      await admin.doc(`${zone}/transactions/${TX}`).set({ ...expenseContent(TX, EDITOR, FUND), ...stored('create', EDITOR) });
      await admin.doc(`${zone}/history/h-1`).set({ ...newHistory('h-1', EDITOR), ...stored('update', EDITOR) });
      await admin.doc(`${zone}/transfer_sides/${TX}`).set({ ...transferSide(EDITOR, TX), ...stored('create', EDITOR) });
    });
    const zone = `households/${hid}/private/${membershipIdOf(EDITOR)}`;
    const owner = dbOf(OWNER);
    const editor = dbOf(EDITOR);
    for (const [collection, id] of [
      ['accounts', FUND],
      ['transactions', TX],
      ['history', 'h-1'],
      ['transfer_sides', TX],
    ]) {
      await assertFails(owner.doc(`${zone}/${collection}/${id}`).get());
      await assertFails(owner.collection(`${zone}/${collection}`).get());
      await assertSucceeds(editor.doc(`${zone}/${collection}/${id}`).get());
      await assertSucceeds(editor.collection(`${zone}/${collection}`).get());
    }
    await assertFails(owner.doc(`${zone}/accounts/fund-x`).set(newAccount('fund-x', OWNER)));
    await assertFails(owner.doc(`${zone}/transactions/tx-x`).set(newExpense('tx-x', OWNER, FUND)));
    await assertFails(owner.doc(`${zone}/history/h-x`).set(newHistory('h-x', OWNER)));
    await assertFails(owner.doc(`${zone}/transfer_sides/tx-x`).set(transferSide(OWNER, 'tx-x')));
    await assertSucceeds(editor.doc(`${zone}/transactions/tx-x`).set(newExpense('tx-x', EDITOR, FUND)));
    await assertSucceeds(editor.doc(`${zone}/history/h-x`).set(newHistory('h-x', EDITOR)));
    await assertSucceeds(editor.doc(`${zone}/transfer_sides/tx-x`).set(transferSide(EDITOR, 'tx-x')));
  });

  it('refuses a member whose membership ended in their old zone', async () => {
    for (const actor of ['left', 'removed'] as const) {
      const uid = ROLE_UIDS[actor];
      const hid = await household(`ended-zone-${actor}`, async (admin, id) => {
        const zone = `households/${id}/private/${membershipIdOf(uid)}`;
        await admin.doc(`${zone}/accounts/${FUND}`).set({ ...newAccount(FUND, uid), ...stored('create', uid) });
      });
      const zone = `households/${hid}/private/${membershipIdOf(uid)}`;
      const db = dbOf(uid);
      await assertFails(db.doc(`${zone}/accounts/${FUND}`).get());
      await assertFails(db.doc(`${zone}/accounts/fund-x`).set(newAccount('fund-x', uid)));
    }
  });

  it('refuses private transactions with a fund alias', async () => {
    const hid = await household('zone-alias');
    const zone = `households/${hid}/private/${membershipIdOf(OWNER)}`;
    await assertFails(
      dbOf(OWNER)
        .doc(`${zone}/transactions/tx-x`)
        .set({ ...newExpense('tx-x', OWNER), kind: 'transfer', to_account_id: 'pf:m-x', category_id: null }),
    );
  });
});

describe('write protocol (AD-12)', () => {
  const txPath = (hid: string, id = TX): string => `households/${hid}/transactions/${id}`;

  it('server_updated_at must be the request time', async () => {
    const hid = await household('stamped');
    const db = dbOf(OWNER);
    await assertFails(db.doc(txPath(hid, 'a')).set({ ...newExpense('a', OWNER), server_updated_at: ago(0) }));
    await assertSucceeds(db.doc(txPath(hid, 'a')).set(newExpense('a', OWNER)));
  });

  it('create only on a missing document; every other operation only on an existing one', async () => {
    const hid = await household('exists', seedExpense());
    const db = dbOf(OWNER);
    await assertFails(db.doc(txPath(hid)).set(newExpense(TX, OWNER)));
    await assertFails(db.doc(txPath(hid, 'missing')).set({ ...expenseContent('missing', OWNER), ...stamp('update', OWNER) }));
    await assertFails(
      db.doc(txPath(hid, 'missing')).set({ ...expenseContent('missing', OWNER), ...stamp('delete', OWNER), deleted_at: ago(0) }),
    );
    await assertFails(db.doc(txPath(hid, 'missing')).set({ ...expenseContent('missing', OWNER), ...stamp('restore', OWNER) }));
    await assertFails(db.doc(txPath(hid, 'missing')).set({ ...expenseContent('missing', OWNER), ...stamp('repin', OWNER) }));
    await assertSucceeds(db.doc(txPath(hid)).set({ note: 'x', ...stamp('update', OWNER) }, { merge: true }));
    await assertFails(db.doc(txPath(hid)).set({ note: 'y', ...stamp('move_out', OWNER) }, { merge: true }));
  });

  it('id, created_by, created_at and kind never change', async () => {
    const hid = await household('immutable', seedExpense());
    const db = dbOf(OWNER);
    for (const change of [
      { id: 'other' },
      { created_by: EDITOR },
      { created_at: ago(0) },
      { kind: 'income' },
    ]) {
      await assertFails(db.doc(txPath(hid)).set({ ...change, ...stamp('update', OWNER) }, { merge: true }));
    }
    await assertSucceeds(db.doc(txPath(hid)).set({ amount: 1, ...stamp('update', OWNER) }, { merge: true }));
  });

  it('keeps the identity of a deleted document too', async () => {
    const hid = await household('immutable-deleted', seedExpense(OWNER, { deleted_at: ago(MINUTE), ...stored('delete', OWNER, { serverAt: ago(MINUTE) }) }));
    const db = dbOf(OWNER);
    await assertFails(db.doc(txPath(hid)).set({ deleted_at: null, kind: 'income', ...stamp('restore', OWNER) }, { merge: true }));
    await assertSucceeds(db.doc(txPath(hid)).set({ deleted_at: null, ...stamp('restore', OWNER) }, { merge: true }));
  });

  it('schema_version never goes back and is at least config/app.min_write_schema', async () => {
    const hid = await household('schema', seedExpense(OWNER, stored('create', OWNER, { schema: 2 })));
    const db = dbOf(OWNER);
    await assertFails(db.doc(txPath(hid)).set({ note: 'x', ...stamp('update', OWNER) }, { merge: true }));
    await assertSucceeds(
      db.doc(txPath(hid)).set({ note: 'x', ...stamp('update', OWNER), schema_version: 2 }, { merge: true }),
    );
    await assertFails(db.doc(txPath(hid, 'zero')).set({ ...newExpense('zero', OWNER), schema_version: 0 }));
    await setMinWriteSchema(2);
    try {
      await assertFails(db.doc(txPath(hid, 'old')).set(newExpense('old', OWNER)));
      await assertSucceeds(db.doc(txPath(hid, 'new')).set({ ...newExpense('new', OWNER), schema_version: 2 }));
    } finally {
      await setMinWriteSchema(1);
    }
  });

  it('update needs a later edited_at, at most 5 minutes ahead of the server', async () => {
    const editedAt = ago(10 * MINUTE);
    const hid = await household('edited-at', seedExpense(OWNER, stored('create', OWNER, { editedAt })));
    const db = dbOf(OWNER);
    const update = (at: Timestamp): Promise<void> =>
      db.doc(txPath(hid)).set({ note: `at ${at.toMillis()}`, ...stamp('update', OWNER, { editedAt: at }) }, { merge: true });
    await assertFails(update(editedAt));
    await assertFails(update(ago(20 * MINUTE)));
    await assertFails(update(ago(-10 * MINUTE)));
    await assertSucceeds(update(ago(-2 * MINUTE)));
  });

  it('create refuses an edited_at more than 5 minutes ahead', async () => {
    const hid = await household('edited-at-create');
    const db = dbOf(OWNER);
    await assertFails(db.doc(txPath(hid, 'a')).set({ ...newExpense('a', OWNER), edited_at: ago(-10 * MINUTE) }));
    await assertSucceeds(db.doc(txPath(hid, 'a')).set({ ...newExpense('a', OWNER), edited_at: ago(-2 * MINUTE) }));
  });

  it('nobody deletes for real', async () => {
    const hid = await household('real-delete', seedExpense());
    await assertFails(dbOf(OWNER).doc(txPath(hid)).delete());
    await assertFails(dbOf(OWNER).doc(`households/${hid}/accounts/${ACCOUNT_A}`).delete());
  });

  it('delete changes only deleted_at and the protocol fields; a deleted document refuses update', async () => {
    const hid = await household('soft-delete', seedExpense());
    const db = dbOf(OWNER);
    await assertFails(db.doc(txPath(hid)).set({ deleted_at: ago(0), note: 'x', ...stamp('delete', OWNER) }, { merge: true }));
    await assertFails(db.doc(txPath(hid)).set({ deleted_at: null, ...stamp('delete', OWNER) }, { merge: true }));
    await assertSucceeds(db.doc(txPath(hid)).set({ deleted_at: ago(0), ...stamp('delete', OWNER) }, { merge: true }));
    await assertFails(db.doc(txPath(hid)).set({ deleted_at: ago(0), ...stamp('delete', OWNER) }, { merge: true }));
    await assertFails(
      db.doc(txPath(hid)).set({ note: 'x', ...stamp('update', OWNER, { editedAt: ago(-MINUTE) }) }, { merge: true }),
    );
    await assertFails(
      db.doc(txPath(hid)).set({ deleted_at: null, note: 'x', ...stamp('update', OWNER, { editedAt: ago(-MINUTE) }) }, { merge: true }),
    );
  });

  it('delete wins over an edit in either order, and the document is restored after', async () => {
    // Device B deleted at T1; device A edited at T2 > T1 and reached the server first.
    const t1 = ago(10 * MINUTE);
    const t2 = ago(5 * MINUTE);
    const hid = await household('delete-wins', seedExpense(OWNER, { note: 'edited', ...stored('update', OWNER, { editedAt: t2 }) }));
    const db = dbOf(OWNER);
    await assertSucceeds(
      db.doc(txPath(hid)).set({ deleted_at: t1, ...stamp('delete', OWNER, { editedAt: t1 }) }, { merge: true }),
    );
    // The other order: the edit at T2 reaches the server after the delete at T1.
    await assertFails(
      db.doc(txPath(hid)).set({ note: 'late edit', ...stamp('update', OWNER, { editedAt: ago(-MINUTE) }) }, { merge: true }),
    );
    await assertSucceeds(db.doc(txPath(hid)).set({ deleted_at: null, ...stamp('restore', OWNER) }, { merge: true }));
  });

  it('restore within 30 days of the deletion, not after; accounts any time', async () => {
    const deleted = (serverAt: Timestamp): Record<string, unknown> => ({
      deleted_at: serverAt,
      ...stored('delete', OWNER, { serverAt, editedAt: serverAt }),
    });
    const hid = await household('restore', async (admin, id) => {
      await seedExpense(OWNER, deleted(ago(29 * DAY)))(admin, id);
      await admin.doc(txPath(id, 'old')).set({ ...expenseContent('old', OWNER), ...deleted(ago(31 * DAY)) });
      await admin.doc(`households/${id}/accounts/acc-old`).set({ ...newAccount('acc-old', OWNER), ...deleted(ago(400 * DAY)) });
      await admin
        .doc(`households/${id}/private/${membershipIdOf(OWNER)}/accounts/fund-old`)
        .set({ ...newAccount('fund-old', OWNER), ...deleted(ago(400 * DAY)) });
    });
    const db = dbOf(OWNER);
    const restore = { deleted_at: null, ...stamp('restore', OWNER) };
    await assertFails(db.doc(txPath(hid, 'old')).set(restore, { merge: true }));
    await assertFails(db.doc(txPath(hid)).set({ ...restore, note: 'x' }, { merge: true }));
    await assertSucceeds(db.doc(txPath(hid)).set(restore, { merge: true }));
    await assertFails(db.doc(txPath(hid)).set({ deleted_at: null, ...stamp('restore', OWNER) }, { merge: true }));
    await assertSucceeds(db.doc(`households/${hid}/accounts/acc-old`).set(restore, { merge: true }));
    await assertSucceeds(
      db
        .doc(`households/${hid}/private/${membershipIdOf(OWNER)}/accounts/fund-old`)
        .set({ deleted_at: null, ...stamp('restore', OWNER) }, { merge: true }),
    );
  });

  it('create needs a known kind, in the shared book and a private zone', async () => {
    const hid = await household('kind', async (admin, id) => {
      const zone = `households/${id}/private/${membershipIdOf(OWNER)}`;
      await admin.doc(`${zone}/accounts/${FUND}`).set({ ...newAccount(FUND, OWNER), ...stored('create', OWNER) });
    });
    const zone = `households/${hid}/private/${membershipIdOf(OWNER)}`;
    const db = dbOf(OWNER);
    await assertFails(db.doc(txPath(hid, 'a')).set({ ...newExpense('a', OWNER), kind: 'gift' }));
    await assertFails(db.doc(`${zone}/transactions/a`).set({ ...newExpense('a', OWNER, FUND), kind: 'gift' }));
    await assertSucceeds(db.doc(txPath(hid, 'a')).set(newExpense('a', OWNER)));
    await assertSucceeds(db.doc(`${zone}/transactions/a`).set(newExpense('a', OWNER, FUND)));
  });

  it('created_by and updated_by are the caller', async () => {
    const hid = await household('caller', seedExpense());
    const db = dbOf(OWNER);
    await assertFails(db.doc(txPath(hid, 'a')).set({ ...newExpense('a', OWNER), created_by: EDITOR }));
    await assertFails(db.doc(txPath(hid, 'a')).set({ ...newExpense('a', OWNER), updated_by: EDITOR }));
    await assertFails(db.doc(txPath(hid)).set({ note: 'x', ...stamp('update', OWNER), updated_by: EDITOR }, { merge: true }));
    await assertFails(
      db.doc(`households/${hid}/accounts/acc-x`).set({ ...newAccount('acc-x', OWNER), created_by: EDITOR }),
    );
    await assertSucceeds(db.doc(txPath(hid, 'a')).set(newExpense('a', OWNER)));
  });

  it('takes the same update, delete or restore sent again', async () => {
    const editedAt = ago(MINUTE);
    const historyEntry = { ...newHistory('h-1', OWNER), created_at: editedAt };
    const hid = await household('resend', async (admin, id) => {
      await seedExpense(OWNER, { note: 'sent', ...stored('update', OWNER, { writeId: 'w-u', editedAt }) })(admin, id);
      await admin.doc(txPath(id, 'del')).set({
        ...expenseContent('del', OWNER),
        deleted_at: editedAt,
        ...stored('delete', OWNER, { writeId: 'w-d', editedAt }),
      });
      await admin.doc(txPath(id, 'res')).set({
        ...expenseContent('res', OWNER),
        ...stored('restore', OWNER, { writeId: 'w-r', editedAt }),
      });
      await admin
        .doc(`households/${id}/history/h-1`)
        .set({ ...historyEntry, ...stored('update', OWNER, { writeId: 'w-u', editedAt }) });
    });
    const db = dbOf(OWNER);
    // Not later than the stored edit, so only taken as the same write sent again.
    await assertSucceeds(
      db.doc(txPath(hid)).set({ note: 'sent', ...stamp('update', OWNER, { writeId: 'w-u', editedAt }) }, { merge: true }),
    );
    await assertFails(
      db.doc(txPath(hid)).set({ note: 'sent', ...stamp('update', OWNER, { writeId: 'w-other', editedAt }) }, { merge: true }),
    );
    await assertSucceeds(
      db.doc(txPath(hid, 'del')).set({ deleted_at: editedAt, ...stamp('delete', OWNER, { writeId: 'w-d', editedAt }) }, { merge: true }),
    );
    await assertSucceeds(
      db.doc(txPath(hid, 'res')).set({ deleted_at: null, ...stamp('restore', OWNER, { writeId: 'w-r', editedAt }) }, { merge: true }),
    );
    await assertFails(
      db.doc(txPath(hid, 'res')).set({ deleted_at: null, ...stamp('restore', OWNER, { writeId: 'w-x', editedAt }) }, { merge: true }),
    );
    // A write shaped as a resend must not change anything else.
    await assertFails(
      db.doc(txPath(hid)).set({ note: 'changed', ...stamp('update', OWNER, { writeId: 'w-u', editedAt }) }, { merge: true }),
    );
    await assertFails(
      db.doc(txPath(hid, 'res')).set({ amount: 1, ...stamp('restore', OWNER, { writeId: 'w-r', editedAt }) }, { merge: true }),
    );
    await assertFails(
      db.doc(txPath(hid, 'del')).set({ deleted_at: null, ...stamp('delete', OWNER, { writeId: 'w-d', editedAt }) }, { merge: true }),
    );
    // A history entry is taken again only unchanged.
    const entry = { ...historyEntry, ...stamp('update', OWNER, { writeId: 'w-u', editedAt }) };
    await assertSucceeds(db.doc(`households/${hid}/history/h-1`).set(entry));
    await assertFails(db.doc(`households/${hid}/history/h-1`).set({ ...entry, transaction_id: 'other' }));
    await assertFails(
      db.doc(`households/${hid}/history/h-1`).set({ ...entry, ...stamp('update', OWNER, { writeId: 'w-x', editedAt }) }),
    );
  });

  it('a history entry records an update, delete or restore only', async () => {
    const hid = await household('history-op');
    const db = dbOf(OWNER);
    await assertFails(db.doc(`households/${hid}/history/h-c`).set(newHistory('h-c', OWNER, TX, 'create')));
    await assertFails(db.doc(`households/${hid}/history/h-d`).set({ ...newHistory('h-d', OWNER), id: 'other' }));
    await assertFails(db.doc(`households/${hid}/history/h-x`).set({ ...newHistory('h-x', OWNER), transaction_id: null }));
    await assertSucceeds(db.doc(`households/${hid}/history/h-r`).set(newHistory('h-r', OWNER, TX, 'restore')));
  });

  // Story 3.12: an edit that lost to a later one is kept in the history,
  // marked `rejected_version`, with the losing edit's `edited_at`.
  describe('a rejected version in the history (Story 3.12)', () => {
    const VIEWER = ROLE_UIDS.viewer;

    function rejectedEntry(id: string, uid: string, writeId?: string): Record<string, unknown> {
      const editedAt = ago(2 * MINUTE);
      return {
        ...newHistory(id, uid),
        after: { ...expenseContent(TX, uid), note: 'Bản bị từ chối' },
        created_at: ago(MINUTE),
        rejected_version: true,
        ...stamp('update', uid, { editedAt, ...(writeId === undefined ? {} : { writeId }) }),
      };
    }

    it('can be created by the owner and by an editor in the shared book', async () => {
      const hid = await household('rejected-shared', seedExpense(OWNER));
      for (const uid of [OWNER, EDITOR]) {
        const id = `h-rejected-${uid}`;
        await assertSucceeds(dbOf(uid).doc(`households/${hid}/history/${id}`).set(rejectedEntry(id, uid)));
      }
    });

    it("can be created in the editor's own private zone by its holder", async () => {
      const hid = await household('rejected-private');
      const zone = `households/${hid}/private/${membershipIdOf(EDITOR)}`;
      await assertSucceeds(dbOf(EDITOR).doc(`${zone}/history/h-rejected`).set(rejectedEntry('h-rejected', EDITOR)));
      await assertFails(dbOf(OWNER).doc(`${zone}/history/h-rejected-owner`).set(rejectedEntry('h-rejected-owner', OWNER)));
    });

    it('is refused for a viewer', async () => {
      const hid = await household('rejected-viewer', seedExpense(OWNER));
      await assertFails(dbOf(VIEWER).doc(`households/${hid}/history/h-rejected`).set(rejectedEntry('h-rejected', VIEWER)));
      const zone = `households/${hid}/private/${membershipIdOf(VIEWER)}`;
      await assertFails(dbOf(VIEWER).doc(`${zone}/history/h-rejected`).set(rejectedEntry('h-rejected', VIEWER)));
    });

    it('cannot be changed once created', async () => {
      const hid = await household('rejected-change', seedExpense(OWNER));
      const shared = `households/${hid}/history/h-rejected`;
      const zone = `households/${hid}/private/${membershipIdOf(EDITOR)}/history/h-rejected`;
      for (const [uid, path] of [
        [OWNER, shared],
        [EDITOR, zone],
      ] as const) {
        const db = dbOf(uid);
        const entry = rejectedEntry('h-rejected', uid, `w-rejected-${uid}`);
        await assertSucceeds(db.doc(path).set(entry));
        // A new write over it is refused, whatever it changes.
        await assertFails(db.doc(path).set({ rejected_version: false, ...stamp('update', uid) }, { merge: true }));
        await assertFails(
          db
            .doc(path)
            .set({ after: expenseContent(TX, uid), ...stamp('update', uid, { editedAt: ago(0) }) }, { merge: true }),
        );
        await assertFails(db.doc(path).set({ ...entry, rejected_version: false, ...stamp('update', uid) }));
        // So is the same write sent again with a change.
        await assertFails(db.doc(path).set({ ...entry, rejected_version: false, server_updated_at: serverTimestamp() }));
        await assertFails(
          db.doc(path).set({ ...entry, after: expenseContent(TX, uid), server_updated_at: serverTimestamp() }),
        );
        // The same write sent again, unchanged, is still taken.
        await assertSucceeds(db.doc(path).set({ ...entry, server_updated_at: serverTimestamp() }));
      }
    });
  });

  it('a transfer side is create only', async () => {
    const hid = await household('transfer-side');
    const db = dbOf(OWNER);
    const path = `households/${hid}/private/${membershipIdOf(OWNER)}/transfer_sides/tx-s`;
    const side = { id: 'tx-s', side: 'source', fund_id: FUND, created_by: OWNER, created_at: ago(0), ...stamp('create', OWNER) };
    await assertFails(db.doc(path).set({ ...side, side: 'middle' }));
    await assertSucceeds(db.doc(path).set(side));
    await assertFails(db.doc(path).set({ fund_id: 'fund-2', ...stamp('update', OWNER) }, { merge: true }));
    await assertFails(db.doc(path).set(side));
  });
});

describe('account groups (Story 3.4)', () => {
  const groupPath = (hid: string, id = GROUP): string => `households/${hid}/account_groups/${id}`;
  const editedAt = ago(10 * MINUTE);
  const seedGroup =
    (extra: Record<string, unknown> = {}) =>
    async (admin: AdminDb, hid: string): Promise<void> => {
      await admin.doc(groupPath(hid)).set({
        ...newAccountGroup(GROUP, OWNER),
        created_at: ago(DAY),
        ...stored('create', OWNER, { editedAt }),
        ...extra,
      });
    };

  it('nobody deletes a group for real', async () => {
    const hid = await household('group-real-delete', seedGroup());
    await assertFails(dbOf(OWNER).doc(groupPath(hid)).delete());
  });

  it('an update needs a later edited_at', async () => {
    const hid = await household('group-edited-at', seedGroup());
    const db = dbOf(OWNER);
    const update = (at: Timestamp): Promise<void> =>
      db.doc(groupPath(hid)).set({ name: `at ${at.toMillis()}`, ...stamp('update', OWNER, { editedAt: at }) }, { merge: true });
    await assertFails(update(editedAt));
    await assertFails(update(ago(20 * MINUTE)));
    await assertSucceeds(update(ago(0)));
  });

  it('create only on a missing document, with its own id, the caller as creator and the server time', async () => {
    const hid = await household('group-create', seedGroup());
    const db = dbOf(OWNER);
    await assertFails(db.doc(groupPath(hid)).set(newAccountGroup(GROUP, OWNER)));
    await assertFails(db.doc(groupPath(hid, 'g-x')).set({ ...newAccountGroup('g-x', OWNER), id: 'other' }));
    await assertFails(db.doc(groupPath(hid, 'g-y')).set({ ...newAccountGroup('g-y', OWNER), created_by: EDITOR }));
    await assertFails(db.doc(groupPath(hid, 'g-z')).set({ ...newAccountGroup('g-z', OWNER), server_updated_at: ago(0) }));
    await assertSucceeds(db.doc(groupPath(hid, 'g-ok')).set(newAccountGroup('g-ok', OWNER)));
  });

  it('a deleted group refuses an update and is restored within 30 days only', async () => {
    const deleted = (serverAt: Timestamp): Record<string, unknown> => ({
      deleted_at: serverAt,
      ...stored('delete', OWNER, { serverAt, editedAt: serverAt }),
    });
    const hid = await household('group-restore', async (admin, id) => {
      await seedGroup(deleted(ago(DAY)))(admin, id);
      await admin.doc(groupPath(id, 'g-old')).set({ ...newAccountGroup('g-old', OWNER), ...deleted(ago(31 * DAY)) });
    });
    const db = dbOf(OWNER);
    await assertFails(db.doc(groupPath(hid)).set({ name: 'x', ...stamp('update', OWNER) }, { merge: true }));
    await assertFails(db.doc(groupPath(hid, 'g-old')).set({ deleted_at: null, ...stamp('restore', OWNER) }, { merge: true }));
    await assertSucceeds(db.doc(groupPath(hid)).set({ deleted_at: null, ...stamp('restore', OWNER) }, { merge: true }));
  });
});

describe('money accounts delete and restore (Story 3.16)', () => {
  const accountPath = (hid: string, id = ACCOUNT_A): string => `households/${hid}/accounts/${id}`;
  const CARD = 'card-1';
  const seedCard = async (admin: AdminDb, hid: string): Promise<void> => {
    await admin.doc(accountPath(hid, CARD)).set({
      ...newAccount(CARD, OWNER),
      name: 'Thẻ',
      type: 'debit_card',
      linked_account_id: ACCOUNT_A,
      created_at: ago(DAY),
      ...stored('create', OWNER),
    });
  };

  it('the owner deletes an account with its debit card in one batch, changing only deleted_at, then restores both', async () => {
    const hid = await household('account-delete', seedCard);
    const db = dbOf(OWNER);
    // A delete that changes another field is refused.
    await assertFails(
      db.doc(accountPath(hid)).set({ deleted_at: ago(0), name: 'x', ...stamp('delete', OWNER) }, { merge: true }),
    );
    const deletedAt = ago(0);
    const deleteId = `w-delete-group-${++writeCount}`;
    const deletion = db.batch();
    for (const id of [ACCOUNT_A, CARD]) {
      deletion.set(
        db.doc(accountPath(hid, id)),
        { deleted_at: deletedAt, ...stamp('delete', OWNER, { writeId: deleteId, editedAt: deletedAt }) },
        { merge: true },
      );
    }
    await assertSucceeds(deletion.commit());
    const restoreId = `w-restore-group-${++writeCount}`;
    const restore = db.batch();
    for (const id of [ACCOUNT_A, CARD]) {
      restore.set(
        db.doc(accountPath(hid, id)),
        { deleted_at: null, ...stamp('restore', OWNER, { writeId: restoreId }) },
        { merge: true },
      );
    }
    await assertSucceeds(restore.commit());
  });

  it('a deleted account refuses an update, and a restore that changes another field', async () => {
    const hid = await household('account-deleted', async (admin, id) => {
      await admin
        .doc(accountPath(id, 'acc-gone'))
        .set({ ...newAccount('acc-gone', OWNER), deleted_at: ago(DAY), ...stored('delete', OWNER, { serverAt: ago(DAY) }) });
    });
    const db = dbOf(OWNER);
    await assertFails(db.doc(accountPath(hid, 'acc-gone')).set({ name: 'x', ...stamp('update', OWNER) }, { merge: true }));
    await assertFails(
      db.doc(accountPath(hid, 'acc-gone')).set({ deleted_at: null, hidden: true, ...stamp('restore', OWNER) }, { merge: true }),
    );
    await assertSucceeds(db.doc(accountPath(hid, 'acc-gone')).set({ deleted_at: null, ...stamp('restore', OWNER) }, { merge: true }));
  });

  it('restores an account deleted 400 days ago', async () => {
    const hid = await household('account-old', async (admin, id) => {
      await admin.doc(accountPath(id, 'acc-old')).set({
        ...newAccount('acc-old', OWNER),
        deleted_at: ago(400 * DAY),
        ...stored('delete', OWNER, { serverAt: ago(400 * DAY), editedAt: ago(400 * DAY) }),
      });
    });
    await assertSucceeds(
      dbOf(OWNER).doc(accountPath(hid, 'acc-old')).set({ deleted_at: null, ...stamp('restore', OWNER) }, { merge: true }),
    );
  });

  it('an editor neither deletes nor restores', async () => {
    const hid = await household('account-editor', async (admin, id) => {
      await admin.doc(accountPath(id, 'acc-gone')).set({ ...newAccount('acc-gone', OWNER), deleted_at: ago(DAY), ...stored('delete', OWNER) });
    });
    const db = dbOf(EDITOR);
    await assertFails(db.doc(accountPath(hid)).set({ deleted_at: ago(0), ...stamp('delete', EDITOR) }, { merge: true }));
    await assertFails(db.doc(accountPath(hid, 'acc-gone')).set({ deleted_at: null, ...stamp('restore', EDITOR) }, { merge: true }));
  });
});

describe('categories (Story 3.6)', () => {
  const categoryPath = (hid: string, id = 'cat-1'): string => `households/${hid}/categories/${id}`;
  const editedAt = ago(10 * MINUTE);
  const seedCategory =
    (extra: Record<string, unknown> = {}) =>
    async (admin: AdminDb, hid: string): Promise<void> => {
      await admin.doc(categoryPath(hid)).set({
        ...newCategory('cat-1', OWNER),
        created_at: ago(DAY),
        ...stored('create', OWNER, { editedAt }),
        ...extra,
      });
    };

  it('nobody deletes a category for real', async () => {
    const hid = await household('category-real-delete', seedCategory());
    await assertFails(dbOf(OWNER).doc(categoryPath(hid)).delete());
  });

  it('an update needs a later edited_at', async () => {
    const hid = await household('category-edited-at', seedCategory());
    const db = dbOf(OWNER);
    const update = (at: Timestamp): Promise<void> =>
      db
        .doc(categoryPath(hid))
        .set({ name: `at ${at.toMillis()}`, ...stamp('update', OWNER, { editedAt: at }) }, { merge: true });
    await assertFails(update(editedAt));
    await assertFails(update(ago(20 * MINUTE)));
    await assertSucceeds(update(ago(0)));
  });

  it('create only on a missing document, with its own id, the caller as creator and a known kind', async () => {
    const hid = await household('category-create', seedCategory());
    const db = dbOf(OWNER);
    await assertFails(db.doc(categoryPath(hid)).set(newCategory('cat-1', OWNER)));
    await assertFails(db.doc(categoryPath(hid, 'c-x')).set({ ...newCategory('c-x', OWNER), id: 'other' }));
    await assertFails(db.doc(categoryPath(hid, 'c-y')).set({ ...newCategory('c-y', OWNER), created_by: EDITOR }));
    await assertFails(db.doc(categoryPath(hid, 'c-z')).set({ ...newCategory('c-z', OWNER), server_updated_at: ago(0) }));
    await assertFails(db.doc(categoryPath(hid, 'c-t')).set(newCategory('c-t', OWNER, 'transfer')));
    await assertFails(db.doc(categoryPath(hid, 'c-n')).set({ ...newCategory('c-n', OWNER), kind: null }));
    await assertSucceeds(db.doc(categoryPath(hid, 'c-in')).set(newCategory('c-in', OWNER, 'income')));
    await assertSucceeds(db.doc(categoryPath(hid, 'c-ex')).set(newCategory('c-ex', OWNER, 'expense')));
  });

  it('the kind never changes', async () => {
    const hid = await household('category-kind', seedCategory());
    const db = dbOf(OWNER);
    await assertFails(db.doc(categoryPath(hid)).set({ kind: 'income', ...stamp('update', OWNER) }, { merge: true }));
    await assertSucceeds(db.doc(categoryPath(hid)).set({ hidden: true, ...stamp('update', OWNER) }, { merge: true }));
  });

  it('the seed of createHousehold takes a later update', async () => {
    // Seeded with the server time as `edited_at`, as the Command does.
    const hid = await household('category-seeded', seedCategory({ edited_at: ago(MINUTE) }));
    await assertSucceeds(
      dbOf(OWNER)
        .doc(categoryPath(hid))
        .set({ parent_id: 'cat-0', sort_order: 0, ...stamp('update', OWNER) }, { merge: true }),
    );
  });
});

describe('templates (Story 3.14)', () => {
  const templatePath = (hid: string, id = TEMPLATE): string => `households/${hid}/templates/${id}`;
  const editedAt = ago(10 * MINUTE);
  const seedTemplate =
    (extra: Record<string, unknown> = {}) =>
    async (admin: AdminDb, hid: string): Promise<void> => {
      await admin.doc(templatePath(hid)).set({
        ...newTemplate(TEMPLATE, OWNER),
        created_at: ago(DAY),
        ...stored('create', OWNER, { editedAt }),
        ...extra,
      });
    };
  /** The whole template merged again, as the app sends an edit: no created_by or created_at. */
  const edit = (uid: string, changes: Record<string, unknown>, at = ago(0)): Record<string, unknown> => {
    const { created_by: _createdBy, created_at: _createdAt, ...content } = newTemplate(TEMPLATE, uid);
    return { ...content, ...changes, ...stamp('update', uid, { editedAt: at }) };
  };

  it('creates an expense without an amount and a transfer between two accounts', async () => {
    const hid = await household('template-create');
    const db = dbOf(EDITOR);
    const { amount: _amount, currency: _currency, ...noAmount } = newTemplate('t-expense', EDITOR);
    await assertSucceeds(db.doc(templatePath(hid, 't-expense')).set(noAmount));
    await assertSucceeds(db.doc(templatePath(hid, 't-income')).set(newTemplate('t-income', EDITOR, 'income')));
    await assertSucceeds(db.doc(templatePath(hid, 't-transfer')).set(newTemplate('t-transfer', EDITOR, 'transfer')));
  });

  it('create needs its own id and a known kind', async () => {
    const hid = await household('template-create-shape');
    const db = dbOf(OWNER);
    await assertFails(db.doc(templatePath(hid, 't-x')).set(newTemplate('t-x', OWNER, 'expense', { id: 'other' })));
    await assertFails(db.doc(templatePath(hid, 't-k')).set(newTemplate('t-k', OWNER, 'gift')));
  });

  it('account fields hold real accounts only, never a pf: alias', async () => {
    const hid = await household('template-refs');
    const db = dbOf(OWNER);
    const alias = `pf:${membershipIdOf(OWNER)}`;
    const create = (id: string, kind: string, extra: Record<string, unknown>): Promise<void> =>
      db.doc(templatePath(hid, id)).set(newTemplate(id, OWNER, kind, extra));
    await assertFails(create('r1', 'expense', { account_id: 'acc-missing' }));
    await assertFails(create('r2', 'expense', { account_id: alias }));
    await assertFails(create('r3', 'expense', { to_account_id: ACCOUNT_B }));
    await assertFails(create('r4', 'income', { to_account_id: ACCOUNT_B }));
    await assertFails(create('r5', 'transfer', { to_account_id: null }));
    const { to_account_id: _to, ...noDest } = newTemplate('r6', OWNER, 'transfer');
    await assertFails(db.doc(templatePath(hid, 'r6')).set(noDest));
    await assertFails(create('r7', 'transfer', { to_account_id: 'acc-missing' }));
    await assertFails(create('r8', 'transfer', { to_account_id: alias }));
    await assertFails(create('r9', 'transfer', { account_id: alias }));
    await assertSucceeds(create('r10', 'transfer', {}));
  });

  it('an update changing an account field is checked again', async () => {
    const hid = await household('template-refs-update', seedTemplate());
    const db = dbOf(OWNER);
    await assertFails(db.doc(templatePath(hid)).set(edit(OWNER, { account_id: 'acc-missing' }), { merge: true }));
    await assertFails(db.doc(templatePath(hid)).set(edit(OWNER, { account_id: 'pf:x' }), { merge: true }));
    await assertFails(db.doc(templatePath(hid)).set(edit(OWNER, { to_account_id: ACCOUNT_A }), { merge: true }));
    await assertSucceeds(db.doc(templatePath(hid)).set(edit(OWNER, { account_id: ACCOUNT_B }), { merge: true }));
  });

  it("an update changing a transfer's destination is checked again", async () => {
    const hid = await household('template-refs-to', async (admin, id) => {
      await seedTemplate({ kind: 'transfer', to_account_id: ACCOUNT_B, category_id: null })(admin, id);
      await admin.doc(`households/${id}/accounts/acc-c`).set({
        ...newAccount('acc-c', OWNER),
        created_at: ago(DAY),
        ...stored('create', OWNER),
      });
    });
    const db = dbOf(OWNER);
    const transferEdit = (changes: Record<string, unknown>): Record<string, unknown> =>
      edit(OWNER, { kind: 'transfer', category_id: null, ...changes });
    await assertFails(
      db.doc(templatePath(hid)).set(transferEdit({ to_account_id: 'acc-missing' }), { merge: true }),
    );
    await assertFails(db.doc(templatePath(hid)).set(transferEdit({ to_account_id: 'pf:x' }), { merge: true }));
    await assertSucceeds(db.doc(templatePath(hid)).set(transferEdit({ to_account_id: 'acc-c' }), { merge: true }));
  });

  it('the kind never changes', async () => {
    const hid = await household('template-kind', seedTemplate());
    const db = dbOf(OWNER);
    await assertFails(db.doc(templatePath(hid)).set(edit(OWNER, { kind: 'income' }), { merge: true }));
  });

  it('an update needs a later edited_at and changes name and amount', async () => {
    const hid = await household('template-edited-at', seedTemplate());
    const db = dbOf(EDITOR);
    await assertFails(db.doc(templatePath(hid)).set(edit(EDITOR, { name: 'Cũ' }, editedAt), { merge: true }));
    await assertFails(db.doc(templatePath(hid)).set(edit(EDITOR, { name: 'Cũ hơn' }, ago(20 * MINUTE)), { merge: true }));
    await assertSucceeds(
      db.doc(templatePath(hid)).set(edit(EDITOR, { name: 'Đổ xăng', amount: 60000 }), { merge: true }),
    );
  });

  it('soft delete succeeds; a deleted template refuses an update; nobody deletes for real', async () => {
    const hid = await household('template-delete', seedTemplate());
    const db = dbOf(EDITOR);
    await assertFails(db.doc(templatePath(hid)).delete());
    await assertSucceeds(
      db.doc(templatePath(hid)).set({ deleted_at: ago(0), ...stamp('delete', EDITOR) }, { merge: true }),
    );
    await assertFails(
      db.doc(templatePath(hid)).set(edit(EDITOR, { name: 'x' }, ago(-MINUTE)), { merge: true }),
    );
    await assertFails(db.doc(templatePath(hid)).delete());
  });
});

describe('account references of the shared book (AD-4)', () => {
  const txPath = (hid: string, id: string): string => `households/${hid}/transactions/${id}`;
  const OWN_ALIAS = `pf:${membershipIdOf(OWNER)}`;
  const OTHER_ALIAS = `pf:${membershipIdOf(OTHER_MEMBER_UID)}`;
  const ENDED_ALIAS = `pf:${membershipIdOf(ROLE_UIDS.left)}`;

  it('income and expense take a real account only', async () => {
    const hid = await household('refs-entry');
    const db = dbOf(OWNER);
    await assertFails(db.doc(txPath(hid, 'a')).set(newExpense('a', OWNER, 'acc-missing')));
    await assertFails(db.doc(txPath(hid, 'b')).set(newExpense('b', OWNER, OWN_ALIAS)));
    await assertFails(db.doc(txPath(hid, 'c')).set({ ...newExpense('c', OWNER), to_account_id: ACCOUNT_B }));
    await assertSucceeds(db.doc(txPath(hid, 'd')).set(newExpense('d', OWNER)));
  });

  it('a transfer takes real accounts and valid pf: aliases', async () => {
    const hid = await household('refs-transfer');
    const db = dbOf(OWNER);
    const create = (id: string, from: string, to: string): Promise<void> =>
      db.doc(txPath(hid, id)).set({ ...transferContent(id, OWNER, from, to), ...stamp('create', OWNER) });
    await assertFails(create('t1', ACCOUNT_A, 'acc-missing'));
    await assertFails(create('t2', 'acc-missing', ACCOUNT_B));
    await assertFails(create('t3', OTHER_ALIAS, ACCOUNT_A));
    await assertFails(create('t4', ACCOUNT_A, ENDED_ALIAS));
    await assertFails(create('t5', ACCOUNT_A, 'pf:m-nobody'));
    await assertFails(create('t6', ACCOUNT_A, 'pf:a/b'));
    await assertSucceeds(create('t7', ACCOUNT_A, ACCOUNT_B));
    await assertSucceeds(create('t8', OWN_ALIAS, ACCOUNT_A));
    await assertSucceeds(create('t9', ACCOUNT_A, OTHER_ALIAS));
    await assertSucceeds(create('t10', OWN_ALIAS, OTHER_ALIAS));
  });

  it('an account created in the same batch counts', async () => {
    const hid = await household('refs-same-batch');
    const db = dbOf(OWNER);
    const batch = db.batch();
    batch.set(db.doc(`households/${hid}/accounts/acc-new`), newAccount('acc-new', OWNER));
    batch.set(db.doc(txPath(hid, 'on-new')), newExpense('on-new', OWNER, 'acc-new'));
    await assertSucceeds(batch.commit());
  });

  it('an update is checked only when it changes an account field', async () => {
    const hid = await household('refs-update', seedExpense());
    const db = dbOf(OWNER);
    await assertFails(db.doc(txPath(hid, TX)).set({ account_id: 'acc-missing', ...stamp('update', OWNER) }, { merge: true }));
    await assertSucceeds(db.doc(txPath(hid, TX)).set({ account_id: ACCOUNT_B, ...stamp('update', OWNER) }, { merge: true }));
  });

  it('only the creator updates, deletes or restores a transfer with a pf: side', async () => {
    const hid = await household('refs-creator', async (admin, id) => {
      await admin.doc(txPath(id, 'pf')).set({ ...transferContent('pf', OWNER, ACCOUNT_A, OTHER_ALIAS), ...stored('create', OWNER) });
      await admin.doc(txPath(id, 'plain')).set({ ...transferContent('plain', OWNER, ACCOUNT_A, ACCOUNT_B), ...stored('create', OWNER) });
    });
    const editor = dbOf(EDITOR);
    await assertFails(editor.doc(txPath(hid, 'pf')).set({ note: 'x', ...stamp('update', EDITOR) }, { merge: true }));
    await assertFails(editor.doc(txPath(hid, 'pf')).set({ deleted_at: ago(0), ...stamp('delete', EDITOR) }, { merge: true }));
    await assertFails(editor.doc(txPath(hid, 'plain')).set({ to_account_id: OTHER_ALIAS, ...stamp('update', EDITOR) }, { merge: true }));
    await assertSucceeds(editor.doc(txPath(hid, 'plain')).set({ note: 'x', ...stamp('update', EDITOR) }, { merge: true }));
    await assertSucceeds(dbOf(OWNER).doc(txPath(hid, 'pf')).set({ note: 'x', ...stamp('update', OWNER) }, { merge: true }));
  });
});
