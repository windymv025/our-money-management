// Tests of the ledger rules of firestore.rules (Story 3.2, 3.4, 3.6, 3.14,
// 6.1, 6.2, 6.3, 6.5; AD-3, AD-4, AD-6, AD-12) on the Firestore Emulator: who reads
// and writes the shared book (`transactions`, `history`, `accounts`,
// `account_groups`, `categories`, `templates`) and the private zones
// (`private/{membershipId}/…`, their templates included), every check of
// the write protocol with a case it takes and a case it refuses, and the
// account references of the shared book.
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
const VIEWER = ROLE_UIDS.viewer;
const OUTSIDER = ROLE_UIDS.outsider;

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

/** A new private zone document of [membershipId] as the app creates it (Story 6.1). */
function newZoneDocument(membershipId: string, uid: string, fund: string | null): Record<string, unknown> {
  return {
    id: membershipId,
    default_receiving_fund_id: fund,
    created_by: uid,
    created_at: ago(0),
    deleted_at: null,
    ...stamp('create', uid),
  };
}

/** A stored private zone document of [membershipId], as a seed. */
function storedZoneDocument(membershipId: string, uid: string, fund: string | null): Record<string, unknown> {
  return { ...newZoneDocument(membershipId, uid, fund), created_at: ago(DAY), ...stored('create', uid) };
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

/** A budget the role-table households have. */
const BUDGET = 'bud-1';

/** A new budget of the role category for December 2026 as the app creates it. */
function newBudget(id: string, uid: string, extra: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    id,
    category_id: ROLE_CATEGORY_ID,
    period_label: '2026-12',
    amount: 5000000,
    currency: 'VND',
    deleted_at: null,
    created_by: uid,
    created_at: ago(0),
    ...stamp('create', uid),
    ...extra,
  };
}

/** A day note the role-table households have. */
const DAY_NOTE = 'note-1';

/** A new day note for 5 December 2026 as the app creates it. */
function newDayNote(id: string, uid: string, extra: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    id,
    occurred_on: '2026-12-05',
    text: 'Sinh nhật mẹ',
    color: 'chart-3',
    deleted_at: null,
    created_by: uid,
    created_at: ago(0),
    ...stamp('create', uid),
    ...extra,
  };
}

/** An event and a guest the role-table households have (Story 15.1). */
const EVENT = 'event-1';
const EVENT_GUEST = 'guest-1';

/** A new event as the app creates it. */
function newEvent(id: string, uid: string, extra: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    id,
    event_type: 'wedding',
    event_type_label: null,
    name: 'Đám cưới An',
    starts_on: '2026-12-20',
    ends_on: null,
    venue: 'Nhà hàng Hoa Sen',
    vendor_notes: '',
    notes: '',
    budget_amount: 50000000,
    currency: 'VND',
    budget_items: [{ id: 'bi-1', label: 'Tiệc', category_id: null, amount: 30000000 }],
    status: 'planned',
    deleted_at: null,
    created_by: uid,
    created_at: ago(0),
    ...stamp('create', uid),
    ...extra,
  };
}

/** A new event guest as the app creates it. */
function newEventGuest(id: string, uid: string, extra: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    id,
    event_id: EVENT,
    name: 'Chú Ba',
    relation: 'Họ hàng',
    gift_amount: 1000000,
    currency: 'VND',
    companions: 1,
    attendance: 'yes',
    gift_via: 'cash',
    gift_in_kind: null,
    note: '',
    import_batch_id: null,
    deleted_at: null,
    created_by: uid,
    created_at: ago(0),
    ...stamp('create', uid),
    ...extra,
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

/** A recurring rule the role-table households have. */
const RULE = 'rule-1';

/** A new recurring rule of [kind] as the app creates it (Story 8.1). */
function newRecurringRule(
  id: string,
  uid: string,
  kind = 'expense',
  extra: Record<string, unknown> = {},
): Record<string, unknown> {
  return {
    id,
    kind,
    amount: 2000000,
    currency: 'VND',
    account_id: ACCOUNT_A,
    to_account_id: kind === 'transfer' ? ACCOUNT_B : null,
    category_id: kind === 'transfer' ? null : ROLE_CATEGORY_ID,
    note: '',
    tags: [],
    interval: 1,
    unit: 'month',
    start_on: '2026-01-05',
    show_mode: 'on_day',
    effective_from: '2026-01-05',
    version: 1,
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

/**
 * Writes transaction [txPath] (merged [txChanges]) and its history entry
 * [entryPath] in one batch with one stamp, as the writer does (AD-8); the
 * entry is about the transaction of [txPath] unless [entry] says otherwise.
 */
function writeWithHistory(
  db: RoleDb,
  txPath: string,
  entryPath: string,
  uid: string,
  {
    op = 'update',
    txChanges = { note: 'Sửa' },
    entry = {},
  }: { op?: string; txChanges?: Record<string, unknown>; entry?: Record<string, unknown> } = {},
): Promise<void> {
  const editedAt = ago(0);
  const protocol = stamp(op, uid, { writeId: `w-history-${++writeCount}`, editedAt });
  const txId = txPath.split('/').pop() ?? '';
  const entryId = entryPath.split('/').pop() ?? '';
  const batch = db.batch();
  batch.set(db.doc(txPath), { ...txChanges, ...protocol }, { merge: true });
  batch.set(db.doc(entryPath), { ...newHistory(entryId, uid, txId), created_at: editedAt, ...protocol, ...entry });
  return batch.commit();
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
    await admin
      .doc(`households/${hid}/recurring_rules/${RULE}`)
      .set({ ...newRecurringRule(RULE, OTHER_MEMBER_UID), created_at: ago(DAY), ...stored('create', OTHER_MEMBER_UID) });
    await admin
      .doc(`households/${hid}/budgets/${BUDGET}`)
      .set({ ...newBudget(BUDGET, OWNER), created_at: ago(DAY), ...stored('create', OWNER) });
    await admin
      .doc(`households/${hid}/day_notes/${DAY_NOTE}`)
      .set({ ...newDayNote(DAY_NOTE, OTHER_MEMBER_UID), created_at: ago(DAY), ...stored('create', OTHER_MEMBER_UID) });
    await admin
      .doc(`households/${hid}/events/${EVENT}`)
      .set({ ...newEvent(EVENT, OTHER_MEMBER_UID), created_at: ago(DAY), ...stored('create', OTHER_MEMBER_UID) });
    await admin
      .doc(`households/${hid}/event_guests/${EVENT_GUEST}`)
      .set({ ...newEventGuest(EVENT_GUEST, OTHER_MEMBER_UID), created_at: ago(DAY), ...stored('create', OTHER_MEMBER_UID) });
  };
  /** Seeds a fund and a transaction in every member's private zone, without the zone document. */
  const seedZoneFunds = async (admin: AdminDb, hid: string): Promise<void> => {
    await seed(admin, hid);
    for (const uid of Object.values(ROLE_UIDS)) {
      const zone = `households/${hid}/private/${membershipIdOf(uid)}`;
      await admin.doc(`${zone}/accounts/${FUND}`).set({ ...newAccount(FUND, uid), ...stored('create', uid) });
      await admin.doc(`${zone}/transactions/${TX}`).set({ ...expenseContent(TX, uid, FUND), ...stored('create', uid) });
      await admin
        .doc(`${zone}/account_groups/${GROUP}`)
        .set({ ...newAccountGroup(GROUP, uid), created_at: ago(DAY), ...stored('create', uid) });
      await admin
        .doc(`${zone}/templates/${TEMPLATE}`)
        .set({ ...newTemplate(TEMPLATE, uid, 'expense', { account_id: FUND }), created_at: ago(DAY), ...stored('create', uid) });
      await admin
        .doc(`${zone}/recurring_rules/${RULE}`)
        .set({ ...newRecurringRule(RULE, uid, 'expense', { account_id: FUND }), created_at: ago(DAY), ...stored('create', uid) });
    }
  };
  /** Seeds [seedZoneFunds] and every member's zone document (Story 6.1). */
  const seedZones = async (admin: AdminDb, hid: string): Promise<void> => {
    await seedZoneFunds(admin, hid);
    for (const uid of Object.values(ROLE_UIDS)) {
      await admin
        .doc(`households/${hid}/private/${membershipIdOf(uid)}`)
        .set({ ...storedZoneDocument(membershipIdOf(uid), uid, FUND) });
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
  /** Seeds a category deleted 5 days ago, on top of [seed] (Story 3.18). */
  const seedDeletedCategory = async (admin: AdminDb, hid: string): Promise<void> => {
    await seed(admin, hid);
    await admin.doc(`households/${hid}/categories/cat-gone`).set({
      ...newCategory('cat-gone', OWNER),
      created_at: ago(500 * DAY),
      deleted_at: ago(5 * DAY),
      replaced_by: ROLE_CATEGORY_ID,
      ...stored('delete', OWNER, { serverAt: ago(5 * DAY), editedAt: ago(5 * DAY) }),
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
      ({ db, hid, uid }) =>
        writeWithHistory(db, `households/${hid}/transactions/${TX}`, `households/${hid}/history/h-new`, uid),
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
    // Delete and restore a category (Story 3.18): the owner only.
    [
      'soft-delete-category',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/categories/${ROLE_CATEGORY_ID}`)
          .set({ deleted_at: ago(0), replaced_by: null, ...stamp('delete', uid) }, { merge: true }),
      seed,
    ],
    [
      'soft-delete-category-with-receiver',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/categories/${ROLE_CATEGORY_ID}`)
          .set({ deleted_at: ago(0), replaced_by: 'cat-receiver', ...stamp('delete', uid) }, { merge: true }),
      async (admin, hid) => {
        await seed(admin, hid);
        await admin.doc(`households/${hid}/categories/cat-receiver`).set({
          ...newCategory('cat-receiver', OWNER),
          created_at: ago(DAY),
          ...stored('create', OWNER),
        });
      },
    ],
    [
      'restore-category',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/categories/cat-gone`)
          .set({ deleted_at: null, replaced_by: null, ...stamp('restore', uid) }, { merge: true }),
      seedDeletedCategory,
    ],
    // Budgets (Story 10.1): every member reads, the owner only writes.
    ['get-budget', READERS, ({ db, hid }) => db.doc(`households/${hid}/budgets/${BUDGET}`).get(), seed],
    ['list-budgets', READERS, ({ db, hid }) => db.collection(`households/${hid}/budgets`).get(), seed],
    [
      'create-budget',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) => db.doc(`households/${hid}/budgets/bud-new`).set(newBudget('bud-new', uid)),
      seed,
    ],
    [
      'update-budget',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) =>
        db.doc(`households/${hid}/budgets/${BUDGET}`).set({ amount: 6000000, ...stamp('update', uid) }, { merge: true }),
      seed,
    ],
    [
      'soft-delete-budget',
      ACCOUNT_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/budgets/${BUDGET}`)
          .set({ deleted_at: ago(0), ...stamp('delete', uid) }, { merge: true }),
      seed,
    ],
    ['delete-budget-for-real', NOBODY, ({ db, hid }) => db.doc(`households/${hid}/budgets/${BUDGET}`).delete(), seed],
    // Day notes (Story 11.3): every member reads; the owner and unlocked
    // editors write, any note (the seeded one is another member's).
    ['get-day-note', READERS, ({ db, hid }) => db.doc(`households/${hid}/day_notes/${DAY_NOTE}`).get(), seed],
    ['list-day-notes', READERS, ({ db, hid }) => db.collection(`households/${hid}/day_notes`).get(), seed],
    [
      'create-day-note',
      RECORDERS,
      ({ db, hid, uid }) => db.doc(`households/${hid}/day_notes/note-new`).set(newDayNote('note-new', uid)),
      seed,
    ],
    [
      'update-day-note',
      RECORDERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/day_notes/${DAY_NOTE}`)
          .set({ text: 'Đổi nội dung', ...stamp('update', uid) }, { merge: true }),
      seed,
    ],
    [
      'soft-delete-day-note',
      RECORDERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/day_notes/${DAY_NOTE}`)
          .set({ deleted_at: ago(0), ...stamp('delete', uid) }, { merge: true }),
      seed,
    ],
    ['delete-day-note-for-real', NOBODY, ({ db, hid }) => db.doc(`households/${hid}/day_notes/${DAY_NOTE}`).delete(), seed],
    // Events and their guests (Story 15.1): every member reads; the owner and
    // unlocked editors write (the seeded ones are another member's).
    ['get-event', READERS, ({ db, hid }) => db.doc(`households/${hid}/events/${EVENT}`).get(), seed],
    ['list-events', READERS, ({ db, hid }) => db.collection(`households/${hid}/events`).get(), seed],
    [
      'create-event',
      RECORDERS,
      ({ db, hid, uid }) => db.doc(`households/${hid}/events/event-new`).set(newEvent('event-new', uid)),
      seed,
    ],
    [
      'update-event',
      RECORDERS,
      ({ db, hid, uid }) =>
        db.doc(`households/${hid}/events/${EVENT}`).set({ name: 'Đổi tên', ...stamp('update', uid) }, { merge: true }),
      seed,
    ],
    [
      'soft-delete-event',
      RECORDERS,
      ({ db, hid, uid }) =>
        db.doc(`households/${hid}/events/${EVENT}`).set({ deleted_at: ago(0), ...stamp('delete', uid) }, { merge: true }),
      seed,
    ],
    ['delete-event-for-real', NOBODY, ({ db, hid }) => db.doc(`households/${hid}/events/${EVENT}`).delete(), seed],
    ['get-event-guest', READERS, ({ db, hid }) => db.doc(`households/${hid}/event_guests/${EVENT_GUEST}`).get(), seed],
    ['list-event-guests', READERS, ({ db, hid }) => db.collection(`households/${hid}/event_guests`).get(), seed],
    [
      'create-event-guest',
      RECORDERS,
      ({ db, hid, uid }) => db.doc(`households/${hid}/event_guests/guest-new`).set(newEventGuest('guest-new', uid)),
      seed,
    ],
    [
      'update-event-guest',
      RECORDERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/event_guests/${EVENT_GUEST}`)
          .set({ companions: 2, ...stamp('update', uid) }, { merge: true }),
      seed,
    ],
    [
      'soft-delete-event-guest',
      RECORDERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/event_guests/${EVENT_GUEST}`)
          .set({ deleted_at: ago(0), ...stamp('delete', uid) }, { merge: true }),
      seed,
    ],
    [
      'delete-event-guest-for-real',
      NOBODY,
      ({ db, hid }) => db.doc(`households/${hid}/event_guests/${EVENT_GUEST}`).delete(),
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
    // Recurring rules (Story 8.1), written like templates; the seeded rule
    // is another member's, so any recorder edits any one.
    ['get-recurring-rule', READERS, ({ db, hid }) => db.doc(`households/${hid}/recurring_rules/${RULE}`).get(), seed],
    ['list-recurring-rules', READERS, ({ db, hid }) => db.collection(`households/${hid}/recurring_rules`).get(), seed],
    [
      'create-recurring-rule',
      RECORDERS,
      ({ db, hid, uid }) => db.doc(`households/${hid}/recurring_rules/rule-new`).set(newRecurringRule('rule-new', uid)),
      seed,
    ],
    [
      'update-recurring-rule',
      RECORDERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/recurring_rules/${RULE}`)
          .set({ amount: 2500000, note: 'Học phí', ...stamp('update', uid) }, { merge: true }),
      seed,
    ],
    [
      'soft-delete-recurring-rule',
      RECORDERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/recurring_rules/${RULE}`)
          .set({ deleted_at: ago(0), ...stamp('delete', uid) }, { merge: true }),
      seed,
    ],
    [
      'delete-recurring-rule-for-real',
      NOBODY,
      ({ db, hid }) => db.doc(`households/${hid}/recurring_rules/${RULE}`).delete(),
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
    // The groups of the private accounts (Story 24.19).
    ['list-own-private-groups', READERS, ({ db, hid, uid }) => db.collection(`${zoneOf(hid, uid)}/account_groups`).get(), seedZones],
    [
      'create-own-private-group',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) => db.doc(`${zoneOf(hid, uid)}/account_groups/group-new`).set(newAccountGroup('group-new', uid)),
      seedZones,
    ],
    [
      'update-own-private-group',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`${zoneOf(hid, uid)}/account_groups/${GROUP}`)
          .set({ name: 'Thẻ', sort_order: 2, ...stamp('update', uid) }, { merge: true }),
      seedZones,
    ],
    [
      'soft-delete-own-private-group',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) =>
        db.doc(`${zoneOf(hid, uid)}/account_groups/${GROUP}`).set({ deleted_at: ago(0), ...stamp('delete', uid) }, { merge: true }),
      seedZones,
    ],
    [
      'delete-own-private-group-for-real',
      NOBODY,
      ({ db, hid, uid }) => db.doc(`${zoneOf(hid, uid)}/account_groups/${GROUP}`).delete(),
      seedZones,
    ],
    [
      'create-own-private-history',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) =>
        writeWithHistory(db, `${zoneOf(hid, uid)}/transactions/${TX}`, `${zoneOf(hid, uid)}/history/h-new`, uid),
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
    // Templates that use an own private fund (Story 6.2).
    ['get-own-private-template', READERS, ({ db, hid, uid }) => db.doc(`${zoneOf(hid, uid)}/templates/${TEMPLATE}`).get(), seedZones],
    ['list-own-private-templates', READERS, ({ db, hid, uid }) => db.collection(`${zoneOf(hid, uid)}/templates`).get(), seedZones],
    [
      'create-own-private-template',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) =>
        db.doc(`${zoneOf(hid, uid)}/templates/tpl-new`).set(newTemplate('tpl-new', uid, 'expense', { account_id: FUND })),
      seedZones,
    ],
    [
      'update-own-private-template',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`${zoneOf(hid, uid)}/templates/${TEMPLATE}`)
          .set({ name: 'Đổ xăng', amount: 60000, ...stamp('update', uid) }, { merge: true }),
      seedZones,
    ],
    [
      'soft-delete-own-private-template',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`${zoneOf(hid, uid)}/templates/${TEMPLATE}`)
          .set({ deleted_at: ago(0), ...stamp('delete', uid) }, { merge: true }),
      seedZones,
    ],
    [
      'delete-own-private-template-for-real',
      NOBODY,
      ({ db, hid, uid }) => db.doc(`${zoneOf(hid, uid)}/templates/${TEMPLATE}`).delete(),
      seedZones,
    ],
    // Recurring rules that use an own private fund (Story 8.1).
    ['get-own-private-recurring-rule', READERS, ({ db, hid, uid }) => db.doc(`${zoneOf(hid, uid)}/recurring_rules/${RULE}`).get(), seedZones],
    ['list-own-private-recurring-rules', READERS, ({ db, hid, uid }) => db.collection(`${zoneOf(hid, uid)}/recurring_rules`).get(), seedZones],
    [
      'create-own-private-recurring-rule',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`${zoneOf(hid, uid)}/recurring_rules/rule-new`)
          .set(newRecurringRule('rule-new', uid, 'expense', { account_id: FUND })),
      seedZones,
    ],
    [
      'update-own-private-recurring-rule',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`${zoneOf(hid, uid)}/recurring_rules/${RULE}`)
          .set({ amount: 2500000, ...stamp('update', uid) }, { merge: true }),
      seedZones,
    ],
    [
      'soft-delete-own-private-recurring-rule',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(`${zoneOf(hid, uid)}/recurring_rules/${RULE}`)
          .set({ deleted_at: ago(0), ...stamp('delete', uid) }, { merge: true }),
      seedZones,
    ],
    [
      'delete-own-private-recurring-rule-for-real',
      NOBODY,
      ({ db, hid, uid }) => db.doc(`${zoneOf(hid, uid)}/recurring_rules/${RULE}`).delete(),
      seedZones,
    ],
    [
      'delete-own-private-transaction-for-real',
      NOBODY,
      ({ db, hid, uid }) => db.doc(`${zoneOf(hid, uid)}/transactions/${TX}`).delete(),
      seedZones,
    ],
    // The zone document (Story 6.1): `default_receiving_fund_id`.
    ['get-own-zone-document', READERS, ({ db, hid, uid }) => db.doc(zoneOf(hid, uid)).get(), seedZones],
    [
      'create-own-zone-document',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) => db.doc(zoneOf(hid, uid)).set(newZoneDocument(membershipIdOf(uid), uid, FUND)),
      seedZoneFunds,
    ],
    [
      'update-own-zone-document',
      PRIVATE_FUND_MANAGERS,
      ({ db, hid, uid }) =>
        db
          .doc(zoneOf(hid, uid))
          .set({ id: membershipIdOf(uid), default_receiving_fund_id: null, ...stamp('update', uid) }, { merge: true }),
      seedZones,
    ],
    [
      'delete-own-zone-document-for-real',
      NOBODY,
      ({ db, hid, uid }) => db.doc(zoneOf(hid, uid)).delete(),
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
      await admin.doc(`${zone}/account_groups/${GROUP}`).set({ ...newAccountGroup(GROUP, EDITOR), ...stored('create', EDITOR) });
    });
    const zone = `households/${hid}/private/${membershipIdOf(EDITOR)}`;
    const owner = dbOf(OWNER);
    const editor = dbOf(EDITOR);
    for (const [collection, id] of [
      ['accounts', FUND],
      ['transactions', TX],
      ['history', 'h-1'],
      ['transfer_sides', TX],
      ['account_groups', GROUP],
    ]) {
      await assertFails(owner.doc(`${zone}/${collection}/${id}`).get());
      await assertFails(owner.collection(`${zone}/${collection}`).get());
      await assertSucceeds(editor.doc(`${zone}/${collection}/${id}`).get());
      await assertSucceeds(editor.collection(`${zone}/${collection}`).get());
    }
    await assertFails(owner.doc(`${zone}/accounts/fund-x`).set(newAccount('fund-x', OWNER)));
    await assertFails(owner.doc(`${zone}/account_groups/group-x`).set(newAccountGroup('group-x', OWNER)));
    await assertFails(owner.doc(`${zone}/transactions/tx-x`).set(newExpense('tx-x', OWNER, FUND)));
    await assertFails(owner.doc(`${zone}/history/h-x`).set(newHistory('h-x', OWNER)));
    await assertFails(owner.doc(`${zone}/transfer_sides/tx-x`).set(transferSide(OWNER, 'tx-x')));
    await assertSucceeds(editor.doc(`${zone}/transactions/tx-x`).set(newExpense('tx-x', EDITOR, FUND)));
    await assertSucceeds(writeWithHistory(editor, `${zone}/transactions/${TX}`, `${zone}/history/h-x`, EDITOR));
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
      // The zone document (Story 6.1): neither read, created nor changed.
      await assertFails(db.doc(zone).get());
      await assertFails(db.doc(zone).set(newZoneDocument(membershipIdOf(uid), uid, FUND)));
    }
    for (const actor of ['left', 'removed'] as const) {
      const uid = ROLE_UIDS[actor];
      const hid = await household(`ended-zone-doc-${actor}`, async (admin, id) => {
        const zone = `households/${id}/private/${membershipIdOf(uid)}`;
        await admin.doc(`${zone}/accounts/${FUND}`).set({ ...newAccount(FUND, uid), ...stored('create', uid) });
        await admin.doc(zone).set(storedZoneDocument(membershipIdOf(uid), uid, FUND));
      });
      const zone = `households/${hid}/private/${membershipIdOf(uid)}`;
      await assertFails(
        dbOf(uid)
          .doc(zone)
          .set({ id: membershipIdOf(uid), default_receiving_fund_id: null, ...stamp('update', uid) }, { merge: true }),
      );
    }
  });

  it('refuses everyone the old zone of a member who joined again, the owner included (Story 6.6)', async () => {
    const uid = ROLE_UIDS.removed;
    const oldMembership = membershipIdOf(uid);
    const newMembership = `${oldMembership}-2`;
    const hid = await household('rejoined-old-zone', async (admin, id) => {
      // As `redeemInvite` writes a join back: a new membership_id, the old one in past_membership_ids.
      await admin.doc(`households/${id}/members/${uid}`).set({
        uid,
        role: 'editor',
        status: 'active',
        membership_id: newMembership,
        past_membership_ids: [oldMembership],
        write_locked: false,
        is_child: false,
        display_name: null,
        joined_at: ago(DAY),
        server_updated_at: ago(DAY),
      });
      await admin
        .doc(`households/${id}/memberships/${newMembership}`)
        .set({ id: newMembership, uid, status: 'active', server_updated_at: ago(DAY) });
      // Documents left in the old zone (the Command deletes it; prove the rules hold anyway).
      const oldZone = `households/${id}/private/${oldMembership}`;
      await admin.doc(oldZone).set(storedZoneDocument(oldMembership, uid, FUND));
      await admin.doc(`${oldZone}/accounts/${FUND}`).set({ ...newAccount(FUND, uid), ...stored('create', uid) });
      await admin
        .doc(`${oldZone}/transactions/${TX}`)
        .set({ ...expenseContent(TX, uid, FUND), ...stored('create', uid) });
      const newZone = `households/${id}/private/${newMembership}`;
      await admin.doc(`${newZone}/accounts/fund-new`).set({ ...newAccount('fund-new', uid), ...stored('create', uid) });
    });
    const oldZone = `households/${hid}/private/${oldMembership}`;
    for (const actor of [uid, OWNER]) {
      const db = dbOf(actor);
      await assertFails(db.doc(oldZone).get());
      await assertFails(db.doc(`${oldZone}/accounts/${FUND}`).get());
      await assertFails(db.collection(`${oldZone}/accounts`).get());
      await assertFails(db.doc(`${oldZone}/transactions/${TX}`).get());
      await assertFails(db.collection(`${oldZone}/transactions`).get());
      await assertFails(db.doc(`${oldZone}/accounts/fund-x`).set(newAccount('fund-x', actor)));
      await assertFails(db.doc(`${oldZone}/transactions/tx-x`).set(newExpense('tx-x', actor, FUND)));
      await assertFails(
        db
          .doc(oldZone)
          .set({ id: oldMembership, default_receiving_fund_id: null, ...stamp('update', actor) }, { merge: true }),
      );
    }
    // The member reads their new zone: the refusals above come from the old membership.
    await assertSucceeds(dbOf(uid).doc(`households/${hid}/private/${newMembership}/accounts/fund-new`).get());
  });

  it('refuses the owner reading or writing the zone document of an editor; the editor may (Story 6.1)', async () => {
    const editorZoneOf = (id: string): string => `households/${id}/private/${membershipIdOf(EDITOR)}`;
    const hid = await household('other-zone-doc', async (admin, id) => {
      await admin.doc(`${editorZoneOf(id)}/accounts/${FUND}`).set({ ...newAccount(FUND, EDITOR), ...stored('create', EDITOR) });
      await admin.doc(editorZoneOf(id)).set(storedZoneDocument(membershipIdOf(EDITOR), EDITOR, FUND));
    });
    const bare = await household('other-zone-doc-bare', async (admin, id) => {
      await admin.doc(`${editorZoneOf(id)}/accounts/${FUND}`).set({ ...newAccount(FUND, EDITOR), ...stored('create', EDITOR) });
    });
    const owner = dbOf(OWNER);
    const editor = dbOf(EDITOR);
    const update = (uid: string): Record<string, unknown> => ({
      id: membershipIdOf(EDITOR),
      default_receiving_fund_id: null,
      ...stamp('update', uid),
    });
    await assertFails(owner.doc(editorZoneOf(hid)).get());
    await assertFails(owner.collection(`households/${hid}/private`).get());
    await assertFails(owner.doc(editorZoneOf(hid)).set(update(OWNER), { merge: true }));
    await assertFails(owner.doc(editorZoneOf(bare)).set(newZoneDocument(membershipIdOf(EDITOR), OWNER, FUND)));
    await assertSucceeds(editor.doc(editorZoneOf(hid)).get());
    await assertFails(editor.collection(`households/${hid}/private`).get());
    await assertSucceeds(editor.doc(editorZoneOf(hid)).set(update(EDITOR), { merge: true }));
    await assertSucceeds(editor.doc(editorZoneOf(bare)).set(newZoneDocument(membershipIdOf(EDITOR), EDITOR, FUND)));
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

  it('refuses the owner reading or writing the templates of an editor zone; the editor may (Story 6.2)', async () => {
    const hid = await household('other-zone-templates', async (admin, id) => {
      const zone = `households/${id}/private/${membershipIdOf(EDITOR)}`;
      await admin.doc(`${zone}/accounts/${FUND}`).set({ ...newAccount(FUND, EDITOR), ...stored('create', EDITOR) });
      await admin.doc(`${zone}/templates/${TEMPLATE}`).set({
        ...newTemplate(TEMPLATE, EDITOR, 'expense', { account_id: FUND }),
        created_at: ago(DAY),
        ...stored('create', EDITOR),
      });
    });
    const zone = `households/${hid}/private/${membershipIdOf(EDITOR)}`;
    const owner = dbOf(OWNER);
    const editor = dbOf(EDITOR);
    await assertFails(owner.doc(`${zone}/templates/${TEMPLATE}`).get());
    await assertFails(owner.collection(`${zone}/templates`).get());
    await assertFails(owner.doc(`${zone}/templates/tpl-x`).set(newTemplate('tpl-x', OWNER, 'expense', { account_id: FUND })));
    await assertFails(
      owner
        .doc(`${zone}/templates/${TEMPLATE}`)
        .set({ deleted_at: ago(0), ...stamp('delete', OWNER) }, { merge: true }),
    );
    await assertSucceeds(editor.doc(`${zone}/templates/${TEMPLATE}`).get());
    await assertSucceeds(editor.collection(`${zone}/templates`).get());
    await assertSucceeds(
      editor.doc(`${zone}/templates/tpl-x`).set(newTemplate('tpl-x', EDITOR, 'expense', { account_id: FUND })),
    );
  });
  it('refuses the owner reading or writing the recurring rules of an editor zone; the editor may (Story 8.1)', async () => {
    const hid = await household('other-zone-rules', async (admin, id) => {
      const zone = `households/${id}/private/${membershipIdOf(EDITOR)}`;
      await admin.doc(`${zone}/accounts/${FUND}`).set({ ...newAccount(FUND, EDITOR), ...stored('create', EDITOR) });
      await admin.doc(`${zone}/recurring_rules/${RULE}`).set({
        ...newRecurringRule(RULE, EDITOR, 'expense', { account_id: FUND }),
        created_at: ago(DAY),
        ...stored('create', EDITOR),
      });
    });
    const zone = `households/${hid}/private/${membershipIdOf(EDITOR)}`;
    const owner = dbOf(OWNER);
    const editor = dbOf(EDITOR);
    await assertFails(owner.doc(`${zone}/recurring_rules/${RULE}`).get());
    await assertFails(owner.collection(`${zone}/recurring_rules`).get());
    await assertFails(
      owner.doc(`${zone}/recurring_rules/rule-x`).set(newRecurringRule('rule-x', OWNER, 'expense', { account_id: FUND })),
    );
    await assertFails(
      owner
        .doc(`${zone}/recurring_rules/${RULE}`)
        .set({ deleted_at: ago(0), ...stamp('delete', OWNER) }, { merge: true }),
    );
    await assertSucceeds(editor.doc(`${zone}/recurring_rules/${RULE}`).get());
    await assertSucceeds(editor.collection(`${zone}/recurring_rules`).get());
    await assertSucceeds(
      editor.doc(`${zone}/recurring_rules/rule-x`).set(newRecurringRule('rule-x', EDITOR, 'expense', { account_id: FUND })),
    );
  });
});

describe('private zone templates (Story 6.2)', () => {
  const me = membershipIdOf(EDITOR);
  const zoneIn = (hid: string, membershipId = me): string => `households/${hid}/private/${membershipId}`;
  const OTHER_FUND = 'fund-other';
  /** A household whose editor zone has fund [FUND] and, when [withTemplate], template [TEMPLATE] on it. */
  const zoneHousehold = (name: string, withTemplate = false): Promise<string> =>
    household(name, async (admin, id) => {
      await admin.doc(`${zoneIn(id)}/accounts/${FUND}`).set({ ...newAccount(FUND, EDITOR), ...stored('create', EDITOR) });
      // A fund of another member's zone, which the editor's zone does not have.
      const other = membershipIdOf(OTHER_MEMBER_UID);
      await admin
        .doc(`${zoneIn(id, other)}/accounts/${OTHER_FUND}`)
        .set({ ...newAccount(OTHER_FUND, OTHER_MEMBER_UID), ...stored('create', OTHER_MEMBER_UID) });
      if (withTemplate) {
        await admin.doc(`${zoneIn(id)}/templates/${TEMPLATE}`).set({
          ...newTemplate(TEMPLATE, EDITOR, 'expense', { account_id: FUND }),
          created_at: ago(DAY),
          ...stored('create', EDITOR, { editedAt: ago(10 * MINUTE) }),
        });
      }
    });

  it('account fields: a fund of the zone or a shared account, never a pf: alias or an unknown ID', async () => {
    const hid = await zoneHousehold('zone-template-refs');
    const db = dbOf(EDITOR);
    const create = (id: string, kind: string, extra: Record<string, unknown>): Promise<void> =>
      db.doc(`${zoneIn(hid)}/templates/${id}`).set(newTemplate(id, EDITOR, kind, extra));
    const alias = `pf:${me}`;
    await assertSucceeds(create('z1', 'expense', { account_id: FUND }));
    await assertSucceeds(create('z2', 'expense', { account_id: ACCOUNT_A }));
    await assertSucceeds(create('z3', 'transfer', { account_id: FUND, to_account_id: ACCOUNT_B }));
    await assertSucceeds(create('z4', 'transfer', { account_id: ACCOUNT_A, to_account_id: FUND }));
    await assertFails(create('z5', 'expense', { account_id: alias }));
    await assertFails(create('z6', 'transfer', { account_id: FUND, to_account_id: alias }));
    await assertFails(create('z7', 'expense', { account_id: 'acc-missing' }));
    await assertFails(create('z8', 'transfer', { account_id: FUND, to_account_id: 'acc-missing' }));
    await assertFails(create('z9', 'expense', { account_id: OTHER_FUND }));
    await assertFails(create('z10', 'expense', { account_id: FUND, to_account_id: ACCOUNT_B }));
    await assertFails(create('z11', 'transfer', { account_id: FUND, to_account_id: null }));
    await assertFails(create('z12', 'expense', { account_id: 'a/b' }));
  });

  it('an update changing an account field is checked again', async () => {
    const hid = await zoneHousehold('zone-template-update', true);
    const db = dbOf(EDITOR);
    const update = (changes: Record<string, unknown>): Promise<void> =>
      db.doc(`${zoneIn(hid)}/templates/${TEMPLATE}`).set({ ...changes, ...stamp('update', EDITOR) }, { merge: true });
    await assertFails(update({ account_id: 'acc-missing' }));
    await assertFails(update({ account_id: `pf:${me}` }));
    await assertFails(update({ account_id: OTHER_FUND }));
    await assertSucceeds(update({ account_id: ACCOUNT_B }));
  });

  it("an update changing a transfer's destination is checked again", async () => {
    const hid = await household('zone-template-to', async (admin, id) => {
      await admin.doc(`${zoneIn(id)}/accounts/${FUND}`).set({ ...newAccount(FUND, EDITOR), ...stored('create', EDITOR) });
      await admin.doc(`${zoneIn(id)}/templates/${TEMPLATE}`).set({
        ...newTemplate(TEMPLATE, EDITOR, 'transfer', { account_id: FUND }),
        created_at: ago(DAY),
        ...stored('create', EDITOR, { editedAt: ago(10 * MINUTE) }),
      });
      await admin.doc(`${zoneIn(id)}/templates/t-expense`).set({
        ...newTemplate('t-expense', EDITOR, 'expense', { account_id: FUND }),
        created_at: ago(DAY),
        ...stored('create', EDITOR, { editedAt: ago(10 * MINUTE) }),
      });
    });
    const db = dbOf(EDITOR);
    const update = (changes: Record<string, unknown>, id = TEMPLATE): Promise<void> =>
      db.doc(`${zoneIn(hid)}/templates/${id}`).set({ ...changes, ...stamp('update', EDITOR) }, { merge: true });
    await assertFails(update({ to_account_id: `pf:${me}` }));
    await assertFails(update({ to_account_id: 'acc-missing' }));
    await assertFails(update({ to_account_id: OTHER_FUND }));
    await assertFails(update({ to_account_id: null }));
    await assertFails(update({ to_account_id: ACCOUNT_B }, 't-expense'));
    await assertSucceeds(update({ to_account_id: ACCOUNT_A }));
  });

  it('moving a shared template made by the owner into the zone is one batch', async () => {
    const hid = await household('zone-template-move', async (admin, id) => {
      await admin.doc(`${zoneIn(id)}/accounts/${FUND}`).set({ ...newAccount(FUND, EDITOR), ...stored('create', EDITOR) });
      await admin.doc(`households/${id}/templates/t-shared`).set({
        ...newTemplate('t-shared', OWNER),
        created_at: ago(DAY),
        ...stored('create', OWNER),
      });
    });
    const db = dbOf(EDITOR);
    const writeId = `w-zone-template-move-${++writeCount}`;
    const batch = db.batch();
    batch.set(
      db.doc(`households/${hid}/templates/t-shared`),
      { deleted_at: ago(0), ...stamp('delete', EDITOR, { writeId }) },
      { merge: true },
    );
    batch.set(db.doc(`${zoneIn(hid)}/templates/t-moved`), {
      ...newTemplate('t-moved', EDITOR, 'transfer', { account_id: ACCOUNT_A, to_account_id: FUND }),
      ...stamp('create', EDITOR, { writeId }),
    });
    await assertSucceeds(batch.commit());
  });

  it('a fund created in the same batch counts', async () => {
    const hid = await zoneHousehold('zone-template-same-batch');
    const db = dbOf(EDITOR);
    const writeId = `w-zone-template-${++writeCount}`;
    const batch = db.batch();
    batch.set(db.doc(`${zoneIn(hid)}/accounts/fund-new`), {
      ...newAccount('fund-new', EDITOR),
      type: 'fund',
      ...stamp('create', EDITOR, { writeId }),
    });
    batch.set(db.doc(`${zoneIn(hid)}/templates/t-new`), {
      ...newTemplate('t-new', EDITOR, 'expense', { account_id: 'fund-new' }),
      ...stamp('create', EDITOR, { writeId }),
    });
    await assertSucceeds(batch.commit());
  });

  it('the kind never changes', async () => {
    const hid = await zoneHousehold('zone-template-kind', true);
    await assertFails(
      dbOf(EDITOR)
        .doc(`${zoneIn(hid)}/templates/${TEMPLATE}`)
        .set({ kind: 'income', ...stamp('update', EDITOR) }, { merge: true }),
    );
  });

  it('soft delete succeeds; a deleted template refuses an update; nobody deletes for real', async () => {
    const hid = await zoneHousehold('zone-template-delete', true);
    const db = dbOf(EDITOR);
    const path = `${zoneIn(hid)}/templates/${TEMPLATE}`;
    await assertFails(db.doc(path).delete());
    await assertSucceeds(db.doc(path).set({ deleted_at: ago(0), ...stamp('delete', EDITOR) }, { merge: true }));
    await assertFails(
      db.doc(path).set({ name: 'x', ...stamp('update', EDITOR, { editedAt: ago(-MINUTE) }) }, { merge: true }),
    );
    await assertFails(db.doc(path).delete());
  });

  // The rule takes the write protocol (validChange) like the shared-book
  // templates: a restore within 30 days that changes only `deleted_at` is
  // taken, though the app has none. Anything else is refused.
  it('a restore of a deleted template is refused after 30 days or when it changes another field', async () => {
    const hid = await household('zone-template-restore', async (admin, id) => {
      await admin.doc(`${zoneIn(id)}/accounts/${FUND}`).set({ ...newAccount(FUND, EDITOR), ...stored('create', EDITOR) });
      for (const [templateId, deletedAgo] of [
        ['t-old', 31 * DAY],
        ['t-recent', MINUTE],
      ] as const) {
        await admin.doc(`${zoneIn(id)}/templates/${templateId}`).set({
          ...newTemplate(templateId, EDITOR, 'expense', { account_id: FUND }),
          created_at: ago(40 * DAY),
          ...stored('delete', EDITOR, { editedAt: ago(deletedAgo), serverAt: ago(deletedAgo) }),
          deleted_at: ago(deletedAgo),
        });
      }
    });
    const db = dbOf(EDITOR);
    const restore = (templateId: string, extra: Record<string, unknown> = {}): Promise<void> =>
      db
        .doc(`${zoneIn(hid)}/templates/${templateId}`)
        .set({ deleted_at: null, ...stamp('restore', EDITOR), ...extra }, { merge: true });
    await assertFails(restore('t-old'));
    await assertFails(restore('t-recent', { name: 'Đổi tên' }));
    await assertFails(restore('t-recent', { kind: 'income' }));
    // The protocol's own restore, for contrast.
    await assertSucceeds(restore('t-recent'));
  });
});

describe('transfers of a private fund with the shared book (Story 6.2)', () => {
  /** A household with fund [FUND] in the zone of [uid]. */
  const fundHousehold = (name: string, uid: string): Promise<string> =>
    household(name, async (admin, id) => {
      await admin
        .doc(`households/${id}/private/${membershipIdOf(uid)}/accounts/${FUND}`)
        .set({ ...newAccount(FUND, uid), ...stored('create', uid) });
    });

  /**
   * The batch of the fund's owner [uid]: a shared-book transfer from their
   * `pf:` alias to [ACCOUNT_A], its transfer side and, with [withFee], its fee
   * in the zone, all with one `write_id`.
   */
  function transferOut(db: RoleDb, hid: string, uid: string, withFee: boolean): Promise<void> {
    const zone = `households/${hid}/private/${membershipIdOf(uid)}`;
    const writeId = `w-pf-out-${++writeCount}`;
    const batch = db.batch();
    batch.set(db.doc(`households/${hid}/transactions/tx-pf`), {
      ...transferContent('tx-pf', uid, `pf:${membershipIdOf(uid)}`, ACCOUNT_A),
      ...stamp('create', uid, { writeId }),
    });
    batch.set(db.doc(`${zone}/transfer_sides/tx-pf`), {
      id: 'tx-pf',
      side: 'source',
      fund_id: FUND,
      created_by: uid,
      created_at: ago(0),
      ...stamp('create', uid, { writeId }),
    });
    if (withFee) {
      batch.set(db.doc(`${zone}/transactions/tx-pf-fee`), {
        ...expenseContent('tx-pf-fee', uid, FUND),
        amount: 5000,
        origin: 'fee',
        fee_of: 'tx-pf',
        ...stamp('create', uid, { writeId }),
      });
    }
    return batch.commit();
  }

  it('the fund owner writes the pf: transfer and its transfer side in one batch', async () => {
    for (const uid of [OWNER, EDITOR]) {
      const hid = await fundHousehold(`pf-out-${uid}`, uid);
      await assertSucceeds(transferOut(dbOf(uid), hid, uid, false));
    }
  });

  it('with a fee of the fund in the zone, in the same batch', async () => {
    const hid = await fundHousehold('pf-out-fee', EDITOR);
    await assertSucceeds(transferOut(dbOf(EDITOR), hid, EDITOR, true));
  });

  it('nobody moves money out of the fund of another member', async () => {
    const hid = await fundHousehold('pf-out-other', EDITOR);
    await assertFails(
      dbOf(OWNER)
        .doc(`households/${hid}/transactions/tx-x`)
        .set({ ...transferContent('tx-x', OWNER, `pf:${membershipIdOf(EDITOR)}`, ACCOUNT_A), ...stamp('create', OWNER) }),
    );
  });
});

describe('a move between the shared book and a private zone (Story 6.5)', () => {
  const FUND_2 = 'fund-2';
  const FEE = 'tx-1-fee';
  const CREATED_AT = Timestamp.fromMillis(Date.UTC(2026, 10, 30, 3));
  const sharedIn = (hid: string): string => `households/${hid}`;
  const zoneIn = (hid: string, uid: string): string => `households/${hid}/private/${membershipIdOf(uid)}`;

  /** A household with funds [FUND] and [FUND_2] in the zone of [uid], and [seed]. */
  const moveHousehold = (
    name: string,
    uid: string,
    seed?: (admin: AdminDb, hid: string) => Promise<void>,
  ): Promise<string> =>
    household(name, async (admin, id) => {
      for (const fund of [FUND, FUND_2]) {
        await admin
          .doc(`${zoneIn(id, uid)}/accounts/${fund}`)
          .set({ ...newAccount(fund, uid), ...stored('create', uid) });
      }
      if (seed !== undefined) await seed(admin, id);
    });

  /** The `move_out` tombstone of transaction [id] of [kind], created by [createdBy], written by [uid]. */
  function tombstone(
    id: string,
    kind: string,
    createdBy: string,
    uid: string,
    { writeId, editedAt }: { writeId: string; editedAt: Timestamp },
  ): Record<string, unknown> {
    return {
      id,
      kind,
      created_by: createdBy,
      created_at: CREATED_AT,
      moved: true,
      deleted_at: editedAt,
      ...stamp('move_out', uid, { writeId, editedAt }),
    };
  }

  /** A stored tombstone of [id], as a seed. */
  function storedTombstone(id: string, kind: string, createdBy: string): Record<string, unknown> {
    return {
      ...tombstone(id, kind, createdBy, createdBy, { writeId: 'w-moved', editedAt: ago(10 * MINUTE) }),
      ...stored('move_out', createdBy),
      deleted_at: ago(10 * MINUTE),
    };
  }

  /** The fee of transfer [TX] on [account], created by [uid]. */
  function feeContent(uid: string, account: string): Record<string, unknown> {
    return { ...expenseContent(FEE, uid, account), amount: 5000, origin: 'fee', fee_of: TX };
  }

  interface Move {
    /** The zone it leaves and the zone it goes to (`households/{hid}` or a private zone). */
    from: string;
    to: string;
    /** Its content in the new zone. */
    content: Record<string, unknown>;
    /** `create` or `move_in`. */
    op: string;
    /** `before` of its history entry (the private zone only). */
    before?: Record<string, unknown> | null;
  }

  /**
   * The batch of [uid] moving every transaction of [moves] as the writer
   * does (AD-22): the document in its new zone, the tombstone where it was
   * and the history entry in the new zone, all with one stamp; [extra]
   * adds writes of its own.
   */
  function move(
    db: RoleDb,
    uid: string,
    moves: Move[],
    {
      extra,
      tombstoneChanges = {},
      targetWriteId,
      editedAt = ago(0),
    }: {
      extra?: (batch: ReturnType<RoleDb['batch']>, writeId: string, editedAt: Timestamp) => void;
      tombstoneChanges?: Record<string, unknown>;
      targetWriteId?: string;
      editedAt?: Timestamp;
    } = {},
  ): Promise<void> {
    const writeId = `w-move-${++writeCount}`;
    const batch = db.batch();
    for (const { from, to, content, op, before = null } of moves) {
      const id = content.id as string;
      const entryId = `h-${id}-${writeId}`;
      batch.set(db.doc(`${to}/transactions/${id}`), {
        ...content,
        ...stamp(op, uid, { writeId: targetWriteId ?? writeId, editedAt }),
      });
      batch.set(db.doc(`${from}/transactions/${id}`), {
        ...tombstone(id, content.kind as string, content.created_by as string, uid, { writeId, editedAt }),
        ...tombstoneChanges,
      });
      batch.set(db.doc(`${to}/history/${entryId}`), {
        id: entryId,
        transaction_id: id,
        before,
        after: content,
        created_by: uid,
        created_at: editedAt,
        ...stamp(op, uid, { writeId: targetWriteId ?? writeId, editedAt }),
      });
    }
    extra?.(batch, writeId, editedAt);
    return batch.commit();
  }

  it('the creator moves an expense into their private fund, back, and in again', async () => {
    for (const uid of [OWNER, EDITOR]) {
      const hid = await moveHousehold(`move-expense-${uid}`, uid, seedExpense(uid));
      const db = dbOf(uid);
      const shared = expenseContent(TX, uid);
      const inFund = expenseContent(TX, uid, FUND);
      // The first move creates it in the zone.
      await assertSucceeds(
        move(db, uid, [{ from: sharedIn(hid), to: zoneIn(hid, uid), content: inFund, op: 'create', before: shared }]),
      );
      // Back over the tombstone of the shared book, the entry without `before`.
      await assertSucceeds(move(db, uid, [{ from: zoneIn(hid, uid), to: sharedIn(hid), content: shared, op: 'move_in' }]));
      await assertSucceeds(
        move(db, uid, [{ from: sharedIn(hid), to: zoneIn(hid, uid), content: inFund, op: 'move_in', before: shared }]),
      );
    }
  });

  it('a first move keeps the kind, created_at and edited_at of the transaction', async () => {
    const hid = await moveHousehold('move-identity', OWNER, seedExpense(OWNER));
    const db = dbOf(OWNER);
    const shared = expenseContent(TX, OWNER);
    const inFund = expenseContent(TX, OWNER, FUND);
    const into = (content: Record<string, unknown>, options = {}): Promise<void> =>
      move(db, OWNER, [{ from: sharedIn(hid), to: zoneIn(hid, OWNER), content, op: 'create', before: shared }], {
        tombstoneChanges: { kind: 'expense' },
        ...options,
      });
    await assertFails(into({ ...inFund, kind: 'income' }));
    await assertFails(into({ ...inFund, created_at: ago(DAY) }));
    await assertFails(
      move(db, OWNER, [{ from: sharedIn(hid), to: zoneIn(hid, OWNER), content: inFund, op: 'create', before: shared }], {
        tombstoneChanges: { edited_at: ago(-MINUTE), deleted_at: ago(-MINUTE) },
      }),
    );
    await assertSucceeds(into(inFund));
  });

  it('a transfer between two own funds moves into the shared book with its fee and transfer side, and back', async () => {
    const uid = EDITOR;
    const hid = await moveHousehold('move-transfer', uid, async (admin, id) => {
      await admin
        .doc(`${zoneIn(id, uid)}/transactions/${TX}`)
        .set({ ...transferContent(TX, uid, FUND, FUND_2), ...stored('create', uid) });
      await admin.doc(`${zoneIn(id, uid)}/transactions/${FEE}`).set({ ...feeContent(uid, FUND), ...stored('create', uid) });
    });
    const db = dbOf(uid);
    const alias = `pf:${membershipIdOf(uid)}`;
    await assertSucceeds(
      move(
        db,
        uid,
        [
          { from: zoneIn(hid, uid), to: sharedIn(hid), content: transferContent(TX, uid, ACCOUNT_A, alias), op: 'create' },
          { from: zoneIn(hid, uid), to: sharedIn(hid), content: feeContent(uid, ACCOUNT_A), op: 'create' },
        ],
        {
          extra: (batch, writeId, editedAt) =>
            batch.set(db.doc(`${zoneIn(hid, uid)}/transfer_sides/${TX}`), {
              id: TX,
              side: 'dest',
              fund_id: FUND_2,
              created_by: uid,
              created_at: editedAt,
              ...stamp('create', uid, { writeId, editedAt }),
            }),
        },
      ),
    );
    // Back into the zone over both tombstones; the transfer side stays.
    await assertSucceeds(
      move(db, uid, [
        {
          from: sharedIn(hid),
          to: zoneIn(hid, uid),
          content: transferContent(TX, uid, FUND, FUND_2),
          op: 'move_in',
          before: transferContent(TX, uid, ACCOUNT_A, FUND_2),
        },
        {
          from: sharedIn(hid),
          to: zoneIn(hid, uid),
          content: feeContent(uid, FUND),
          op: 'move_in',
          before: feeContent(uid, ACCOUNT_A),
        },
      ]),
    );
  });

  it('a transfer from an own fund to the shared book moves into the zone while its fee stays there', async () => {
    const uid = OWNER;
    const alias = `pf:${membershipIdOf(uid)}`;
    const hid = await moveHousehold('move-fee-stays', uid, async (admin, id) => {
      await admin
        .doc(`households/${id}/transactions/${TX}`)
        .set({ ...transferContent(TX, uid, alias, ACCOUNT_A), ...stored('create', uid) });
      await admin.doc(`${zoneIn(id, uid)}/transfer_sides/${TX}`).set({
        id: TX,
        side: 'source',
        fund_id: FUND,
        created_by: uid,
        created_at: ago(DAY),
        ...stored('create', uid),
      });
      await admin.doc(`${zoneIn(id, uid)}/transactions/${FEE}`).set({ ...feeContent(uid, FUND), ...stored('create', uid) });
    });
    const db = dbOf(uid);
    await assertSucceeds(
      move(
        db,
        uid,
        [
          {
            from: sharedIn(hid),
            to: zoneIn(hid, uid),
            content: transferContent(TX, uid, FUND, FUND_2),
            op: 'create',
            before: transferContent(TX, uid, FUND, ACCOUNT_A),
          },
        ],
        {
          extra: (batch, writeId, editedAt) => {
            const protocol = stamp('update', uid, { writeId, editedAt });
            batch.set(db.doc(`${zoneIn(hid, uid)}/transactions/${FEE}`), { note: 'moved', ...protocol }, { merge: true });
            batch.set(db.doc(`${zoneIn(hid, uid)}/history/h-fee-${writeId}`), {
              ...newHistory(`h-fee-${writeId}`, uid, FEE),
              created_at: editedAt,
              ...protocol,
            });
          },
        },
      ),
    );
  });

  it('a move_out needs its transaction alive in the other zone, with the same write_id, in the same batch', async () => {
    const uid = OWNER;
    const hid = await moveHousehold('move-pair', uid, seedExpense(uid));
    const db = dbOf(uid);
    const editedAt = ago(0);
    await assertFails(
      db.doc(`${sharedIn(hid)}/transactions/${TX}`).set(tombstone(TX, 'expense', uid, uid, { writeId: 'w-alone', editedAt })),
    );
    await assertFails(
      move(db, uid, [{ from: sharedIn(hid), to: zoneIn(hid, uid), content: expenseContent(TX, uid, FUND), op: 'create' }], {
        targetWriteId: 'w-another',
      }),
    );
    // A deleted document in the other zone is no move.
    await assertFails(
      move(db, uid, [
        {
          from: sharedIn(hid),
          to: zoneIn(hid, uid),
          content: { ...expenseContent(TX, uid, FUND), deleted_at: ago(0) },
          op: 'create',
        },
      ]),
    );
  });

  it('a tombstone keeps only its own fields, deleted at its edit', async () => {
    const uid = OWNER;
    const hid = await moveHousehold('move-tombstone', uid, seedExpense(uid));
    const db = dbOf(uid);
    const to = { from: sharedIn(hid), to: zoneIn(hid, uid), content: expenseContent(TX, uid, FUND), op: 'create' };
    await assertFails(move(db, uid, [to], { tombstoneChanges: { amount: 50000 } }));
    await assertFails(move(db, uid, [to], { tombstoneChanges: { note: '' } }));
    await assertFails(move(db, uid, [to], { tombstoneChanges: { deleted_at: ago(MINUTE) } }));
    await assertFails(move(db, uid, [to], { tombstoneChanges: { moved: false } }));
    await assertFails(move(db, uid, [to], { tombstoneChanges: { created_at: ago(0) } }));
    await assertSucceeds(move(db, uid, [to]));
  });

  it('only the creator moves a live transaction', async () => {
    const hid = await moveHousehold('move-creator', EDITOR, async (admin, id) => {
      await seedExpense(OWNER)(admin, id);
      await admin
        .doc(`households/${id}/transactions/tx-deleted`)
        .set({ ...expenseContent('tx-deleted', EDITOR), deleted_at: ago(MINUTE), ...stored('delete', EDITOR) });
    });
    const db = dbOf(EDITOR);
    // The editor's own copy in their zone would be a valid create; the tombstone of the owner's expense is not.
    await assertFails(
      move(db, EDITOR, [
        { from: sharedIn(hid), to: zoneIn(hid, EDITOR), content: expenseContent(TX, EDITOR, FUND), op: 'create' },
      ]),
    );
    await assertFails(
      move(db, EDITOR, [
        {
          from: sharedIn(hid),
          to: zoneIn(hid, EDITOR),
          content: expenseContent('tx-deleted', EDITOR, FUND),
          op: 'create',
        },
      ]),
    );
  });

  it('a tombstone keeping the identity of a transaction someone else created is refused', async () => {
    const hid = await moveHousehold('move-not-creator', EDITOR, seedExpense(OWNER));
    const db = dbOf(EDITOR);
    const writeId = `w-not-creator-${++writeCount}`;
    const editedAt = ago(0);
    const batch = db.batch();
    // A valid create of the same ID in the editor's zone, with the same write_id.
    batch.set(db.doc(`${zoneIn(hid, EDITOR)}/transactions/${TX}`), {
      ...expenseContent(TX, EDITOR, FUND),
      ...stamp('create', EDITOR, { writeId, editedAt }),
    });
    // The owner's expense as a tombstone that keeps its identity.
    batch.set(db.doc(`${sharedIn(hid)}/transactions/${TX}`), tombstone(TX, 'expense', OWNER, EDITOR, { writeId, editedAt }));
    await assertFails(batch.commit());
  });

  it('a tombstone takes no create, update, delete or restore, and a move_in only from its creator', async () => {
    const hid = await moveHousehold('move-dead', OWNER, async (admin, id) => {
      await admin.doc(`households/${id}/transactions/${TX}`).set(storedTombstone(TX, 'expense', OWNER));
      await admin
        .doc(`${zoneIn(id, OWNER)}/transactions/${TX}`)
        .set({ ...expenseContent(TX, OWNER, FUND), ...stored('create', OWNER) });
    });
    const path = `${sharedIn(hid)}/transactions/${TX}`;
    const db = dbOf(OWNER);
    await assertFails(db.doc(path).set(newExpense(TX, OWNER)));
    await assertFails(db.doc(path).set({ note: 'x', ...stamp('update', OWNER) }, { merge: true }));
    await assertFails(db.doc(path).set({ deleted_at: ago(0), ...stamp('delete', OWNER) }, { merge: true }));
    await assertFails(db.doc(path).set({ deleted_at: null, ...stamp('restore', OWNER) }, { merge: true }));
    await assertFails(db.doc(path).set({ deleted_at: null, moved: null, ...stamp('restore', OWNER) }, { merge: true }));
    // Another recorder cannot bring the owner's transaction back in.
    await assertFails(dbOf(EDITOR).doc(path).set({ ...expenseContent(TX, OWNER), ...stamp('move_in', EDITOR) }));

    /** The move_in of [TX] (with [changes]) and the tombstone it leaves in the zone, in one batch. */
    function moveBack(changes: Record<string, unknown>): Promise<void> {
      const writeId = `w-back-${++writeCount}`;
      const editedAt = ago(0);
      const batch = db.batch();
      batch.set(db.doc(path), { ...expenseContent(TX, OWNER), ...stamp('move_in', OWNER, { writeId, editedAt }), ...changes });
      batch.set(
        db.doc(`${zoneIn(hid, OWNER)}/transactions/${TX}`),
        tombstone(TX, 'expense', OWNER, OWNER, { writeId, editedAt }),
      );
      return batch.commit();
    }

    // A move_in alone leaves the transaction alive in the zone: refused.
    await assertFails(db.doc(path).set({ ...expenseContent(TX, OWNER), ...stamp('move_in', OWNER) }));
    // Paired, still without `moved`, deleted_at or a change of identity.
    await assertFails(moveBack({ moved: true }));
    await assertFails(moveBack({ created_at: ago(0) }));
    await assertFails(moveBack({ deleted_at: ago(0) }));
    await assertSucceeds(moveBack({}));
  });

  it('a move batch sent again unchanged is taken; changed, it is refused', async () => {
    const uid = OWNER;
    const hid = await moveHousehold('move-resend', uid, seedExpense(uid));
    const db = dbOf(uid);
    await assertSucceeds(
      move(db, uid, [
        { from: sharedIn(hid), to: zoneIn(hid, uid), content: expenseContent(TX, uid, FUND), op: 'create' },
      ]),
    );
    // The move back: a move_in over the shared tombstone, a move_out in the zone, the entry.
    const writeId = `w-resend-${++writeCount}`;
    const editedAt = ago(0);
    const entryId = `h-resend-${writeId}`;
    function moveBack(amount: number): Promise<void> {
      const batch = db.batch();
      const content = { ...expenseContent(TX, uid), amount };
      batch.set(db.doc(`${sharedIn(hid)}/transactions/${TX}`), {
        ...content,
        ...stamp('move_in', uid, { writeId, editedAt }),
      });
      batch.set(
        db.doc(`${zoneIn(hid, uid)}/transactions/${TX}`),
        tombstone(TX, 'expense', uid, uid, { writeId, editedAt }),
      );
      batch.set(db.doc(`${sharedIn(hid)}/history/${entryId}`), {
        id: entryId,
        transaction_id: TX,
        before: null,
        after: content,
        created_by: uid,
        created_at: editedAt,
        ...stamp('move_in', uid, { writeId, editedAt }),
      });
      return batch.commit();
    }
    await assertSucceeds(moveBack(50000));
    await assertSucceeds(moveBack(50000));
    await assertFails(moveBack(60000));
  });

  it('a move_out from the private zone needs the transaction alive in the shared book', async () => {
    const uid = OWNER;
    const hid = await moveHousehold('move-out-zone', uid, async (admin, id) => {
      await admin
        .doc(`${zoneIn(id, uid)}/transactions/${TX}`)
        .set({ ...expenseContent(TX, uid, FUND), ...stored('create', uid) });
    });
    await assertFails(
      dbOf(uid)
        .doc(`${zoneIn(hid, uid)}/transactions/${TX}`)
        .set(tombstone(TX, 'expense', uid, uid, { writeId: 'w-zone-alone', editedAt: ago(0) })),
    );
  });

  it('no write sets moved on a live transaction, and move_in needs a tombstone', async () => {
    const hid = await moveHousehold('move-flag', OWNER, seedExpense(OWNER));
    const db = dbOf(OWNER);
    const path = `${sharedIn(hid)}/transactions/${TX}`;
    await assertFails(db.doc(path).set({ moved: true, ...stamp('update', OWNER) }, { merge: true }));
    await assertFails(db.doc(path).set({ moved: true, deleted_at: ago(0), ...stamp('delete', OWNER) }, { merge: true }));
    await assertFails(db.doc(path).set({ ...expenseContent(TX, OWNER), ...stamp('move_in', OWNER) }));
    await assertFails(
      db.doc(`${sharedIn(hid)}/transactions/tx-new`).set({ ...newExpense('tx-new', OWNER), moved: true }),
    );
    await assertSucceeds(db.doc(path).set({ note: 'x', ...stamp('update', OWNER) }, { merge: true }));
  });

  it('a move into the private zone keeps real account IDs there', async () => {
    const uid = OWNER;
    const hid = await moveHousehold('move-alias', uid, seedExpense(uid));
    await assertFails(
      move(dbOf(uid), uid, [
        {
          from: sharedIn(hid),
          to: zoneIn(hid, uid),
          content: expenseContent(TX, uid, `pf:${membershipIdOf(uid)}`),
          op: 'create',
        },
      ]),
    );
  });

  it('a move older than the stored edit is refused', async () => {
    const uid = OWNER;
    const toZone = (hid: string): Move => ({
      from: sharedIn(hid),
      to: zoneIn(hid, uid),
      content: expenseContent(TX, uid, FUND),
      op: 'create',
    });
    // Stored 10 minutes ago: a move stamped 20 minutes ago loses (AD-12).
    const later = await moveHousehold('move-older', uid, seedExpense(uid));
    await assertFails(move(dbOf(uid), uid, [toZone(later)], { editedAt: ago(20 * MINUTE) }));
    // Stored 30 minutes ago: the same move is taken.
    const earlier = await moveHousehold(
      'move-older-taken',
      uid,
      seedExpense(uid, { edited_at: ago(30 * MINUTE), server_updated_at: ago(30 * MINUTE) }),
    );
    await assertSucceeds(move(dbOf(uid), uid, [toZone(earlier)], { editedAt: ago(20 * MINUTE) }));
  });

  it('a move_in is checked as a create of its new zone', async () => {
    const uid = OWNER;
    const db = dbOf(uid);
    // Back into the shared book: a real account of the book, never a fund alias.
    const back = await moveHousehold('move-in-shared', uid, async (admin, id) => {
      await admin.doc(`households/${id}/transactions/${TX}`).set(storedTombstone(TX, 'expense', uid));
      await admin.doc(`${zoneIn(id, uid)}/transactions/${TX}`).set({ ...expenseContent(TX, uid, FUND), ...stored('create', uid) });
    });
    const toShared = (account: string): Move => ({
      from: zoneIn(back, uid),
      to: sharedIn(back),
      content: expenseContent(TX, uid, account),
      op: 'move_in',
    });
    await assertFails(move(db, uid, [toShared(`pf:${membershipIdOf(EDITOR)}`)]));
    await assertFails(move(db, uid, [toShared(`pf:${membershipIdOf(uid)}`)]));
    await assertFails(move(db, uid, [toShared('account-missing')]));
    await assertSucceeds(move(db, uid, [toShared(ACCOUNT_A)]));
    // Into the private zone: real account IDs, never an alias (as a create there).
    const into = await moveHousehold('move-in-zone', uid, async (admin, id) => {
      await admin.doc(`households/${id}/transactions/${TX}`).set({ ...expenseContent(TX, uid), ...stored('create', uid) });
      await admin.doc(`${zoneIn(id, uid)}/transactions/${TX}`).set(storedTombstone(TX, 'expense', uid));
    });
    const toZone = (account: string): Move => ({
      from: sharedIn(into),
      to: zoneIn(into, uid),
      content: expenseContent(TX, uid, account),
      op: 'move_in',
      before: expenseContent(TX, uid),
    });
    await assertFails(move(db, uid, [toZone(`pf:${membershipIdOf(uid)}`)]));
    await assertSucceeds(move(db, uid, [toZone(FUND)]));
  });

  // The heaviest move batches the planner allows (20 lookups and fewer):
  // the rules must take them within their limit of 20 for a batch.
  it('a transfer moving back into the shared book while its fee stays in the zone, with a new transfer side', async () => {
    const uid = OWNER;
    const alias = `pf:${membershipIdOf(uid)}`;
    const hid = await moveHousehold('move-heavy-fee-stays', uid, async (admin, id) => {
      await admin.doc(`households/${id}/transactions/${TX}`).set(storedTombstone(TX, 'transfer', uid));
      await admin
        .doc(`${zoneIn(id, uid)}/transactions/${TX}`)
        .set({ ...transferContent(TX, uid, FUND, FUND_2), ...stored('create', uid) });
      await admin.doc(`${zoneIn(id, uid)}/transactions/${FEE}`).set({ ...feeContent(uid, FUND), ...stored('create', uid) });
    });
    const db = dbOf(uid);
    await assertSucceeds(
      move(
        db,
        uid,
        [{ from: zoneIn(hid, uid), to: sharedIn(hid), content: transferContent(TX, uid, alias, ACCOUNT_A), op: 'move_in' }],
        {
          extra: (batch, writeId, editedAt) => {
            const protocol = stamp('update', uid, { writeId, editedAt });
            batch.set(db.doc(`${zoneIn(hid, uid)}/transactions/${FEE}`), { note: 'moved', ...protocol }, { merge: true });
            batch.set(db.doc(`${zoneIn(hid, uid)}/history/h-fee-${writeId}`), {
              ...newHistory(`h-fee-${writeId}`, uid, FEE),
              created_at: editedAt,
              ...protocol,
            });
            batch.set(db.doc(`${zoneIn(hid, uid)}/transfer_sides/${TX}`), {
              id: TX,
              side: 'source',
              fund_id: FUND,
              created_by: uid,
              created_at: editedAt,
              ...stamp('create', uid, { writeId, editedAt }),
            });
          },
        },
      ),
    );
  });

  it('a transfer and its fee moving back into the shared book over their tombstones, with a repin', async () => {
    const uid = EDITOR;
    const alias = `pf:${membershipIdOf(uid)}`;
    const hid = await moveHousehold('move-heavy-repin', uid, async (admin, id) => {
      await admin.doc(`households/${id}/transactions/${TX}`).set(storedTombstone(TX, 'transfer', uid));
      await admin.doc(`households/${id}/transactions/${FEE}`).set(storedTombstone(FEE, 'expense', uid));
      await admin
        .doc(`${zoneIn(id, uid)}/transactions/${TX}`)
        .set({ ...transferContent(TX, uid, FUND, FUND_2), ...stored('create', uid) });
      await admin.doc(`${zoneIn(id, uid)}/transactions/${FEE}`).set({ ...feeContent(uid, FUND), ...stored('create', uid) });
      await admin.doc(`${zoneIn(id, uid)}/transfer_sides/${TX}`).set({
        id: TX,
        side: 'dest',
        fund_id: FUND,
        created_by: uid,
        created_at: ago(DAY),
        ...stored('create', uid),
      });
    });
    const db = dbOf(uid);
    await assertSucceeds(
      move(
        db,
        uid,
        [
          { from: zoneIn(hid, uid), to: sharedIn(hid), content: transferContent(TX, uid, ACCOUNT_A, alias), op: 'move_in' },
          { from: zoneIn(hid, uid), to: sharedIn(hid), content: feeContent(uid, ACCOUNT_A), op: 'move_in' },
        ],
        {
          extra: (batch, writeId, editedAt) =>
            batch.set(
              db.doc(`${zoneIn(hid, uid)}/transfer_sides/${TX}`),
              { fund_id: FUND_2, ...stamp('repin', uid, { writeId, editedAt }) },
              { merge: true },
            ),
        },
      ),
    );
  });
});

describe('private zone document (Story 6.1)', () => {
  const me = membershipIdOf(OWNER);
  const zoneIn = (hid: string): string => `households/${hid}/private/${me}`;
  /** A household whose owner zone has fund [FUND] and, when [withDocument], the zone document. */
  const zoneHousehold = (name: string, withDocument: boolean): Promise<string> =>
    household(name, async (admin, id) => {
      await admin.doc(`${zoneIn(id)}/accounts/${FUND}`).set({ ...newAccount(FUND, OWNER), ...stored('create', OWNER) });
      if (withDocument) await admin.doc(zoneIn(id)).set(storedZoneDocument(me, OWNER, FUND));
    });

  it('create: the write protocol, the known keys only, its own ID, a fund of the zone', async () => {
    const db = dbOf(OWNER);
    const refused: [string, Record<string, unknown>][] = [
      ['no server time', { ...newZoneDocument(me, OWNER, FUND), server_updated_at: ago(MINUTE) }],
      ['an unknown key', { ...newZoneDocument(me, OWNER, FUND), name: 'Quỹ' }],
      ['another id', { ...newZoneDocument(me, OWNER, FUND), id: 'm-other' }],
      ['a fund that is not a string', newZoneDocument(me, OWNER, 42 as unknown as string)],
      ['a fund the zone does not have', newZoneDocument(me, OWNER, 'fund-missing')],
      ['a deleted document', { ...newZoneDocument(me, OWNER, FUND), deleted_at: ago(0) }],
    ];
    for (const [why, data] of refused) {
      const hid = await zoneHousehold(`zone-doc-create-${why.replace(/ /g, '-')}`, false);
      await assertFails(db.doc(zoneIn(hid)).set(data));
      await assertSucceeds(db.doc(zoneIn(hid)).set(newZoneDocument(me, OWNER, FUND)));
    }
    const empty = await zoneHousehold('zone-doc-create-null', false);
    await assertSucceeds(db.doc(zoneIn(empty)).set(newZoneDocument(me, OWNER, null)));
  });

  it('create: a fund created in the same batch counts', async () => {
    const hid = await household('zone-doc-same-batch');
    const db = dbOf(OWNER);
    const writeId = `w-zone-batch-${++writeCount}`;
    const batch = db.batch();
    batch.set(db.doc(`${zoneIn(hid)}/accounts/fund-new`), {
      ...newAccount('fund-new', OWNER),
      type: 'fund',
      ...stamp('create', OWNER, { writeId }),
    });
    batch.set(db.doc(zoneIn(hid)), { ...newZoneDocument(me, OWNER, 'fund-new'), ...stamp('create', OWNER, { writeId }) });
    await assertSucceeds(batch.commit());
  });

  it('create only on a missing document', async () => {
    const hid = await zoneHousehold('zone-doc-exists', true);
    await assertFails(dbOf(OWNER).doc(zoneIn(hid)).set(newZoneDocument(me, OWNER, FUND)));
  });

  it('update: only the fund and the protocol fields change, to a fund of the zone', async () => {
    const hid = await zoneHousehold('zone-doc-update', true);
    const db = dbOf(OWNER);
    const update = (extra: Record<string, unknown>): Promise<void> =>
      db.doc(zoneIn(hid)).set({ id: me, default_receiving_fund_id: FUND, ...stamp('update', OWNER), ...extra }, { merge: true });
    await assertFails(update({ created_by: EDITOR }));
    await assertFails(update({ name: 'Quỹ' }));
    await assertFails(update({ default_receiving_fund_id: 'fund-missing' }));
    await assertFails(update({ default_receiving_fund_id: 42 }));
    await assertFails(update({ deleted_at: ago(0) }));
    await assertFails(update({ server_updated_at: ago(MINUTE) }));
    await assertFails(update({ edited_at: ago(20 * MINUTE) }));
    await assertSucceeds(update({ default_receiving_fund_id: null }));
    await assertSucceeds(update({}));
  });
});

describe('write protocol (AD-12)', () => {
  const txPath = (hid: string, id = TX): string => `households/${hid}/transactions/${id}`;

  it('server_updated_at must be the request time', async () => {
    const hid = await household('stamped');
    const db = dbOf(OWNER);
    await assertFails(db.doc(txPath(hid, 'a')).set({ ...newExpense('a', OWNER), server_updated_at: ago(MINUTE) }));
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
    // A move_out keeps no content and needs its move in the same batch
    // (Story 6.5): merged into the stored document alone, it is refused.
    await assertFails(db.doc(txPath(hid)).set({ note: 'y', ...stamp('move_out', OWNER) }, { merge: true }));
    await assertFails(db.doc(txPath(hid, 'missing')).set({ ...expenseContent('missing', OWNER), ...stamp('move_in', OWNER) }));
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
      // Deleted for good by `purgeAccount`: no write any more.
      const purged = { ...deleted(ago(DAY)), purged_at: ago(DAY) };
      await admin.doc(`households/${id}/accounts/acc-purged`).set({ ...newAccount('acc-purged', OWNER), ...purged });
      await admin
        .doc(`households/${id}/private/${membershipIdOf(OWNER)}/accounts/fund-purged`)
        .set({ ...newAccount('fund-purged', OWNER), ...purged });
    });
    const db = dbOf(OWNER);
    for (const path of ['accounts/acc-purged', `private/${membershipIdOf(OWNER)}/accounts/fund-purged`]) {
      await assertFails(
        db.doc(`households/${hid}/${path}`).set({ deleted_at: null, ...stamp('restore', OWNER) }, { merge: true }),
      );
    }
    // Nor may a client write `purged_at`, or record on a purged account.
    await assertFails(
      db.doc(`households/${hid}/accounts/acc-p`).set({ ...newAccount('acc-p', OWNER), purged_at: ago(0) }),
    );
    await assertFails(
      db
        .doc(`households/${hid}/accounts/acc-old`)
        .set({ deleted_at: null, purged_at: ago(0), ...stamp('restore', OWNER) }, { merge: true }),
    );
    await assertFails(
      db.doc(txPath(hid, 'on-purged')).set({ ...newExpense('on-purged', OWNER), account_id: 'acc-purged' }),
    );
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

  it('a history entry records the operation of its transaction', async () => {
    const hid = await household(
      'history-op',
      seedExpense(OWNER, { deleted_at: ago(MINUTE), ...stored('delete', OWNER, { serverAt: ago(MINUTE) }) }),
    );
    const db = dbOf(OWNER);
    const history = (id: string): string => `households/${hid}/history/${id}`;
    // A create too: the fee an edit adds to its transfer (epic 3 retro, B6).
    await assertSucceeds(
      writeWithHistory(db, txPath(hid, 'new'), history('h-c'), OWNER, {
        op: 'create',
        txChanges: expenseContent('new', OWNER),
      }),
    );
    // `move_out` is no operation of a history entry, and `move_in` only over
    // a tombstone (Story 6.5).
    await assertFails(
      writeWithHistory(db, txPath(hid), history('h-m'), OWNER, { op: 'move_out', txChanges: { deleted_at: null } }),
    );
    await assertFails(
      writeWithHistory(db, txPath(hid), history('h-i'), OWNER, { op: 'move_in', txChanges: { deleted_at: null } }),
    );
    const restore = { op: 'restore', txChanges: { deleted_at: null } };
    await assertFails(writeWithHistory(db, txPath(hid), history('h-d'), OWNER, { ...restore, entry: { id: 'other' } }));
    await assertFails(
      writeWithHistory(db, txPath(hid), history('h-x'), OWNER, { ...restore, entry: { transaction_id: null } }),
    );
    await assertSucceeds(writeWithHistory(db, txPath(hid), history('h-r'), OWNER, restore));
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
      const hid = await household('rejected-private', async (admin, id) => {
        const zone = `households/${id}/private/${membershipIdOf(EDITOR)}`;
        await admin.doc(`${zone}/transactions/${TX}`).set({ ...expenseContent(TX, EDITOR, FUND), ...stored('create', EDITOR) });
      });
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
      const hid = await household('rejected-change', async (admin, id) => {
        await seedExpense(OWNER)(admin, id);
        const zone = `households/${id}/private/${membershipIdOf(EDITOR)}`;
        await admin.doc(`${zone}/transactions/${TX}`).set({ ...expenseContent(TX, EDITOR, FUND), ...stored('create', EDITOR) });
      });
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

  it('a transfer side is created once, then changed only by a repin (Story 6.3)', async () => {
    const zoneIn = (id: string): string => `households/${id}/private/${membershipIdOf(OWNER)}`;
    const hid = await household('transfer-side', async (admin, id) => {
      for (const fund of [FUND, 'fund-2']) {
        await admin.doc(`${zoneIn(id)}/accounts/${fund}`).set({ ...newAccount(fund, OWNER), ...stored('create', OWNER) });
      }
    });
    const db = dbOf(OWNER);
    const path = `${zoneIn(hid)}/transfer_sides/tx-s`;
    const side = { id: 'tx-s', side: 'dest', fund_id: FUND, created_by: OWNER, created_at: ago(0), ...stamp('create', OWNER) };
    const received = { to_amount: 2500000, to_currency: 'VND', to_fx_to_main: '1' };
    // Create: a known side, a fund of the zone, the known keys only, and
    // what the fund receives as all three fields or none, on a destination
    // only.
    await assertFails(db.doc(path).set({ ...side, side: 'middle' }));
    await assertFails(db.doc(path).set({ ...side, side: 'source', ...received }));
    await assertFails(db.doc(path).set({ ...side, fund_id: 'fund-missing' }));
    await assertFails(db.doc(path).set({ ...side, note: 'x' }));
    await assertFails(db.doc(path).set({ ...side, to_amount: 2500000 }));
    await assertFails(db.doc(path).set({ ...side, ...received, to_fx_to_main: null }));
    await assertFails(db.doc(path).set({ ...side, ...received, to_amount: 0 }));
    await assertFails(db.doc(path).set({ ...side, ...received, to_amount: 2.5 }));
    await assertSucceeds(db.doc(path).set(side));
    await assertFails(db.doc(path).set(side));
    // Changes: a repin only, with a later edit, the same side and identity.
    let seconds = 0;
    const repin = (fields: Record<string, unknown>, op = 'repin'): Promise<void> =>
      db.doc(path).set({ ...stamp(op, OWNER, { editedAt: ago(-1000 * ++seconds) }), ...fields }, { merge: true });
    await assertFails(repin({ fund_id: 'fund-2' }, 'update'));
    await assertFails(repin({ fund_id: 'fund-2' }, 'restore'));
    await assertFails(repin({ fund_id: 'fund-missing' }));
    await assertFails(repin({ fund_id: 'fund-2', side: 'source' }));
    await assertFails(repin({ fund_id: 'fund-2', created_by: EDITOR }));
    await assertFails(repin({ fund_id: 'fund-2', created_at: ago(DAY) }));
    await assertFails(repin({ fund_id: 'fund-2', note: 'x' }));
    await assertFails(repin({ fund_id: 'fund-2', to_amount: 2500000 }));
    await assertFails(repin({ fund_id: 'fund-2', edited_at: ago(DAY) }));
    await assertSucceeds(repin({ fund_id: 'fund-2' }));
    await assertSucceeds(repin({ fund_id: FUND, ...received }));
    await assertSucceeds(repin({ fund_id: 'fund-2', to_amount: null, to_currency: null, to_fx_to_main: null }));
    await assertFails(db.doc(path).delete());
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
    await assertFails(db.doc(groupPath(hid, 'g-z')).set({ ...newAccountGroup('g-z', OWNER), server_updated_at: ago(MINUTE) }));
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
    await assertFails(db.doc(categoryPath(hid, 'c-z')).set({ ...newCategory('c-z', OWNER), server_updated_at: ago(MINUTE) }));
    await assertFails(db.doc(categoryPath(hid, 'c-t')).set(newCategory('c-t', OWNER, 'transfer')));
    await assertFails(db.doc(categoryPath(hid, 'c-n')).set({ ...newCategory('c-n', OWNER), kind: null }));
    await assertSucceeds(db.doc(categoryPath(hid, 'c-in')).set(newCategory('c-in', OWNER, 'income')));
    await assertSucceeds(db.doc(categoryPath(hid, 'c-ex')).set(newCategory('c-ex', OWNER, 'expense')));
  });

  it('the icon is null or a key of 1 to 40 characters of a-z, 0-9 and -', async () => {
    const hid = await household('category-icon', seedCategory());
    const db = dbOf(OWNER);
    const create = (id: string, icon: unknown): Promise<void> =>
      db.doc(categoryPath(hid, id)).set({ ...newCategory(id, OWNER), icon });
    await assertSucceeds(create('c-i1', 'fork-knife'));
    await assertSucceeds(create('c-i2', null));
    await assertSucceeds(create('c-i3', 'a'.repeat(40)));
    await assertFails(create('c-i4', 'a'.repeat(41)));
    await assertFails(create('c-i5', ''));
    await assertFails(create('c-i6', 'Fork-Knife'));
    await assertFails(create('c-i7', 'fork_knife'));
    await assertFails(create('c-i8', 5));
    const update = (icon: unknown, at = ago(0)): Promise<void> =>
      db.doc(categoryPath(hid)).set({ icon, ...stamp('update', OWNER, { editedAt: at }) }, { merge: true });
    await assertFails(update('bad key'));
    await assertFails(update(['bus']));
    await assertSucceeds(update('bus'));
    await assertSucceeds(update(null, ago(-MINUTE)));
  });

  it('the kind never changes', async () => {
    const hid = await household('category-kind', seedCategory());
    const db = dbOf(OWNER);
    await assertFails(db.doc(categoryPath(hid)).set({ kind: 'income', ...stamp('update', OWNER) }, { merge: true }));
    await assertSucceeds(db.doc(categoryPath(hid)).set({ hidden: true, ...stamp('update', OWNER) }, { merge: true }));
  });

  it('the seed of createHousehold takes a later update', async () => {
    // Seeded with the server time as `edited_at`, as the Command does.
    const hid = await household('category-seeded', async (admin, id) => {
      await seedCategory({ edited_at: ago(MINUTE) })(admin, id);
      await admin.doc(categoryPath(id, 'cat-0')).set({
        ...newCategory('cat-0', OWNER),
        created_at: ago(DAY),
        ...stored('create', OWNER),
      });
    });
    await assertSucceeds(
      dbOf(OWNER)
        .doc(categoryPath(hid))
        .set({ parent_id: 'cat-0', sort_order: 0, ...stamp('update', OWNER) }, { merge: true }),
    );
  });
});

describe('category delete and replaced_by (Story 3.18)', () => {
  const categoryPath = (hid: string, id: string): string => `households/${hid}/categories/${id}`;
  const SRC = 'cat-src';
  const RECV = 'cat-recv';
  const seedCategories = async (admin: AdminDb, hid: string): Promise<void> => {
    for (const [id, kind] of [
      [SRC, 'expense'],
      [RECV, 'expense'],
      ['cat-income', 'income'],
    ] as const) {
      await admin.doc(categoryPath(hid, id)).set({
        ...newCategory(id, OWNER, kind),
        created_at: ago(DAY),
        ...stored('create', OWNER, { editedAt: ago(10 * MINUTE) }),
      });
    }
    await admin.doc(categoryPath(hid, 'cat-gone')).set({
      ...newCategory('cat-gone', OWNER),
      created_at: ago(DAY),
      deleted_at: ago(2 * DAY),
      replaced_by: null,
      ...stored('delete', OWNER, { serverAt: ago(2 * DAY), editedAt: ago(2 * DAY) }),
    });
  };
  const del = (hid: string, id: string, replacedBy: unknown, uid = OWNER): Promise<void> =>
    dbOf(uid)
      .doc(categoryPath(hid, id))
      .set({ deleted_at: ago(0), replaced_by: replacedBy, ...stamp('delete', uid) }, { merge: true });

  it('the owner deletes a category with no receiver, or with a live one of the same kind', async () => {
    const hid = await household('category-delete-ok', seedCategories);
    await assertSucceeds(del(hid, SRC, RECV));
    const other = await household('category-delete-null', seedCategories);
    await assertSucceeds(del(other, SRC, null));
  });

  it('refuses a receiver that is deleted, of another kind, itself, missing or not an ID', async () => {
    const hid = await household('category-delete-bad', seedCategories);
    await assertFails(del(hid, SRC, 'cat-gone'));
    await assertFails(del(hid, SRC, 'cat-income'));
    await assertFails(del(hid, SRC, SRC));
    await assertFails(del(hid, SRC, 'cat-missing'));
    await assertFails(del(hid, SRC, 'a/b'));
    await assertFails(del(hid, SRC, 5));
  });

  it('a delete that changes another field is refused', async () => {
    const hid = await household('category-delete-field', seedCategories);
    await assertFails(
      dbOf(OWNER)
        .doc(categoryPath(hid, SRC))
        .set({ deleted_at: ago(0), replaced_by: RECV, name: 'x', ...stamp('delete', OWNER) }, { merge: true }),
    );
  });

  it('a receiver deleted in the same batch is refused; a parent and its subcategory take the same receiver', async () => {
    const hid = await household('category-delete-batch', seedCategories);
    const db = dbOf(OWNER);
    const batch = db.batch();
    const writeId = `w-delete-category-${++writeCount}`;
    const at = ago(0);
    batch.set(
      db.doc(categoryPath(hid, SRC)),
      { deleted_at: at, replaced_by: RECV, ...stamp('delete', OWNER, { writeId, editedAt: at }) },
      { merge: true },
    );
    batch.set(
      db.doc(categoryPath(hid, RECV)),
      { deleted_at: at, replaced_by: null, ...stamp('delete', OWNER, { writeId, editedAt: at }) },
      { merge: true },
    );
    await assertFails(batch.commit());
    const parentHid = await household('category-delete-children', async (admin, id) => {
      await seedCategories(admin, id);
      await admin.doc(categoryPath(id, 'cat-kid')).set({
        ...newCategory('cat-kid', OWNER),
        parent_id: SRC,
        created_at: ago(DAY),
        ...stored('create', OWNER, { editedAt: ago(10 * MINUTE) }),
      });
    });
    const parentDb = dbOf(OWNER);
    const both = parentDb.batch();
    const bothId = `w-delete-category-${++writeCount}`;
    const bothAt = ago(0);
    for (const id of [SRC, 'cat-kid']) {
      both.set(
        parentDb.doc(categoryPath(parentHid, id)),
        { deleted_at: bothAt, replaced_by: RECV, ...stamp('delete', OWNER, { writeId: bothId, editedAt: bothAt }) },
        { merge: true },
      );
    }
    await assertSucceeds(both.commit());
  });

  it('replaced_by on an ordinary update or a create is refused; null stays', async () => {
    const hid = await household('category-update-replaced', seedCategories);
    const db = dbOf(OWNER);
    await assertFails(
      db.doc(categoryPath(hid, SRC)).set({ replaced_by: RECV, ...stamp('update', OWNER, { editedAt: ago(0) }) }, { merge: true }),
    );
    await assertFails(db.doc(categoryPath(hid, 'cat-new')).set({ ...newCategory('cat-new', OWNER), replaced_by: RECV }));
    await assertSucceeds(db.doc(categoryPath(hid, 'cat-new')).set({ ...newCategory('cat-new', OWNER), replaced_by: null }));
    await assertSucceeds(
      db
        .doc(categoryPath(hid, SRC))
        .set({ replaced_by: null, name: 'Đổi tên', ...stamp('update', OWNER, { editedAt: ago(0) }) }, { merge: true }),
    );
  });

  it('a restore sets replaced_by back to null; one that keeps a receiver is refused', async () => {
    const hid = await household('category-restore', async (admin, id) => {
      await seedCategories(admin, id);
      await admin.doc(categoryPath(id, 'cat-took')).set({
        ...newCategory('cat-took', OWNER),
        created_at: ago(DAY),
        deleted_at: ago(DAY),
        replaced_by: RECV,
        ...stored('delete', OWNER, { serverAt: ago(DAY), editedAt: ago(DAY) }),
      });
    });
    const db = dbOf(OWNER);
    await assertFails(
      db.doc(categoryPath(hid, 'cat-took')).set({ deleted_at: null, ...stamp('restore', OWNER) }, { merge: true }),
    );
    await assertFails(
      db
        .doc(categoryPath(hid, 'cat-took'))
        .set({ deleted_at: null, replaced_by: RECV, ...stamp('restore', OWNER) }, { merge: true }),
    );
    await assertSucceeds(
      db
        .doc(categoryPath(hid, 'cat-took'))
        .set({ deleted_at: null, replaced_by: null, ...stamp('restore', OWNER) }, { merge: true }),
    );
  });

  it('a deleted category takes no update, and nobody but the owner deletes or restores', async () => {
    const hid = await household('category-roles', seedCategories);
    await assertFails(
      dbOf(OWNER).doc(categoryPath(hid, 'cat-gone')).set({ name: 'x', ...stamp('update', OWNER) }, { merge: true }),
    );
    for (const uid of [EDITOR, VIEWER, OUTSIDER]) {
      await assertFails(del(hid, SRC, null, uid));
      await assertFails(del(hid, SRC, RECV, uid));
      await assertFails(
        dbOf(uid)
          .doc(categoryPath(hid, 'cat-gone'))
          .set({ deleted_at: null, replaced_by: null, ...stamp('restore', uid) }, { merge: true }),
      );
    }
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

describe('recurring rules (Story 8.1)', () => {
  const rulePath = (hid: string, id = RULE): string => `households/${hid}/recurring_rules/${id}`;
  const editedAt = ago(10 * MINUTE);
  const seedRule =
    (extra: Record<string, unknown> = {}) =>
    async (admin: AdminDb, hid: string): Promise<void> => {
      await admin.doc(rulePath(hid)).set({
        ...newRecurringRule(RULE, OWNER),
        created_at: ago(DAY),
        ...stored('create', OWNER, { editedAt }),
        ...extra,
      });
    };
  /** The whole rule merged again, as the app sends an edit: no created_by or created_at. */
  const edit = (uid: string, changes: Record<string, unknown>, at = ago(0)): Record<string, unknown> => {
    const { created_by: _createdBy, created_at: _createdAt, ...content } = newRecurringRule(RULE, uid);
    return { ...content, ...changes, ...stamp('update', uid, { editedAt: at }) };
  };

  it('creates an expense, an income and a transfer', async () => {
    const hid = await household('rule-create');
    const db = dbOf(EDITOR);
    await assertSucceeds(db.doc(rulePath(hid, 'r-expense')).set(newRecurringRule('r-expense', EDITOR)));
    await assertSucceeds(db.doc(rulePath(hid, 'r-income')).set(newRecurringRule('r-income', EDITOR, 'income')));
    await assertSucceeds(db.doc(rulePath(hid, 'r-transfer')).set(newRecurringRule('r-transfer', EDITOR, 'transfer')));
  });

  it('create needs its own id, the caller as creator and a known kind', async () => {
    const hid = await household('rule-create-shape');
    const db = dbOf(OWNER);
    await assertFails(db.doc(rulePath(hid, 'r-x')).set(newRecurringRule('r-x', OWNER, 'expense', { id: 'other' })));
    await assertFails(db.doc(rulePath(hid, 'r-k')).set(newRecurringRule('r-k', OWNER, 'gift')));
    await assertFails(db.doc(rulePath(hid, 'r-c')).set(newRecurringRule('r-c', EDITOR)));
  });

  it('refuses a wrong shape', async () => {
    const hid = await household('rule-shape');
    const db = dbOf(OWNER);
    const create = (id: string, kind: string, extra: Record<string, unknown>): Promise<void> =>
      db.doc(rulePath(hid, id)).set(newRecurringRule(id, OWNER, kind, extra));
    await assertFails(create('s1', 'expense', { interval: 0 }));
    await assertFails(create('s2', 'expense', { interval: 1000 }));
    await assertFails(create('s3', 'expense', { interval: 1.5 }));
    await assertFails(create('s4', 'expense', { interval: '1' }));
    await assertFails(create('s5', 'expense', { amount: null }));
    await assertFails(create('s6', 'expense', { amount: 0 }));
    await assertFails(create('s7', 'transfer', { amount: -5 }));
    await assertFails(create('s8', 'transfer', { to_account_id: ACCOUNT_A }));
    await assertFails(create('s9', 'expense', { to_account_id: ACCOUNT_B }));
    await assertFails(create('s10', 'transfer', { category_id: ROLE_CATEGORY_ID }));
    await assertFails(create('s11', 'expense', { category_id: null }));
    await assertFails(create('s12', 'expense', { start_on: '2026-13-01' }));
    await assertFails(create('s13', 'expense', { start_on: '05/01/2026' }));
    await assertFails(create('s14', 'expense', { effective_from: 'today' }));
    await assertFails(create('s15', 'expense', { unit: 'decade' }));
    await assertFails(create('s16', 'expense', { show_mode: 'never' }));
    await assertFails(create('s17', 'expense', { version: 0 }));
    await assertFails(create('s18', 'expense', { currency: 'vnd' }));
    await assertSucceeds(create('s19', 'expense', { amount: -5000 }));
    await assertSucceeds(create('s20', 'expense', { unit: 'week', interval: 999, show_mode: 'from_period_start' }));
  });

  it('account fields hold real accounts only, never a pf: alias', async () => {
    const hid = await household('rule-refs');
    const db = dbOf(OWNER);
    const alias = `pf:${membershipIdOf(OWNER)}`;
    const create = (id: string, kind: string, extra: Record<string, unknown>): Promise<void> =>
      db.doc(rulePath(hid, id)).set(newRecurringRule(id, OWNER, kind, extra));
    await assertFails(create('r1', 'expense', { account_id: 'acc-missing' }));
    await assertFails(create('r2', 'expense', { account_id: alias }));
    await assertFails(create('r3', 'transfer', { to_account_id: 'acc-missing' }));
    await assertFails(create('r4', 'transfer', { to_account_id: alias }));
    await assertFails(create('r5', 'transfer', { account_id: alias }));
    await assertFails(create('r6', 'transfer', { to_account_id: null }));
    await assertSucceeds(create('r7', 'transfer', {}));
  });

  it('an update changing an account field is checked again', async () => {
    const hid = await household('rule-refs-update', seedRule());
    const db = dbOf(OWNER);
    await assertFails(db.doc(rulePath(hid)).set(edit(OWNER, { account_id: 'acc-missing' }), { merge: true }));
    await assertFails(db.doc(rulePath(hid)).set(edit(OWNER, { account_id: 'pf:x' }), { merge: true }));
    await assertFails(db.doc(rulePath(hid)).set(edit(OWNER, { to_account_id: ACCOUNT_A }), { merge: true }));
    await assertSucceeds(db.doc(rulePath(hid)).set(edit(OWNER, { account_id: ACCOUNT_B }), { merge: true }));
  });

  it('the kind never changes', async () => {
    const hid = await household('rule-kind', seedRule());
    const db = dbOf(OWNER);
    await assertFails(db.doc(rulePath(hid)).set(edit(OWNER, { kind: 'income' }), { merge: true }));
  });

  it('a schedule edit raises the version and never lowers it', async () => {
    const hid = await household('rule-version', seedRule({ version: 3 }));
    const db = dbOf(EDITOR);
    await assertFails(db.doc(rulePath(hid)).set(edit(EDITOR, { version: 2 }), { merge: true }));
    await assertSucceeds(
      db
        .doc(rulePath(hid))
        .set(edit(EDITOR, { version: 4, unit: 'week', interval: 2, effective_from: '2026-12-07' }), { merge: true }),
    );
  });

  it('an update needs a later edited_at', async () => {
    const hid = await household('rule-edited-at', seedRule());
    const db = dbOf(EDITOR);
    await assertFails(db.doc(rulePath(hid)).set(edit(EDITOR, { note: 'Cũ' }, editedAt), { merge: true }));
    await assertFails(db.doc(rulePath(hid)).set(edit(EDITOR, { note: 'Cũ hơn' }, ago(20 * MINUTE)), { merge: true }));
    await assertSucceeds(db.doc(rulePath(hid)).set(edit(EDITOR, { note: 'Học phí', amount: 2500000 }), { merge: true }));
  });

  it('soft delete succeeds; a deleted rule refuses an update; nobody deletes for real', async () => {
    const hid = await household('rule-delete', seedRule());
    const db = dbOf(EDITOR);
    await assertFails(db.doc(rulePath(hid)).delete());
    await assertSucceeds(
      db.doc(rulePath(hid)).set({ deleted_at: ago(0), ...stamp('delete', EDITOR) }, { merge: true }),
    );
    await assertFails(db.doc(rulePath(hid)).set(edit(EDITOR, { note: 'x' }, ago(-MINUTE)), { merge: true }));
    await assertFails(db.doc(rulePath(hid)).delete());
  });
});

describe('private zone recurring rules (Story 8.1)', () => {
  const me = membershipIdOf(EDITOR);
  const zoneIn = (hid: string, membershipId = me): string => `households/${hid}/private/${membershipId}`;
  const OTHER_FUND = 'fund-other';
  const zoneHousehold = (name: string, withRule = false): Promise<string> =>
    household(name, async (admin, id) => {
      await admin.doc(`${zoneIn(id)}/accounts/${FUND}`).set({ ...newAccount(FUND, EDITOR), ...stored('create', EDITOR) });
      const other = membershipIdOf(OTHER_MEMBER_UID);
      await admin
        .doc(`${zoneIn(id, other)}/accounts/${OTHER_FUND}`)
        .set({ ...newAccount(OTHER_FUND, OTHER_MEMBER_UID), ...stored('create', OTHER_MEMBER_UID) });
      if (withRule) {
        await admin.doc(`${zoneIn(id)}/recurring_rules/${RULE}`).set({
          ...newRecurringRule(RULE, EDITOR, 'expense', { account_id: FUND }),
          created_at: ago(DAY),
          ...stored('create', EDITOR, { editedAt: ago(10 * MINUTE) }),
        });
      }
    });

  it('account fields: a fund of the zone or a shared account, never a pf: alias or an unknown ID', async () => {
    const hid = await zoneHousehold('zone-rule-refs');
    const db = dbOf(EDITOR);
    const create = (id: string, kind: string, extra: Record<string, unknown>): Promise<void> =>
      db.doc(`${zoneIn(hid)}/recurring_rules/${id}`).set(newRecurringRule(id, EDITOR, kind, extra));
    await assertSucceeds(create('z1', 'expense', { account_id: FUND }));
    await assertSucceeds(create('z2', 'expense', { account_id: ACCOUNT_A }));
    await assertSucceeds(create('z3', 'transfer', { account_id: FUND, to_account_id: ACCOUNT_B }));
    await assertSucceeds(create('z4', 'transfer', { account_id: ACCOUNT_A, to_account_id: FUND }));
    await assertFails(create('z5', 'expense', { account_id: `pf:${me}` }));
    await assertFails(create('z6', 'transfer', { account_id: FUND, to_account_id: `pf:${me}` }));
    await assertFails(create('z7', 'expense', { account_id: 'acc-missing' }));
    await assertFails(create('z8', 'expense', { account_id: OTHER_FUND }));
    await assertFails(create('z9', 'expense', { account_id: FUND, to_account_id: ACCOUNT_B }));
    await assertFails(create('z10', 'expense', { account_id: FUND, interval: 0 }));
  });

  it('an update changing an account field is checked again', async () => {
    const hid = await zoneHousehold('zone-rule-update', true);
    const db = dbOf(EDITOR);
    const update = (changes: Record<string, unknown>): Promise<void> =>
      db.doc(`${zoneIn(hid)}/recurring_rules/${RULE}`).set({ ...changes, ...stamp('update', EDITOR) }, { merge: true });
    await assertFails(update({ account_id: 'acc-missing' }));
    await assertFails(update({ account_id: `pf:${me}` }));
    await assertFails(update({ account_id: OTHER_FUND }));
    await assertSucceeds(update({ account_id: ACCOUNT_B }));
  });

  it('kind never changes and version never goes down', async () => {
    const hid = await zoneHousehold('zone-rule-kind', true);
    const db = dbOf(EDITOR);
    const path = `${zoneIn(hid)}/recurring_rules/${RULE}`;
    await assertFails(db.doc(path).set({ kind: 'income', ...stamp('update', EDITOR) }, { merge: true }));
    await assertFails(db.doc(path).set({ version: 0, ...stamp('update', EDITOR) }, { merge: true }));
    await assertSucceeds(db.doc(path).set({ version: 2, interval: 2, ...stamp('update', EDITOR) }, { merge: true }));
  });

  it('moving a shared rule into the zone is one batch', async () => {
    const hid = await household('zone-rule-move', async (admin, id) => {
      await admin.doc(`${zoneIn(id)}/accounts/${FUND}`).set({ ...newAccount(FUND, EDITOR), ...stored('create', EDITOR) });
      await admin.doc(`households/${id}/recurring_rules/r-shared`).set({
        ...newRecurringRule('r-shared', EDITOR),
        created_at: ago(DAY),
        ...stored('create', EDITOR, { editedAt: ago(10 * MINUTE) }),
      });
    });
    const db = dbOf(EDITOR);
    const writeId = `w-zone-rule-move-${++writeCount}`;
    const editedAt = ago(0);
    const batch = db.batch();
    batch.set(
      db.doc(`households/${hid}/recurring_rules/r-shared`),
      { deleted_at: ago(0), ...stamp('delete', EDITOR, { writeId, editedAt }) },
      { merge: true },
    );
    batch.set(db.doc(`${zoneIn(hid)}/recurring_rules/r-moved`), {
      ...newRecurringRule('r-moved', EDITOR, 'expense', { account_id: FUND }),
      ...stamp('create', EDITOR, { writeId, editedAt }),
    });
    await assertSucceeds(batch.commit());
  });

  it('soft delete succeeds; a deleted rule refuses an update; nobody deletes for real', async () => {
    const hid = await zoneHousehold('zone-rule-delete', true);
    const db = dbOf(EDITOR);
    const path = `${zoneIn(hid)}/recurring_rules/${RULE}`;
    await assertFails(db.doc(path).delete());
    await assertSucceeds(db.doc(path).set({ deleted_at: ago(0), ...stamp('delete', EDITOR) }, { merge: true }));
    await assertFails(db.doc(path).set({ note: 'x', ...stamp('update', EDITOR) }, { merge: true }));
    await assertFails(db.doc(path).delete());
  });
});

/** Turns on `accepts_private_transfers` of the member [uid] (Story 6.3), as their app writes it. */
async function acceptPrivateTransfers(admin: AdminDb, hid: string, uid: string): Promise<void> {
  await admin.doc(`households/${hid}/members/${uid}`).set({ accepts_private_transfers: true }, { merge: true });
}

describe('recurring occurrences (Story 8.2)', () => {
  const OTHER = membershipIdOf(OTHER_MEMBER_UID);
  const ME = membershipIdOf(EDITOR);
  const sharedRule = (hid: string, id = RULE): string => `households/${hid}/recurring_rules/${id}`;
  const zoneRule = (hid: string, membershipId = ME, id = RULE): string =>
    `households/${hid}/private/${membershipId}/recurring_rules/${id}`;
  const sharedTx = (hid: string, id: string): string => `households/${hid}/transactions/${id}`;
  const zoneTx = (hid: string, id: string, membershipId = ME): string =>
    `households/${hid}/private/${membershipId}/transactions/${id}`;
  const ruleDoc = (uid: string, extra: Record<string, unknown> = {}): Record<string, unknown> => ({
    ...newRecurringRule(RULE, uid, 'expense', { effective_from: '2026-03-01', version: 2 }),
    created_at: ago(DAY),
    ...stored('create', uid, { editedAt: ago(10 * MINUTE) }),
    ...extra,
  });
  /** A household with the shared rule created by the owner (version 2, effective from 2026-03-01). */
  const withSharedRule = (name: string, extra: Record<string, unknown> = {}): Promise<string> =>
    household(name, async (admin, id) => {
      await admin.doc(sharedRule(id)).set(ruleDoc(OWNER, extra));
    });
  /** An occurrence of the rule generated by [uid] on [on]; the rule's creator is [creator]. */
  const occurrence = (
    id: string,
    uid: string,
    { creator = OWNER, on = '2026-03-05', extra = {} }: { creator?: string; on?: string; extra?: Record<string, unknown> } = {},
  ): Record<string, unknown> => ({
    ...expenseContent(id, creator),
    origin: 'recurring',
    rule_id: RULE,
    rule_version: 2,
    generated_by: uid,
    occurred_on: on,
    ...stamp('create', uid),
    ...extra,
  });

  it('creates an occurrence of a live rule: the rule creator is created_by, the caller generated_by', async () => {
    const hid = await withSharedRule('occ-create');
    await assertSucceeds(dbOf(EDITOR).doc(sharedTx(hid, 'o1')).set(occurrence('o1', EDITOR)));
    await assertSucceeds(dbOf(OWNER).doc(sharedTx(hid, 'o2')).set(occurrence('o2', OWNER, { on: '2026-04-05' })));
  });

  it('only people who record: not a viewer, not a locked editor, not an outsider', async () => {
    const hid = await withSharedRule('occ-roles');
    for (const uid of [ROLE_UIDS.viewer, ROLE_UIDS.locked_editor, ROLE_UIDS.outsider]) {
      await assertFails(dbOf(uid).doc(sharedTx(hid, 'o1')).set(occurrence('o1', uid)));
    }
  });

  it('created_by is the creator of the rule, not the caller', async () => {
    const hid = await withSharedRule('occ-created-by');
    const db = dbOf(EDITOR);
    await assertFails(db.doc(sharedTx(hid, 'o1')).set(occurrence('o1', EDITOR, { creator: EDITOR })));
    await assertFails(db.doc(sharedTx(hid, 'o2')).set(occurrence('o2', EDITOR, { creator: 'someone-else' })));
    await assertFails(db.doc(sharedTx(hid, 'o3')).set(occurrence('o3', EDITOR, { extra: { created_by: null } })));
  });

  it('generated_by is the caller', async () => {
    const hid = await withSharedRule('occ-generated-by');
    const db = dbOf(EDITOR);
    await assertFails(db.doc(sharedTx(hid, 'o1')).set(occurrence('o1', EDITOR, { extra: { generated_by: OWNER } })));
    await assertFails(db.doc(sharedTx(hid, 'o2')).set(occurrence('o2', EDITOR, { extra: { generated_by: null } })));
  });

  it('rule_version must be the rule version', async () => {
    const hid = await withSharedRule('occ-version');
    const db = dbOf(EDITOR);
    await assertFails(db.doc(sharedTx(hid, 'o1')).set(occurrence('o1', EDITOR, { extra: { rule_version: 1 } })));
    await assertFails(db.doc(sharedTx(hid, 'o2')).set(occurrence('o2', EDITOR, { extra: { rule_version: 3 } })));
    await assertFails(db.doc(sharedTx(hid, 'o3')).set(occurrence('o3', EDITOR, { extra: { rule_version: '2' } })));
    await assertFails(db.doc(sharedTx(hid, 'o4')).set(occurrence('o4', EDITOR, { extra: { rule_version: null } })));
  });

  it('occurred_on is not before effective_from', async () => {
    const hid = await withSharedRule('occ-effective');
    const db = dbOf(EDITOR);
    await assertFails(db.doc(sharedTx(hid, 'o1')).set(occurrence('o1', EDITOR, { on: '2026-02-28' })));
    await assertSucceeds(db.doc(sharedTx(hid, 'o2')).set(occurrence('o2', EDITOR, { on: '2026-03-01' })));
  });

  it('the rule must exist, be alive and be of the same kind', async () => {
    const hid = await withSharedRule('occ-rule-state');
    const db = dbOf(EDITOR);
    await assertFails(db.doc(sharedTx(hid, 'o1')).set(occurrence('o1', EDITOR, { extra: { rule_id: 'rule-missing' } })));
    await assertFails(db.doc(sharedTx(hid, 'o2')).set(occurrence('o2', EDITOR, { extra: { rule_id: null } })));
    await assertFails(db.doc(sharedTx(hid, 'o3')).set(occurrence('o3', EDITOR, { extra: { rule_id: 'a/b' } })));
    await assertFails(db.doc(sharedTx(hid, 'o4')).set({ ...occurrence('o4', EDITOR), kind: 'income' }));
    const deleted = await withSharedRule('occ-rule-deleted', { deleted_at: ago(DAY) });
    await assertFails(dbOf(EDITOR).doc(sharedTx(deleted, 'o5')).set(occurrence('o5', EDITOR)));
  });

  it('a second create of the same ID is refused: the occurrence already exists', async () => {
    const hid = await withSharedRule('occ-twice');
    await assertSucceeds(dbOf(EDITOR).doc(sharedTx(hid, 'o1')).set(occurrence('o1', EDITOR)));
    await assertFails(dbOf(OWNER).doc(sharedTx(hid, 'o1')).set(occurrence('o1', OWNER)));
  });

  it('a transaction that is not recurring has no rule fields', async () => {
    const hid = await withSharedRule('occ-normal');
    const db = dbOf(EDITOR);
    await assertSucceeds(db.doc(sharedTx(hid, 'n0')).set(newExpense('n0', EDITOR)));
    await assertFails(db.doc(sharedTx(hid, 'n1')).set({ ...newExpense('n1', EDITOR), rule_id: RULE }));
    await assertFails(db.doc(sharedTx(hid, 'n2')).set({ ...newExpense('n2', EDITOR), rule_version: 2 }));
    await assertFails(db.doc(sharedTx(hid, 'n3')).set({ ...newExpense('n3', EDITOR), generated_by: EDITOR }));
    await assertFails(db.doc(sharedTx(hid, 'n4')).set({ ...newExpense('n4', EDITOR), origin: 'copy', rule_id: RULE }));
    // A recurring transaction made by hand, with the caller as creator, is refused too.
    await assertFails(db.doc(sharedTx(hid, 'n5')).set({ ...newExpense('n5', EDITOR), origin: 'recurring' }));
  });

  it('an occurrence is edited and deleted by the transaction rules; the rule fields never change', async () => {
    const hid = await household('occ-edit', async (admin, id) => {
      await admin.doc(sharedRule(id)).set(ruleDoc(OWNER));
      await admin.doc(sharedTx(id, 'o1')).set({
        ...occurrence('o1', EDITOR),
        ...stored('create', EDITOR, { editedAt: ago(10 * MINUTE) }),
      });
    });
    const db = dbOf(OWNER);
    const path = sharedTx(hid, 'o1');
    const edit = (changes: Record<string, unknown>): Record<string, unknown> => {
      const { created_by: _by, created_at: _at, ...content } = occurrence('o1', OWNER);
      return { ...content, ...changes, ...stamp('update', OWNER) };
    };
    await assertFails(db.doc(path).set(edit({ rule_id: 'other' }), { merge: true }));
    await assertFails(db.doc(path).set(edit({ rule_version: 1 }), { merge: true }));
    await assertFails(db.doc(path).set(edit({ generated_by: OWNER }), { merge: true }));
    await assertFails(db.doc(path).set(edit({ rule_id: null, rule_version: null, generated_by: null }), { merge: true }));
    await assertSucceeds(db.doc(path).set(edit({ generated_by: EDITOR, note: 'paid' }), { merge: true }));
    await assertSucceeds(db.doc(path).set({ deleted_at: ago(0), ...stamp('delete', OWNER) }, { merge: true }));
  });

  it('a shared-book occurrence may come from a rule in the caller own private zone, not another one', async () => {
    const hid = await household('occ-zone-rule', async (admin, id) => {
      await admin.doc(zoneRule(id)).set(ruleDoc(EDITOR));
      await admin.doc(zoneRule(id, OTHER, 'rule-other')).set({ ...ruleDoc(OTHER_MEMBER_UID), id: 'rule-other' });
    });
    const db = dbOf(EDITOR);
    await assertSucceeds(db.doc(sharedTx(hid, 'o1')).set(occurrence('o1', EDITOR, { creator: EDITOR })));
    await assertFails(
      db.doc(sharedTx(hid, 'o2')).set(occurrence('o2', EDITOR, { creator: OTHER_MEMBER_UID, extra: { rule_id: 'rule-other' } })),
    );
  });

  it('a private zone occurrence: only the holder, from a rule of the zone or the shared book', async () => {
    const hid = await household('occ-zone-tx', async (admin, id) => {
      await admin.doc(zoneRule(id)).set(ruleDoc(EDITOR));
      await admin.doc(sharedRule(id, 'rule-shared')).set({ ...ruleDoc(OWNER), id: 'rule-shared' });
    });
    const db = dbOf(EDITOR);
    await assertSucceeds(db.doc(zoneTx(hid, 'z1')).set(occurrence('z1', EDITOR, { creator: EDITOR })));
    await assertSucceeds(
      db.doc(zoneTx(hid, 'z2')).set(occurrence('z2', EDITOR, { creator: OWNER, extra: { rule_id: 'rule-shared' } })),
    );
    await assertFails(db.doc(zoneTx(hid, 'z3')).set(occurrence('z3', EDITOR, { creator: OWNER })));
    await assertFails(db.doc(zoneTx(hid, 'z4')).set(occurrence('z4', EDITOR, { extra: { rule_id: 'rule-missing' } })));
    await assertFails(db.doc(zoneTx(hid, 'z5')).set(occurrence('z5', EDITOR, { creator: EDITOR, extra: { rule_version: 1 } })));
    await assertFails(db.doc(zoneTx(hid, 'z6')).set(occurrence('z6', EDITOR, { creator: EDITOR, on: '2026-02-01' })));
    await assertFails(db.doc(zoneTx(hid, 'z7')).set(occurrence('z7', EDITOR, { creator: EDITOR, extra: { generated_by: OWNER } })));
    await assertFails(dbOf(OWNER).doc(zoneTx(hid, 'z8')).set(occurrence('z8', OWNER, { creator: EDITOR })));
    await assertFails(db.doc(zoneTx(hid, 'z9')).set({ ...newExpense('z9', EDITOR), rule_id: RULE }));
    await assertFails(
      dbOf(ROLE_UIDS.viewer).doc(zoneTx(hid, 'z10')).set(occurrence('z10', ROLE_UIDS.viewer, { creator: EDITOR })),
    );
  });

  it('a skipped occurrence is created already deleted, with deleted_at equal to edited_at (Story 8.3)', async () => {
    const hid = await withSharedRule('occ-skip');
    const db = dbOf(EDITOR);
    const at = ago(0);
    const skipped = (id: string, extra: Record<string, unknown> = {}): Record<string, unknown> =>
      occurrence(id, EDITOR, { extra: { ...stamp('create', EDITOR, { editedAt: at }), deleted_at: at, ...extra } });
    await assertSucceeds(db.doc(sharedTx(hid, 's1')).set(skipped('s1')));
    // A deleted_at that is not the edit time is refused.
    await assertFails(db.doc(sharedTx(hid, 's2')).set(skipped('s2', { deleted_at: ago(DAY) })));
    // The stub is still an occurrence of a live rule, on a day from effective_from.
    await assertFails(db.doc(sharedTx(hid, 's3')).set(skipped('s3', { rule_version: 1 })));
    await assertFails(db.doc(sharedTx(hid, 's4')).set(skipped('s4', { occurred_on: '2026-02-01' })));
    // A viewer cannot skip.
    await assertFails(
      dbOf(ROLE_UIDS.viewer).doc(sharedTx(hid, 's5')).set(
        occurrence('s5', ROLE_UIDS.viewer, { extra: { ...stamp('create', ROLE_UIDS.viewer, { editedAt: at }), deleted_at: at } }),
      ),
    );
    // A transaction that is not recurring is never created deleted.
    await assertFails(
      db.doc(sharedTx(hid, 's6')).set({ ...newExpense('s6', EDITOR), ...stamp('create', EDITOR, { editedAt: at }), deleted_at: at }),
    );
  });

  it('a skipped occurrence may be created in the private zone too', async () => {
    const hid = await household('occ-skip-zone', async (admin, id) => {
      await admin.doc(zoneRule(id)).set(ruleDoc(EDITOR));
    });
    const at = ago(0);
    await assertSucceeds(
      dbOf(EDITOR)
        .doc(zoneTx(hid, 'z1'))
        .set(occurrence('z1', EDITOR, { creator: EDITOR, extra: { ...stamp('create', EDITOR, { editedAt: at }), deleted_at: at } })),
    );
  });

  it('a private zone occurrence of a deleted rule is refused', async () => {
    const hid = await household('occ-zone-deleted', async (admin, id) => {
      await admin.doc(zoneRule(id)).set(ruleDoc(EDITOR, { deleted_at: ago(DAY) }));
    });
    await assertFails(dbOf(EDITOR).doc(zoneTx(hid, 'z1')).set(occurrence('z1', EDITOR, { creator: EDITOR })));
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
    // Another member's fund takes transfers only while they accept them
    // (Story 6.3); the member who left accepted too.
    const hid = await household('refs-transfer', async (admin, id) => {
      await acceptPrivateTransfers(admin, id, OTHER_MEMBER_UID);
      await acceptPrivateTransfers(admin, id, ROLE_UIDS.left);
    });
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

  it('only the creator or the fund holder updates, deletes or restores a transfer with a pf: side', async () => {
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

describe('a transfer out of an account that became a private fund', () => {
  it('its creator no longer changes, deletes or restores it; the fund holder does', async () => {
    const path = (hid: string): string => `households/${hid}/transactions/pf`;
    const hid = await household('refs-became-private', async (admin, id) => {
      await admin.doc(path(id)).set({
        ...transferContent('pf', EDITOR, `pf:${membershipIdOf(OWNER)}`, ACCOUNT_A),
        ...stored('create', EDITOR),
      });
    });
    const editor = dbOf(EDITOR).doc(path(hid));
    await assertFails(editor.set({ note: 'x', ...stamp('update', EDITOR) }, { merge: true }));
    await assertFails(editor.set({ account_id: ACCOUNT_B, ...stamp('update', EDITOR) }, { merge: true }));
    await assertFails(editor.set({ deleted_at: ago(0), ...stamp('delete', EDITOR) }, { merge: true }));
    await assertSucceeds(dbOf(OWNER).doc(path(hid)).set({ note: 'x', ...stamp('update', OWNER) }, { merge: true }));
  });
});

describe('transfers into the private fund of another member (Story 6.3)', () => {
  const txPath = (hid: string, id: string): string => `households/${hid}/transactions/${id}`;
  // Lan (the editor) holds the fund; "Minh" (the other member) sends to it;
  // the household owner is neither.
  const LAN = EDITOR;
  const MINH = OTHER_MEMBER_UID;
  const LAN_ALIAS = `pf:${membershipIdOf(LAN)}`;
  const lanZone = (hid: string): string => `households/${hid}/private/${membershipIdOf(LAN)}`;
  const send = (db: RoleDb, hid: string, id: string, uid: string): Promise<void> =>
    db.doc(txPath(hid, id)).set({ ...transferContent(id, uid, ACCOUNT_A, LAN_ALIAS), ...stamp('create', uid) });

  it('takes a transfer to pf:{m} only while that member accepts private transfers', async () => {
    const refusing = await household('pf-in-refused');
    await assertFails(send(dbOf(MINH), refusing, 't1', MINH));
    const accepting = await household('pf-in-accepted', (admin, id) => acceptPrivateTransfers(admin, id, LAN));
    await assertSucceeds(send(dbOf(MINH), accepting, 't1', MINH));
    await assertSucceeds(send(dbOf(OWNER), accepting, 't2', OWNER));
    // A membership that is not active takes nothing, even accepting.
    const ended = await household('pf-in-ended', async (admin, id) => {
      await acceptPrivateTransfers(admin, id, LAN);
      await admin.doc(`households/${id}/memberships/${membershipIdOf(LAN)}`).set({ status: 'left' }, { merge: true });
    });
    await assertFails(send(dbOf(MINH), ended, 't1', MINH));
  });

  it('the fund holder updates, deletes and restores a transfer another member made into it; the owner may not', async () => {
    const hid = await household('pf-in-holder', async (admin, id) => {
      await acceptPrivateTransfers(admin, id, LAN);
      await admin.doc(txPath(id, TX)).set({ ...transferContent(TX, MINH, ACCOUNT_A, LAN_ALIAS), ...stored('create', MINH) });
    });
    const lan = dbOf(LAN);
    const owner = dbOf(OWNER);
    const path = txPath(hid, TX);
    await assertFails(owner.doc(path).set({ note: 'x', ...stamp('update', OWNER) }, { merge: true }));
    await assertFails(owner.doc(path).set({ deleted_at: ago(0), ...stamp('delete', OWNER) }, { merge: true }));
    // The holder keeps their side: moving it away is refused.
    await assertFails(lan.doc(path).set({ to_account_id: ACCOUNT_B, ...stamp('update', LAN) }, { merge: true }));
    await assertSucceeds(lan.doc(path).set({ note: 'Lan sửa', ...stamp('update', LAN) }, { merge: true }));
    await assertSucceeds(lan.doc(path).set({ deleted_at: ago(0), ...stamp('delete', LAN) }, { merge: true }));
    await assertFails(owner.doc(path).set({ deleted_at: null, ...stamp('restore', OWNER) }, { merge: true }));
    await assertSucceeds(lan.doc(path).set({ deleted_at: null, ...stamp('restore', LAN) }, { merge: true }));
    // The creator still may.
    await assertSucceeds(dbOf(MINH).doc(path).set({ note: 'Minh sửa', ...stamp('update', MINH) }, { merge: true }));
  });

  it("the holder of the destination never changes a transfer out of another member's fund; its creator may", async () => {
    const MINH_ALIAS = `pf:${membershipIdOf(MINH)}`;
    const hid = await household('pf-in-from-fund', async (admin, id) => {
      await acceptPrivateTransfers(admin, id, LAN);
      await admin.doc(txPath(id, TX)).set({ ...transferContent(TX, MINH, MINH_ALIAS, LAN_ALIAS), ...stored('create', MINH) });
      await admin
        .doc(txPath(id, 'gone'))
        .set({ ...transferContent('gone', MINH, MINH_ALIAS, LAN_ALIAS), ...stored('create', MINH), deleted_at: ago(0) });
    });
    const lan = dbOf(LAN);
    const path = txPath(hid, TX);
    await assertFails(lan.doc(path).set({ amount: 50000000, ...stamp('update', LAN) }, { merge: true }));
    await assertFails(lan.doc(path).set({ account_id: ACCOUNT_A, ...stamp('update', LAN) }, { merge: true }));
    await assertFails(lan.doc(path).set({ deleted_at: ago(0), ...stamp('delete', LAN) }, { merge: true }));
    await assertFails(lan.doc(txPath(hid, 'gone')).set({ deleted_at: null, ...stamp('restore', LAN) }, { merge: true }));
    const minh = dbOf(MINH);
    await assertSucceeds(minh.doc(path).set({ amount: 600000, ...stamp('update', MINH) }, { merge: true }));
    await assertSucceeds(minh.doc(path).set({ deleted_at: ago(0), ...stamp('delete', MINH) }, { merge: true }));
    await assertSucceeds(minh.doc(txPath(hid, 'gone')).set({ deleted_at: null, ...stamp('restore', MINH) }, { merge: true }));
  });

  it('a transfer into the fund moves a positive amount', async () => {
    const hid = await household('pf-in-positive', (admin, id) => acceptPrivateTransfers(admin, id, LAN));
    const create = (id: string, extra: Record<string, unknown>): Promise<void> =>
      dbOf(MINH)
        .doc(txPath(hid, id))
        .set({ ...transferContent(id, MINH, ACCOUNT_A, LAN_ALIAS), ...stamp('create', MINH), ...extra });
    await assertFails(create('t1', { amount: -500000 }));
    await assertFails(create('t2', { amount: 0 }));
    await assertFails(create('t3', { to_amount: -20, to_currency: 'USD', to_fx_to_main: '1' }));
    await assertSucceeds(create('t4', { to_amount: 20, to_currency: 'USD', to_fx_to_main: '1' }));
  });

  it('only the fund holder pins and repins the side; nobody else writes it', async () => {
    const hid = await household('pf-in-pin', async (admin, id) => {
      await acceptPrivateTransfers(admin, id, LAN);
      for (const fund of [FUND, 'fund-2']) {
        await admin.doc(`${lanZone(id)}/accounts/${fund}`).set({ ...newAccount(fund, LAN), ...stored('create', LAN) });
      }
      await admin.doc(txPath(id, TX)).set({ ...transferContent(TX, MINH, ACCOUNT_A, LAN_ALIAS), ...stored('create', MINH) });
    });
    const path = `${lanZone(hid)}/transfer_sides/${TX}`;
    const pin = (uid: string): Record<string, unknown> => ({
      id: TX,
      side: 'dest',
      fund_id: FUND,
      created_by: uid,
      created_at: ago(0),
      ...stamp('create', uid),
    });
    for (const uid of [OWNER, MINH]) await assertFails(dbOf(uid).doc(path).set(pin(uid)));
    await assertSucceeds(dbOf(LAN).doc(path).set(pin(LAN)));
    const repin = (uid: string): Promise<void> =>
      dbOf(uid)
        .doc(path)
        .set({ fund_id: 'fund-2', ...stamp('repin', uid, { editedAt: ago(-1000) }) }, { merge: true });
    for (const uid of [OWNER, MINH]) await assertFails(repin(uid));
    await assertSucceeds(repin(LAN));
  });
});

// Content checks added after the epic 3 review: the rules check the content
// of transactions, templates, categories and history entries, not only the
// write protocol. Each condition has a case taken and a case refused.
describe('content checks (epic 3 review)', () => {
  const txPath = (hid: string, id: string): string => `households/${hid}/transactions/${id}`;
  const zoneOf = (hid: string, uid: string): string => `households/${hid}/private/${membershipIdOf(uid)}`;
  /** A private fund of [uid], for transactions in that zone. */
  const seedFund =
    (uid: string) =>
    async (admin: AdminDb, hid: string): Promise<void> => {
      await admin.doc(`${zoneOf(hid, uid)}/accounts/${FUND}`).set({ ...newAccount(FUND, uid), ...stored('create', uid) });
    };

  describe('transactions', () => {
    it('amount is an int, never a double, in the shared book and a private zone', async () => {
      const hid = await household('content-amount', seedFund(OWNER));
      const db = dbOf(OWNER);
      const zone = zoneOf(hid, OWNER);
      await assertFails(db.doc(txPath(hid, 'a')).set({ ...newExpense('a', OWNER), amount: 1.5 }));
      await assertFails(db.doc(txPath(hid, 'b')).set({ ...newExpense('b', OWNER), amount: '50000' }));
      await assertFails(db.doc(`${zone}/transactions/c`).set({ ...newExpense('c', OWNER, FUND), amount: 1.5 }));
      await assertSucceeds(db.doc(txPath(hid, 'd')).set({ ...newExpense('d', OWNER), amount: -50000 }));
      await assertSucceeds(db.doc(`${zone}/transactions/e`).set(newExpense('e', OWNER, FUND)));
    });

    it('an update is checked too, in the shared book and a private zone', async () => {
      const hid = await household('content-update', async (admin, id) => {
        await seedExpense()(admin, id);
        await seedFund(OWNER)(admin, id);
        await admin
          .doc(`${zoneOf(id, OWNER)}/transactions/${TX}`)
          .set({ ...expenseContent(TX, OWNER, FUND), ...stored('create', OWNER) });
      });
      const db = dbOf(OWNER);
      for (const path of [txPath(hid, TX), `${zoneOf(hid, OWNER)}/transactions/${TX}`]) {
        await assertFails(db.doc(path).set({ amount: 2.5, ...stamp('update', OWNER) }, { merge: true }));
        await assertFails(db.doc(path).set({ currency: 'vnd', ...stamp('update', OWNER) }, { merge: true }));
        await assertFails(db.doc(path).set({ occurred_on: '2026-12-1', ...stamp('update', OWNER) }, { merge: true }));
        await assertFails(db.doc(path).set({ note: 'x'.repeat(1001), ...stamp('update', OWNER) }, { merge: true }));
        await assertFails(db.doc(path).set({ tags: Array(21).fill('t'), ...stamp('update', OWNER) }, { merge: true }));
        await assertSucceeds(db.doc(path).set({ amount: 3, tags: ['ăn'], ...stamp('update', OWNER) }, { merge: true }));
      }
    });

    it('currency is an ISO 4217 code', async () => {
      const hid = await household('content-currency');
      const db = dbOf(OWNER);
      await assertFails(db.doc(txPath(hid, 'a')).set({ ...newExpense('a', OWNER), currency: 'vnd' }));
      await assertFails(db.doc(txPath(hid, 'b')).set({ ...newExpense('b', OWNER), currency: 'VNDX' }));
      await assertFails(db.doc(txPath(hid, 'c')).set({ ...newExpense('c', OWNER), currency: null }));
      await assertSucceeds(db.doc(txPath(hid, 'd')).set({ ...newExpense('d', OWNER), currency: 'USD' }));
    });

    it('occurred_on is a YYYY-MM-DD day', async () => {
      const hid = await household('content-day');
      const db = dbOf(OWNER);
      await assertFails(db.doc(txPath(hid, 'a')).set({ ...newExpense('a', OWNER), occurred_on: '2026-11-3' }));
      await assertFails(db.doc(txPath(hid, 'b')).set({ ...newExpense('b', OWNER), occurred_on: '30/11/2026' }));
      await assertFails(db.doc(txPath(hid, 'c')).set({ ...newExpense('c', OWNER), occurred_on: ago(0) }));
      const { occurred_on: _day, ...noDay } = newExpense('d', OWNER);
      await assertFails(db.doc(txPath(hid, 'd')).set(noDay));
      await assertSucceeds(db.doc(txPath(hid, 'e')).set({ ...newExpense('e', OWNER), occurred_on: '2026-12-01' }));
    });

    it('note is a string of at most 1000 characters', async () => {
      const hid = await household('content-note');
      const db = dbOf(OWNER);
      await assertFails(db.doc(txPath(hid, 'a')).set({ ...newExpense('a', OWNER), note: 'x'.repeat(1001) }));
      await assertFails(db.doc(txPath(hid, 'b')).set({ ...newExpense('b', OWNER), note: 5 }));
      await assertSucceeds(db.doc(txPath(hid, 'c')).set({ ...newExpense('c', OWNER), note: 'x'.repeat(1000) }));
    });

    it('tags is a list of at most 20 items', async () => {
      const hid = await household('content-tags');
      const db = dbOf(OWNER);
      await assertFails(db.doc(txPath(hid, 'a')).set({ ...newExpense('a', OWNER), tags: Array(21).fill('t') }));
      await assertFails(db.doc(txPath(hid, 'b')).set({ ...newExpense('b', OWNER), tags: 'ăn' }));
      await assertSucceeds(db.doc(txPath(hid, 'c')).set({ ...newExpense('c', OWNER), tags: Array(20).fill('t') }));
    });

    it('a transfer to another currency has an int to_amount and an ISO 4217 to_currency', async () => {
      const hid = await household('content-to-amount');
      const db = dbOf(OWNER);
      const transfer = (id: string, extra: Record<string, unknown>): Promise<void> =>
        db.doc(txPath(hid, id)).set({
          ...transferContent(id, OWNER, ACCOUNT_A, ACCOUNT_B),
          to_fx_to_main: '25000',
          ...stamp('create', OWNER),
          ...extra,
        });
      await assertFails(transfer('a', { to_amount: 2.5, to_currency: 'USD' }));
      await assertFails(transfer('b', { to_amount: 200, to_currency: 'usd' }));
      await assertSucceeds(transfer('c', { to_amount: 200, to_currency: 'USD' }));
    });
  });

  describe('templates', () => {
    const templatePath = (hid: string, id: string): string => `households/${hid}/templates/${id}`;

    it('amount is an int and currency an ISO 4217 code, both set or both null', async () => {
      const hid = await household('content-template');
      const db = dbOf(EDITOR);
      const create = (id: string, extra: Record<string, unknown>): Promise<void> =>
        db.doc(templatePath(hid, id)).set(newTemplate(id, EDITOR, 'expense', extra));
      await assertFails(create('a', { amount: 1.5 }));
      await assertFails(create('b', { currency: 'vn' }));
      await assertFails(create('c', { currency: null }));
      await assertFails(create('d', { amount: null }));
      await assertSucceeds(create('e', { amount: null, currency: null }));
      await assertSucceeds(create('f', { amount: -45000, currency: 'EUR' }));
    });

    it('note and tags have the transaction limits', async () => {
      const hid = await household('content-template-note');
      const db = dbOf(EDITOR);
      const create = (id: string, extra: Record<string, unknown>): Promise<void> =>
        db.doc(templatePath(hid, id)).set(newTemplate(id, EDITOR, 'expense', extra));
      await assertFails(create('a', { note: 'x'.repeat(1001) }));
      await assertFails(create('b', { tags: Array(21).fill('t') }));
      await assertSucceeds(create('c', { note: 'x'.repeat(1000), tags: Array(20).fill('t') }));
    });

    it('an update is checked too', async () => {
      const hid = await household('content-template-update', async (admin, id) => {
        await admin
          .doc(templatePath(id, TEMPLATE))
          .set({ ...newTemplate(TEMPLATE, OWNER), created_at: ago(DAY), ...stored('create', OWNER) });
      });
      const db = dbOf(EDITOR);
      const path = templatePath(hid, TEMPLATE);
      await assertFails(db.doc(path).set({ amount: 2.5, ...stamp('update', EDITOR) }, { merge: true }));
      await assertFails(db.doc(path).set({ currency: null, ...stamp('update', EDITOR) }, { merge: true }));
      await assertSucceeds(db.doc(path).set({ amount: 60000, ...stamp('update', EDITOR) }, { merge: true }));
    });
  });

  describe('category parent', () => {
    const categoryPath = (hid: string, id: string): string => `households/${hid}/categories/${id}`;
    const seeded = (id: string, extra: Record<string, unknown> = {}): Record<string, unknown> => ({
      ...newCategory(id, OWNER),
      created_at: ago(DAY),
      ...stored('create', OWNER),
      ...extra,
    });
    const seedParents = async (admin: AdminDb, hid: string): Promise<void> => {
      await admin.doc(categoryPath(hid, 'top')).set(seeded('top'));
      await admin.doc(categoryPath(hid, 'top-income')).set(seeded('top-income', { kind: 'income' }));
      await admin
        .doc(categoryPath(hid, 'gone'))
        .set(seeded('gone', { deleted_at: ago(MINUTE), ...stored('delete', OWNER, { serverAt: ago(MINUTE) }) }));
      await admin.doc(categoryPath(hid, 'sub')).set(seeded('sub', { parent_id: 'top' }));
      await admin.doc(categoryPath(hid, 'orphan')).set(seeded('orphan', { parent_id: 'gone' }));
    };
    const withParent = (id: string, parentId: unknown): Record<string, unknown> => ({
      ...newCategory(id, OWNER),
      parent_id: parentId,
    });

    it('a new category names a live top-level category of the same kind as parent', async () => {
      const hid = await household('content-parent', seedParents);
      const db = dbOf(OWNER);
      await assertFails(db.doc(categoryPath(hid, 'c1')).set(withParent('c1', 'missing')));
      await assertFails(db.doc(categoryPath(hid, 'c2')).set(withParent('c2', 'gone')));
      await assertFails(db.doc(categoryPath(hid, 'c3')).set(withParent('c3', 'top-income')));
      await assertFails(db.doc(categoryPath(hid, 'c4')).set(withParent('c4', 'sub')));
      await assertFails(db.doc(categoryPath(hid, 'c5')).set(withParent('c5', 'c5')));
      await assertFails(db.doc(categoryPath(hid, 'c6')).set(withParent('c6', 'a/b')));
      await assertSucceeds(db.doc(categoryPath(hid, 'c7')).set(withParent('c7', 'top')));
      await assertSucceeds(db.doc(categoryPath(hid, 'c8')).set(withParent('c8', null)));
    });

    it('a parent created in the same batch counts', async () => {
      const hid = await household('content-parent-batch');
      const db = dbOf(OWNER);
      const batch = db.batch();
      batch.set(db.doc(categoryPath(hid, 'p-new')), newCategory('p-new', OWNER));
      batch.set(db.doc(categoryPath(hid, 'c-new')), withParent('c-new', 'p-new'));
      await assertSucceeds(batch.commit());
    });

    it('an update is checked when it changes the parent, not otherwise', async () => {
      const hid = await household('content-parent-update', seedParents);
      const db = dbOf(OWNER);
      const update = (id: string, changes: Record<string, unknown>): Promise<void> =>
        db.doc(categoryPath(hid, id)).set({ ...changes, ...stamp('update', OWNER) }, { merge: true });
      await assertFails(update('top-income', { parent_id: 'top' }));
      await assertFails(update('sub', { parent_id: 'gone' }));
      await assertFails(update('top', { parent_id: 'top' }));
      await assertSucceeds(update('sub', { parent_id: null }));
      // `orphan` keeps a parent deleted since: its other changes are taken.
      await assertSucceeds(update('orphan', { name: 'Khác' }));
      await assertSucceeds(update('orphan', { parent_id: 'top' }));
    });
  });

  describe('history entries', () => {
    const seedBoth = async (admin: AdminDb, hid: string): Promise<void> => {
      await seedExpense()(admin, hid);
      await seedFund(OWNER)(admin, hid);
      await admin
        .doc(`${zoneOf(hid, OWNER)}/transactions/${TX}`)
        .set({ ...expenseContent(TX, OWNER, FUND), ...stored('create', OWNER) });
    };

    it('is taken with its transaction in the same batch, in the shared book and a private zone', async () => {
      const hid = await household('history-link', seedBoth);
      const db = dbOf(OWNER);
      const zone = zoneOf(hid, OWNER);
      await assertSucceeds(writeWithHistory(db, txPath(hid, TX), `households/${hid}/history/h-1`, OWNER));
      await assertSucceeds(writeWithHistory(db, `${zone}/transactions/${TX}`, `${zone}/history/h-1`, OWNER));
    });

    it('is refused alone, even for a transaction that exists', async () => {
      const hid = await household('history-alone', seedBoth);
      const db = dbOf(OWNER);
      const zone = zoneOf(hid, OWNER);
      await assertFails(db.doc(`households/${hid}/history/h-1`).set(newHistory('h-1', OWNER)));
      await assertFails(db.doc(`${zone}/history/h-1`).set(newHistory('h-1', OWNER)));
      // The stored stamp of the transaction is not enough: its write_op is `create`.
      await assertFails(
        db.doc(`households/${hid}/history/h-2`).set({
          ...newHistory('h-2', OWNER),
          ...stamp('update', OWNER, { writeId: 'w-stored', editedAt: ago(10 * MINUTE) }),
        }),
      );
      await assertFails(
        db.doc(`households/${hid}/history/h-3`).set({ ...newHistory('h-3', OWNER), transaction_id: 'missing' }),
      );
    });

    it('needs the same write_id, edited_at and write_op as its transaction', async () => {
      const hid = await household('history-stamp', seedExpense());
      const db = dbOf(OWNER);
      const entry = `households/${hid}/history/h-1`;
      await assertFails(writeWithHistory(db, txPath(hid, TX), entry, OWNER, { entry: { write_id: 'w-other' } }));
      await assertFails(writeWithHistory(db, txPath(hid, TX), entry, OWNER, { entry: { edited_at: ago(MINUTE) } }));
      await assertFails(writeWithHistory(db, txPath(hid, TX), entry, OWNER, { entry: { write_op: 'restore' } }));
      await assertSucceeds(writeWithHistory(db, txPath(hid, TX), entry, OWNER));
    });

    it('needs its transaction written in the same request, not a copy of a stored stamp', async () => {
      const hid = await household('history-copied-stamp', seedExpense());
      const db = dbOf(OWNER);
      const known = stamp('update', OWNER, { writeId: 'w-known', editedAt: ago(0) });
      // The transaction is updated alone; its stamp is now readable by every member.
      await assertSucceeds(db.doc(txPath(hid, TX)).set({ note: 'Sửa', ...known }, { merge: true }));
      await assertFails(
        db.doc(`households/${hid}/history/h-copy`).set({
          ...newHistory('h-copy', OWNER, TX),
          created_at: ago(0),
          ...known,
        }),
      );
    });

    it('may not record an edit time in the future', async () => {
      const hid = await household('history-future', seedExpense());
      const db = dbOf(OWNER);
      const entry = `households/${hid}/history/h-1`;
      await assertFails(writeWithHistory(db, txPath(hid, TX), entry, OWNER, { entry: { created_at: ago(-2 * 60 * MINUTE) } }));
      await assertSucceeds(writeWithHistory(db, txPath(hid, TX), entry, OWNER, { entry: { created_at: ago(-MINUTE) } }));
    });

    it('names a transaction of its own zone', async () => {
      const hid = await household('history-zone', seedBoth);
      const db = dbOf(OWNER);
      const zone = zoneOf(hid, OWNER);
      // A shared-book transaction written with an entry in the private zone, and the other way round.
      await assertFails(writeWithHistory(db, txPath(hid, TX), `${zone}/history/h-1`, OWNER));
      await assertFails(writeWithHistory(db, `${zone}/transactions/${TX}`, `households/${hid}/history/h-1`, OWNER));
      await assertFails(
        writeWithHistory(db, txPath(hid, TX), `households/${hid}/history/h-2`, OWNER, {
          entry: { transaction_id: `${TX}/x` },
        }),
      );
    });

    it('a rejected version needs its transaction in the same zone and records an update', async () => {
      const hid = await household('history-rejected', seedExpense());
      const db = dbOf(OWNER);
      const rejected = (id: string, extra: Record<string, unknown> = {}): Record<string, unknown> => ({
        ...newHistory(id, OWNER),
        created_at: ago(MINUTE),
        rejected_version: true,
        ...stamp('update', OWNER),
        ...extra,
      });
      await assertFails(db.doc(`households/${hid}/history/r-1`).set(rejected('r-1', { transaction_id: 'missing' })));
      await assertFails(db.doc(`${zoneOf(hid, OWNER)}/history/r-2`).set(rejected('r-2')));
      await assertFails(db.doc(`households/${hid}/history/r-3`).set(rejected('r-3', stamp('delete', OWNER))));
      await assertFails(db.doc(`households/${hid}/history/r-4`).set(rejected('r-4', { rejected_version: 'yes' })));
      await assertSucceeds(db.doc(`households/${hid}/history/r-5`).set(rejected('r-5')));
    });
  });
});

// Epic 3 retro (A5d, B1, B2): `origin` and `fee_of`, a fee written again
// over its stored document, and the history entries of a fee added by an
// edit of its transfer.
describe('origin and fee (epic 3 retro)', () => {
  const txPath = (hid: string, id: string): string => `households/${hid}/transactions/${id}`;
  const zoneOf = (hid: string, uid: string): string => `households/${hid}/private/${membershipIdOf(uid)}`;
  const TRANSFER = 'tx-transfer';
  const FEE = 'tx-transfer-fee';

  /** The content of the fee [FEE] of [transferId], created by [uid]. */
  const feeContent = (uid: string, transferId = TRANSFER, account = ACCOUNT_A): Record<string, unknown> => ({
    ...expenseContent(FEE, uid, account),
    amount: 3300,
    origin: 'fee',
    fee_of: transferId,
  });

  /** Seeds transfer [TRANSFER] (A → B). */
  const seedTransfer = async (admin: AdminDb, hid: string): Promise<void> => {
    await admin.doc(txPath(hid, TRANSFER)).set({
      ...transferContent(TRANSFER, OWNER, ACCOUNT_A, ACCOUNT_B),
      ...stored('create', OWNER),
    });
  };

  /** Seeds [TRANSFER] and its fee [FEE], the fee deleted when [feeDeleted]. */
  const seedTransferAndFee =
    (feeDeleted = false) =>
    async (admin: AdminDb, hid: string): Promise<void> => {
      await seedTransfer(admin, hid);
      await admin.doc(txPath(hid, FEE)).set({
        ...feeContent(OWNER),
        ...stored(feeDeleted ? 'delete' : 'create', OWNER),
        deleted_at: feeDeleted ? ago(10 * MINUTE) : null,
      });
    };

  /**
   * Edits [TRANSFER] and creates its fee [FEE] in one batch, as an edit
   * adding a fee does, with the fee's create history entry.
   */
  function addFee(
    db: RoleDb,
    hid: string,
    uid: string,
    { editedAt = ago(0), fee = {} }: { editedAt?: Timestamp; fee?: Record<string, unknown> } = {},
  ): Promise<void> {
    const writeId = `w-add-fee-${++writeCount}`;
    const protocol = stamp('create', uid, { writeId, editedAt });
    const batch = db.batch();
    batch.set(
      db.doc(txPath(hid, TRANSFER)),
      { note: 'Thêm phí', ...stamp('update', uid, { writeId, editedAt }) },
      { merge: true },
    );
    batch.set(db.doc(txPath(hid, FEE)), { ...feeContent(uid), created_at: editedAt, ...fee, ...protocol });
    const entryId = `h-fee-${writeCount}`;
    batch.set(db.doc(`households/${hid}/history/${entryId}`), {
      id: entryId,
      transaction_id: FEE,
      before: null,
      after: feeContent(uid),
      created_by: uid,
      created_at: editedAt,
      ...protocol,
    });
    return batch.commit();
  }

  it('origin is a known value and never changes; fee_of never changes', async () => {
    const hid = await household('origin-values', seedTransferAndFee());
    const db = dbOf(OWNER);
    await assertFails(db.doc(txPath(hid, 'a')).set({ ...newExpense('a', OWNER), origin: 'gift' }));
    await assertSucceeds(db.doc(txPath(hid, 'b')).set({ ...newExpense('b', OWNER), origin: 'copy' }));
    await assertFails(db.doc(txPath(hid, 'b')).set({ origin: 'import', ...stamp('update', OWNER) }, { merge: true }));
    await assertFails(db.doc(txPath(hid, FEE)).set({ fee_of: 'b', ...stamp('update', OWNER) }, { merge: true }));
    await assertFails(
      db.doc(txPath(hid, FEE)).set({ origin: 'normal', fee_of: null, ...stamp('update', OWNER) }, { merge: true }),
    );
    await assertSucceeds(db.doc(txPath(hid, FEE)).set({ amount: 5500, ...stamp('update', OWNER) }, { merge: true }));
  });

  it('origin ai (a confirmed AI proposal) is accepted in the shared book and in a private zone', async () => {
    const hid = await household('origin-ai', async (admin, id) => {
      const zone = zoneOf(id, OWNER);
      await admin.doc(`${zone}/accounts/${FUND}`).set({ ...newAccount(FUND, OWNER), ...stored('create', OWNER) });
      await admin.doc(zone).set({ ...storedZoneDocument(membershipIdOf(OWNER), OWNER, FUND) });
    });
    const db = dbOf(OWNER);
    const aiExpense = (id: string, account = ACCOUNT_A): Record<string, unknown> => ({
      ...newExpense(id, OWNER, account),
      origin: 'ai',
      proposal_id: 'proposal-1',
    });
    await assertSucceeds(db.doc(txPath(hid, 'ai-shared')).set(aiExpense('ai-shared')));
    await assertSucceeds(db.doc(`${zoneOf(hid, OWNER)}/transactions/ai-private`).set(aiExpense('ai-private', FUND)));
    await assertFails(db.doc(txPath(hid, 'ai-bad')).set({ ...aiExpense('ai-bad'), origin: 'robot' }));
    await assertFails(db.doc(txPath(hid, 'ai-shared')).set({ origin: 'normal', ...stamp('update', OWNER) }, { merge: true }));
  });

  it('only a fee has fee_of, and a fee has one', async () => {
    const hid = await household('fee-shape', seedTransfer);
    const db = dbOf(OWNER);
    await assertFails(db.doc(txPath(hid, 'a')).set({ ...newExpense('a', OWNER), fee_of: TRANSFER }));
    await assertFails(db.doc(txPath(hid, 'b')).set({ ...newExpense('b', OWNER), origin: 'fee' }));
    await assertFails(
      db.doc(txPath(hid, 'c')).set({
        ...transferContent('c', OWNER, ACCOUNT_A, ACCOUNT_B),
        origin: 'fee',
        fee_of: TRANSFER,
        ...stamp('create', OWNER),
      }),
    );
    await assertSucceeds(db.doc(txPath(hid, 'd')).set({ ...newExpense('d', OWNER), origin: 'fee', fee_of: TRANSFER }));
  });

  it('a live fee belongs to a live transfer, written in the same batch or before', async () => {
    const hid = await household('fee-of-transfer', async (admin, id) => {
      await seedTransfer(admin, id);
      await admin.doc(txPath(id, 'gone')).set({
        ...transferContent('gone', OWNER, ACCOUNT_A, ACCOUNT_B),
        ...stored('delete', OWNER),
        deleted_at: ago(10 * MINUTE),
      });
      await admin.doc(txPath(id, 'spent')).set({ ...expenseContent('spent', OWNER), ...stored('create', OWNER) });
    });
    const db = dbOf(EDITOR);
    const feeOf = (id: string, transferId: string): Record<string, unknown> => ({
      ...newExpense(id, EDITOR),
      origin: 'fee',
      fee_of: transferId,
    });
    await assertFails(db.doc(txPath(hid, 'f1')).set(feeOf('f1', 'missing')));
    await assertFails(db.doc(txPath(hid, 'f2')).set(feeOf('f2', 'gone')));
    await assertFails(db.doc(txPath(hid, 'f3')).set(feeOf('f3', 'spent')));
    await assertSucceeds(db.doc(txPath(hid, 'f4')).set(feeOf('f4', TRANSFER)));
  });

  it('a fee in a private zone may belong to a transfer of the shared book', async () => {
    const hid = await household('fee-private', async (admin, id) => {
      await seedTransfer(admin, id);
      await admin
        .doc(`${zoneOf(id, OWNER)}/accounts/${FUND}`)
        .set({ ...newAccount(FUND, OWNER), ...stored('create', OWNER) });
    });
    const db = dbOf(OWNER);
    const zone = zoneOf(hid, OWNER);
    await assertSucceeds(
      db.doc(`${zone}/transactions/f1`).set({ ...newExpense('f1', OWNER, FUND), origin: 'fee', fee_of: TRANSFER }),
    );
    await assertFails(
      db.doc(`${zone}/transactions/f2`).set({ ...newExpense('f2', OWNER, FUND), origin: 'fee', fee_of: 'missing' }),
    );
  });

  it('a balance adjustment is created in the shared book by the owner only; an editor may still edit one', async () => {
    const hid = await household('origin-adjustment', seedExpense(OWNER, { origin: 'adjustment' }));
    const adjustment = (id: string, uid: string): Record<string, unknown> => ({
      ...newExpense(id, uid),
      origin: 'adjustment',
    });
    await assertFails(dbOf(EDITOR).doc(txPath(hid, 'a')).set(adjustment('a', EDITOR)));
    await assertSucceeds(dbOf(OWNER).doc(txPath(hid, 'b')).set(adjustment('b', OWNER)));
    await assertSucceeds(
      dbOf(EDITOR).doc(txPath(hid, TX)).set({ note: 'Sửa', ...stamp('update', EDITOR) }, { merge: true }),
    );
  });

  it('the holder of a private zone, an editor too, adjusts a fund of it (Story 6.2)', async () => {
    const hid = await household('origin-adjustment-zone', async (admin, id) => {
      await admin
        .doc(`${zoneOf(id, EDITOR)}/accounts/${FUND}`)
        .set({ ...newAccount(FUND, EDITOR), ...stored('create', EDITOR) });
    });
    await assertSucceeds(
      dbOf(EDITOR)
        .doc(`${zoneOf(hid, EDITOR)}/transactions/adj`)
        .set({ ...newExpense('adj', EDITOR, FUND), kind: 'income', origin: 'adjustment' }),
    );
    await assertFails(
      dbOf(EDITOR).doc(txPath(hid, 'adj-shared')).set({ ...newExpense('adj-shared', EDITOR), origin: 'adjustment' }),
    );
  });

  it('an edit adding a fee writes the fee and its create entry in one batch', async () => {
    const hid = await household('fee-add', seedTransfer);
    await assertSucceeds(addFee(dbOf(EDITOR), hid, EDITOR));
  });

  it('a fee removed by an earlier edit is added back by a create over it', async () => {
    const hid = await household('fee-again', seedTransferAndFee(true));
    await assertSucceeds(addFee(dbOf(EDITOR), hid, EDITOR, { fee: { amount: 4400 } }));
  });

  it('a fee another device added: a later create replaces it, an older one is refused', async () => {
    const hid = await household('fee-twice', seedTransferAndFee());
    // The stored fee and transfer were edited 10 minutes ago.
    await assertFails(addFee(dbOf(EDITOR), hid, EDITOR, { editedAt: ago(20 * MINUTE) }));
    await assertSucceeds(addFee(dbOf(EDITOR), hid, EDITOR));
  });

  it('a create over a stored document is taken only for a fee of the same transfer', async () => {
    const hid = await household('fee-recreate-only', async (admin, id) => {
      await seedTransferAndFee(true)(admin, id);
      await seedExpense()(admin, id);
    });
    const db = dbOf(OWNER);
    await assertFails(db.doc(txPath(hid, TX)).set(newExpense(TX, OWNER)));
    await assertFails(db.doc(txPath(hid, FEE)).set({ ...feeContent(OWNER, 'other'), ...stamp('create', OWNER) }));
    await assertFails(
      db.doc(txPath(hid, FEE)).set({ ...feeContent(OWNER), deleted_at: ago(0), ...stamp('create', OWNER) }),
    );
    await assertSucceeds(
      db.doc(txPath(hid, FEE)).set({ ...feeContent(OWNER), created_at: ago(0), ...stamp('create', OWNER) }),
    );
  });

  it('the rejected version of a fee its losing batch created is tied to the transfer', async () => {
    const hid = await household('fee-rejected', seedTransfer);
    const db = dbOf(OWNER);
    const rejected = (id: string, after: Record<string, unknown>): Record<string, unknown> => ({
      id,
      transaction_id: FEE,
      before: null,
      after,
      created_by: OWNER,
      created_at: ago(MINUTE),
      rejected_version: true,
      ...stamp('update', OWNER),
    });
    const entry = (id: string): string => `households/${hid}/history/${id}`;
    await assertFails(db.doc(entry('r-1')).set(rejected('r-1', feeContent(OWNER, 'missing'))));
    await assertFails(db.doc(entry('r-2')).set(rejected('r-2', { ...feeContent(OWNER), origin: 'normal' })));
    await assertFails(db.doc(entry('r-3')).set(rejected('r-3', { ...feeContent(OWNER), id: 'other' })));
    await assertFails(db.doc(entry('r-4')).set({ ...rejected('r-4', feeContent(OWNER)), rejected_version: false }));
    await assertSucceeds(db.doc(entry('r-5')).set(rejected('r-5', feeContent(OWNER))));
  });
});

describe('installment plans (Story 7.3)', () => {
  const PLAN = 'plan-1';
  const CARD = 'acc-a';

  /** A new installment plan of expense [tx] on [card], as the app creates it. */
  const newPlan = (id: string, uid: string, extra: Record<string, unknown> = {}): Record<string, unknown> => ({
    id,
    transaction_id: TX,
    card_account_id: CARD,
    n: 6,
    start_cycle: '2027-03-20',
    part_amount: 2000000,
    currency: 'VND',
    deleted_at: null,
    created_by: uid,
    created_at: ago(0),
    ...stamp('create', uid),
    ...extra,
  });

  const seedPlan = async (admin: AdminDb, hid: string): Promise<void> => {
    await seedExpense(OWNER)(admin, hid);
    await admin.doc(`households/${hid}/installment_plans/${PLAN}`).set({
      ...newPlan(PLAN, OWNER),
      created_at: ago(DAY),
      ...stored('create', OWNER),
    });
  };

  const planPath = (hid: string, id = PLAN): string => `households/${hid}/installment_plans/${id}`;

  /** Writes an expense and its plan in one batch as [uid] and commits. */
  const batchOf = (hid: string, uid: string, plan: Record<string, unknown>) => {
    const db = dbOf(uid);
    const batch = db.batch();
    batch.set(db.doc(`households/${hid}/transactions/${TX}`), newExpense(TX, uid));
    batch.set(db.doc(planPath(hid, 'plan-new')), plan);
    return batch.commit();
  };

  it('the owner and an editor create a plan with its expense in one batch', async () => {
    const hidOwner = await household('plan-create-owner');
    await assertSucceeds(batchOf(hidOwner, OWNER, newPlan('plan-new', OWNER)));
    const hidEditor = await household('plan-create-editor');
    await assertSucceeds(batchOf(hidEditor, EDITOR, newPlan('plan-new', EDITOR)));
  });

  it('a plan for an expense stored earlier is created on its own', async () => {
    const hid = await household('plan-create-stored', seedExpense(OWNER));
    await assertSucceeds(dbOf(OWNER).doc(planPath(hid, 'plan-new')).set(newPlan('plan-new', OWNER)));
  });

  it('a viewer and a locked editor cannot create one', async () => {
    const hid = await household('plan-create-roles', seedExpense(OWNER));
    await assertFails(
      dbOf(ROLE_UIDS.viewer).doc(planPath(hid, 'plan-new')).set(newPlan('plan-new', ROLE_UIDS.viewer)),
    );
    await assertFails(
      dbOf(ROLE_UIDS.locked_editor)
        .doc(planPath(hid, 'plan-new'))
        .set(newPlan('plan-new', ROLE_UIDS.locked_editor)),
    );
  });

  it('refuses a plan whose expense does not exist, or whose card does not', async () => {
    const hid = await household('plan-create-refs');
    const db = dbOf(OWNER);
    await assertFails(db.doc(planPath(hid, 'plan-new')).set(newPlan('plan-new', OWNER)));
    const seeded = await household('plan-create-refs-2', seedExpense(OWNER));
    await assertFails(
      dbOf(OWNER)
        .doc(planPath(seeded, 'plan-new'))
        .set(newPlan('plan-new', OWNER, { card_account_id: 'nope' })),
    );
    await assertFails(
      dbOf(OWNER)
        .doc(planPath(seeded, 'plan-new'))
        .set(newPlan('plan-new', OWNER, { transaction_id: 'a/b' })),
    );
  });

  it('refuses a plan with fewer than 2 or more than 60 parts, or a bad field', async () => {
    const hid = await household('plan-create-content', seedExpense(OWNER));
    const db = dbOf(OWNER);
    const attempt = (extra: Record<string, unknown>) =>
      db.doc(planPath(hid, 'plan-new')).set(newPlan('plan-new', OWNER, extra));
    await assertFails(attempt({ n: 1 }));
    await assertFails(attempt({ n: 61 }));
    await assertFails(attempt({ n: '6' }));
    await assertFails(attempt({ n: 6.5 }));
    await assertFails(attempt({ part_amount: 0 }));
    await assertFails(attempt({ part_amount: '2000000' }));
    await assertFails(attempt({ currency: 'vnd' }));
    await assertFails(attempt({ start_cycle: '20/03/2027' }));
    await assertFails(attempt({ id: 'other' }));
    await assertFails(attempt({ created_by: EDITOR }));
    await assertFails(attempt({ deleted_at: ago(0) }));
    await assertSucceeds(attempt({ n: 2 }));
  });

  it('every active member reads plans; an outsider does not', async () => {
    const hid = await household('plan-read', seedPlan);
    for (const uid of [OWNER, EDITOR, ROLE_UIDS.viewer]) {
      await assertSucceeds(dbOf(uid).doc(planPath(hid)).get());
      await assertSucceeds(dbOf(uid).collection(`households/${hid}/installment_plans`).get());
    }
    await assertFails(dbOf(ROLE_UIDS.outsider).doc(planPath(hid)).get());
    await assertFails(dbOf(ROLE_UIDS.outsider).collection(`households/${hid}/installment_plans`).get());
  });

  it('a recorder edits a plan with a later edit; the older one and a changed ID are refused', async () => {
    const hid = await household('plan-update', seedPlan);
    const db = dbOf(EDITOR);
    await assertSucceeds(db.doc(planPath(hid)).set({ n: 12, ...stamp('update', EDITOR) }, { merge: true }));
    await assertFails(
      db.doc(planPath(hid)).set(
        { n: 3, ...stamp('update', EDITOR, { editedAt: ago(DAY) }) },
        { merge: true },
      ),
    );
    await assertFails(db.doc(planPath(hid)).set({ n: 1, ...stamp('update', EDITOR) }, { merge: true }));
    await assertFails(db.doc(planPath(hid)).set({ id: 'other', ...stamp('update', EDITOR) }, { merge: true }));
    await assertFails(
      dbOf(ROLE_UIDS.viewer).doc(planPath(hid)).set({ n: 3, ...stamp('update', ROLE_UIDS.viewer) }, { merge: true }),
    );
  });

  it('an early settlement writes settle_cycle: null or a day, nothing else', async () => {
    const hid = await household('plan-settle', seedPlan);
    const db = dbOf(EDITOR);
    await assertSucceeds(
      db.doc(planPath(hid)).set({ settle_cycle: '2027-04-20', ...stamp('update', EDITOR) }, { merge: true }),
    );
    await assertFails(
      db.doc(planPath(hid)).set(
        { settle_cycle: 'soon', ...stamp('update', EDITOR, { editedAt: ago(-MINUTE) }) },
        { merge: true },
      ),
    );
    await assertFails(
      db.doc(planPath(hid)).set(
        { settle_cycle: 7, ...stamp('update', EDITOR, { editedAt: ago(-MINUTE) }) },
        { merge: true },
      ),
    );
    await assertSucceeds(
      db.doc(planPath(hid)).set(
        { settle_cycle: null, ...stamp('update', EDITOR, { editedAt: ago(-MINUTE) }) },
        { merge: true },
      ),
    );
  });

  it('an editor attaches a plan to an expense stored earlier', async () => {
    const hid = await household('plan-attach', seedExpense(OWNER));
    const db = dbOf(EDITOR);
    const batch = db.batch();
    batch.set(db.doc(planPath(hid, 'plan-new')), newPlan('plan-new', EDITOR));
    await assertSucceeds(batch.commit());
  });

  it('a recorder soft-deletes a plan; nobody deletes one for real', async () => {
    const hid = await household('plan-delete', seedPlan);
    const db = dbOf(EDITOR);
    await assertFails(db.doc(planPath(hid)).delete());
    await assertFails(dbOf(OWNER).doc(planPath(hid)).delete());
    await assertSucceeds(db.doc(planPath(hid)).set({ deleted_at: ago(0), ...stamp('delete', EDITOR) }, { merge: true }));
    // A deleted plan takes no more edits.
    await assertFails(
      db.doc(planPath(hid)).set({ n: 3, ...stamp('update', EDITOR, { editedAt: ago(-MINUTE) }) }, { merge: true }),
    );
  });

  it('plans live in the shared book only: no private zone path takes one', async () => {
    const hid = await household('plan-zone');
    const zone = `households/${hid}/private/${membershipIdOf(EDITOR)}`;
    await assertFails(dbOf(EDITOR).doc(`${zone}/installment_plans/plan-new`).set(newPlan('plan-new', EDITOR)));
  });
});

describe('budgets (Story 10.1)', () => {
  const budgetPath = (hid: string, id = BUDGET): string => `households/${hid}/budgets/${id}`;
  const seedBudget = async (admin: AdminDb, hid: string): Promise<void> => {
    await admin.doc(budgetPath(hid)).set({
      ...newBudget(BUDGET, OWNER),
      created_at: ago(DAY),
      ...stored('create', OWNER),
    });
  };

  it('the owner creates a budget; an editor, a viewer and an outsider cannot', async () => {
    const hid = await household('budget-create');
    await assertSucceeds(dbOf(OWNER).doc(budgetPath(hid, 'b-new')).set(newBudget('b-new', OWNER)));
    await assertFails(dbOf(EDITOR).doc(budgetPath(hid, 'b-editor')).set(newBudget('b-editor', EDITOR)));
    await assertFails(dbOf(VIEWER).doc(budgetPath(hid, 'b-viewer')).set(newBudget('b-viewer', VIEWER)));
    await assertFails(dbOf(OUTSIDER).doc(budgetPath(hid, 'b-out')).set(newBudget('b-out', OUTSIDER)));
  });

  it('refuses an amount of 0 or less, or one that is not a whole number', async () => {
    const hid = await household('budget-amount');
    const db = dbOf(OWNER);
    const attempt = (extra: Record<string, unknown>) =>
      db.doc(budgetPath(hid, 'b-new')).set(newBudget('b-new', OWNER, extra));
    await assertFails(attempt({ amount: 0 }));
    await assertFails(attempt({ amount: -1 }));
    await assertFails(attempt({ amount: 5.5 }));
    await assertFails(attempt({ amount: '5000000' }));
    await assertFails(attempt({ amount: null }));
    await assertSucceeds(attempt({ amount: 1 }));
  });

  it('refuses a missing or malformed field', async () => {
    const hid = await household('budget-shape');
    const db = dbOf(OWNER);
    const attempt = (extra: Record<string, unknown>) =>
      db.doc(budgetPath(hid, 'b-new')).set(newBudget('b-new', OWNER, extra));
    await assertFails(attempt({ category_id: null }));
    await assertFails(attempt({ category_id: 'a/b' }));
    await assertFails(attempt({ category_id: 7 }));
    await assertFails(attempt({ period_label: null }));
    await assertFails(attempt({ period_label: '2026-13' }));
    await assertFails(attempt({ period_label: '2026-1' }));
    await assertFails(attempt({ period_label: '2026-12-01' }));
    await assertFails(attempt({ currency: 'vnd' }));
    await assertFails(attempt({ currency: null }));
    await assertFails(attempt({ id: 'other' }));
    await assertFails(attempt({ created_by: EDITOR }));
    await assertFails(attempt({ deleted_at: ago(0) }));
    await assertSucceeds(attempt({}));
  });

  it('every active member reads budgets; an outsider does not', async () => {
    const hid = await household('budget-read', seedBudget);
    for (const uid of [OWNER, EDITOR, VIEWER]) {
      await assertSucceeds(dbOf(uid).doc(budgetPath(hid)).get());
      await assertSucceeds(dbOf(uid).collection(`households/${hid}/budgets`).get());
    }
    await assertFails(dbOf(OUTSIDER).doc(budgetPath(hid)).get());
    await assertFails(dbOf(OUTSIDER).collection(`households/${hid}/budgets`).get());
  });

  it('the owner edits the limit with a later edit; an editor, an older edit and a bad amount are refused', async () => {
    const hid = await household('budget-update', seedBudget);
    await assertSucceeds(
      dbOf(OWNER).doc(budgetPath(hid)).set({ amount: 6000000, ...stamp('update', OWNER) }, { merge: true }),
    );
    await assertFails(
      dbOf(OWNER)
        .doc(budgetPath(hid))
        .set({ amount: 7000000, ...stamp('update', OWNER, { editedAt: ago(DAY) }) }, { merge: true }),
    );
    await assertFails(dbOf(OWNER).doc(budgetPath(hid)).set({ amount: 0, ...stamp('update', OWNER) }, { merge: true }));
    await assertFails(
      dbOf(EDITOR).doc(budgetPath(hid)).set({ amount: 8000000, ...stamp('update', EDITOR) }, { merge: true }),
    );
  });

  it('refuses an update that repoints the category or the period', async () => {
    const hid = await household('budget-repoint', seedBudget);
    const db = dbOf(OWNER);
    await assertFails(
      db.doc(budgetPath(hid)).set({ category_id: 'other-cat', ...stamp('update', OWNER) }, { merge: true }),
    );
    await assertFails(
      db.doc(budgetPath(hid)).set({ period_label: '2027-01', ...stamp('update', OWNER) }, { merge: true }),
    );
    await assertSucceeds(
      db.doc(budgetPath(hid)).set({ amount: 7000000, ...stamp('update', OWNER) }, { merge: true }),
    );
  });

  it('a create over a live budget (a device that lacked it) is an edit for the owner only', async () => {
    const hid = await household('budget-create-over', seedBudget);
    await assertFails(dbOf(EDITOR).doc(budgetPath(hid)).set(newBudget(BUDGET, EDITOR, { amount: 8000000 })));
    // An older edit does not win.
    await assertFails(
      dbOf(OWNER)
        .doc(budgetPath(hid))
        .set(newBudget(BUDGET, OWNER, { amount: 8000000, ...stamp('create', OWNER, { editedAt: ago(DAY) }) })),
    );
    // A different pair is no edit of this document.
    await assertFails(
      dbOf(OWNER).doc(budgetPath(hid)).set(newBudget(BUDGET, OWNER, { period_label: '2027-01' })),
    );
    await assertSucceeds(dbOf(OWNER).doc(budgetPath(hid)).set(newBudget(BUDGET, OWNER, { amount: 8000000 })));
  });

  it('the owner soft-deletes a budget; nobody deletes one for real; a deleted one takes no edits', async () => {
    const hid = await household('budget-delete', seedBudget);
    await assertFails(dbOf(OWNER).doc(budgetPath(hid)).delete());
    await assertFails(
      dbOf(EDITOR).doc(budgetPath(hid)).set({ deleted_at: ago(0), ...stamp('delete', EDITOR) }, { merge: true }),
    );
    await assertSucceeds(
      dbOf(OWNER).doc(budgetPath(hid)).set({ deleted_at: ago(0), ...stamp('delete', OWNER) }, { merge: true }),
    );
    await assertFails(
      dbOf(OWNER)
        .doc(budgetPath(hid))
        .set({ amount: 1, ...stamp('update', OWNER, { editedAt: ago(-MINUTE) }) }, { merge: true }),
    );
  });

  it('budgets live in the shared book only: no private zone path takes one', async () => {
    const hid = await household('budget-zone');
    const zone = `households/${hid}/private/${membershipIdOf(OWNER)}`;
    await assertFails(dbOf(OWNER).doc(`${zone}/budgets/b-new`).set(newBudget('b-new', OWNER)));
  });
});

describe('day notes (Story 11.3)', () => {
  const notePath = (hid: string, id = DAY_NOTE): string => `households/${hid}/day_notes/${id}`;
  const seedNote = async (admin: AdminDb, hid: string): Promise<void> => {
    await admin.doc(notePath(hid)).set({
      ...newDayNote(DAY_NOTE, OWNER),
      created_at: ago(DAY),
      ...stored('create', OWNER),
    });
  };

  it('the owner and an unlocked editor create a note; a viewer, a locked editor and an outsider cannot', async () => {
    const hid = await household('note-create');
    await assertSucceeds(dbOf(OWNER).doc(notePath(hid, 'n-owner')).set(newDayNote('n-owner', OWNER)));
    await assertSucceeds(dbOf(EDITOR).doc(notePath(hid, 'n-editor')).set(newDayNote('n-editor', EDITOR)));
    for (const uid of [ROLE_UIDS.viewer, ROLE_UIDS.locked_editor, ROLE_UIDS.outsider]) {
      await assertFails(dbOf(uid).doc(notePath(hid, `n-${uid}`)).set(newDayNote(`n-${uid}`, uid)));
    }
  });

  it('refuses a bad day, text or colour', async () => {
    const hid = await household('note-shape');
    const db = dbOf(OWNER);
    let count = 0;
    const attempt = (extra: Record<string, unknown>) => {
      const id = `n-${count++}`;
      return db.doc(notePath(hid, id)).set(newDayNote(id, OWNER, extra));
    };
    await assertFails(attempt({ occurred_on: null }));
    await assertFails(attempt({ occurred_on: '2026-13-01' }));
    await assertFails(attempt({ occurred_on: '2026-12-32' }));
    await assertFails(attempt({ occurred_on: '2026-12' }));
    await assertFails(attempt({ occurred_on: 20261205 }));
    await assertFails(attempt({ text: '' }));
    await assertFails(attempt({ text: '   ' }));
    await assertFails(attempt({ text: ' \n\t ' }));
    await assertFails(attempt({ text: null }));
    await assertFails(attempt({ text: 5 }));
    await assertFails(attempt({ text: 'a'.repeat(1001) }));
    await assertFails(attempt({ color: 'chart-2' }));
    await assertFails(attempt({ color: 'red' }));
    await assertFails(attempt({ color: 7 }));
    await assertFails(attempt({ id: 'other' }));
    await assertFails(attempt({ created_by: EDITOR }));
    await assertFails(attempt({ deleted_at: ago(0) }));
    await assertSucceeds(attempt({ text: 'a'.repeat(1000) }));
    await assertSucceeds(attempt({ color: null }));
    await assertSucceeds(attempt({}));
  });

  it('every active member reads notes; an outsider does not', async () => {
    const hid = await household('note-read', seedNote);
    for (const uid of [OWNER, EDITOR, VIEWER]) {
      await assertSucceeds(dbOf(uid).doc(notePath(hid)).get());
      await assertSucceeds(dbOf(uid).collection(`households/${hid}/day_notes`).get());
    }
    await assertFails(dbOf(OUTSIDER).doc(notePath(hid)).get());
    await assertFails(dbOf(OUTSIDER).collection(`households/${hid}/day_notes`).get());
  });

  it('an editor edits a note with a later edit; an older edit, a bad text and a viewer are refused', async () => {
    const hid = await household('note-update', seedNote);
    await assertSucceeds(
      dbOf(EDITOR).doc(notePath(hid)).set({ text: 'Đổi', color: null, ...stamp('update', EDITOR) }, { merge: true }),
    );
    await assertFails(
      dbOf(EDITOR)
        .doc(notePath(hid))
        .set({ text: 'Cũ', ...stamp('update', EDITOR, { editedAt: ago(DAY) }) }, { merge: true }),
    );
    await assertFails(dbOf(EDITOR).doc(notePath(hid)).set({ text: ' ', ...stamp('update', EDITOR) }, { merge: true }));
    await assertFails(
      dbOf(VIEWER).doc(notePath(hid)).set({ text: 'Đổi', ...stamp('update', VIEWER) }, { merge: true }),
    );
  });

  it('a recorder soft-deletes a note; nobody deletes one for real; a deleted one takes no edits', async () => {
    const hid = await household('note-delete', seedNote);
    await assertFails(dbOf(OWNER).doc(notePath(hid)).delete());
    await assertFails(
      dbOf(VIEWER).doc(notePath(hid)).set({ deleted_at: ago(0), ...stamp('delete', VIEWER) }, { merge: true }),
    );
    await assertSucceeds(
      dbOf(EDITOR).doc(notePath(hid)).set({ deleted_at: ago(0), ...stamp('delete', EDITOR) }, { merge: true }),
    );
    await assertFails(
      dbOf(OWNER)
        .doc(notePath(hid))
        .set({ text: 'Sau xoá', ...stamp('update', OWNER, { editedAt: ago(-MINUTE) }) }, { merge: true }),
    );
  });

  it('day notes live in the shared book only: no private zone path takes one', async () => {
    const hid = await household('note-zone');
    const zone = `households/${hid}/private/${membershipIdOf(OWNER)}`;
    await assertFails(dbOf(OWNER).doc(`${zone}/day_notes/n-new`).set(newDayNote('n-new', OWNER)));
  });
});

describe('events and guests (Story 15.1)', () => {
  const eventPath = (hid: string, id = EVENT): string => `households/${hid}/events/${id}`;
  const guestPath = (hid: string, id = EVENT_GUEST): string => `households/${hid}/event_guests/${id}`;
  const txPath = (hid: string, id: string): string => `households/${hid}/transactions/${id}`;
  const zoneOf = (hid: string, uid: string): string => `households/${hid}/private/${membershipIdOf(uid)}`;
  const seedBoth = async (admin: AdminDb, hid: string): Promise<void> => {
    await admin.doc(eventPath(hid)).set({ ...newEvent(EVENT, OWNER), created_at: ago(DAY), ...stored('create', OWNER) });
    await admin
      .doc(guestPath(hid))
      .set({ ...newEventGuest(EVENT_GUEST, OWNER), created_at: ago(DAY), ...stored('create', OWNER) });
  };
  const manyItems = (count: number): Record<string, unknown>[] =>
    Array.from({ length: count }, (_, i) => ({ id: `b${i}`, label: 'x', category_id: null, amount: 1 }));

  it('the owner and an unlocked editor create an event and a guest; a viewer, a locked editor and an outsider cannot', async () => {
    const hid = await household('event-create');
    await assertSucceeds(dbOf(OWNER).doc(eventPath(hid, 'e-owner')).set(newEvent('e-owner', OWNER)));
    await assertSucceeds(dbOf(EDITOR).doc(eventPath(hid, 'e-editor')).set(newEvent('e-editor', EDITOR)));
    await assertSucceeds(dbOf(OWNER).doc(guestPath(hid, 'g-owner')).set(newEventGuest('g-owner', OWNER)));
    await assertSucceeds(dbOf(EDITOR).doc(guestPath(hid, 'g-editor')).set(newEventGuest('g-editor', EDITOR)));
    for (const uid of [ROLE_UIDS.viewer, ROLE_UIDS.locked_editor, ROLE_UIDS.outsider, ROLE_UIDS.removed]) {
      await assertFails(dbOf(uid).doc(eventPath(hid, `e-${uid}`)).set(newEvent(`e-${uid}`, uid)));
      await assertFails(dbOf(uid).doc(guestPath(hid, `g-${uid}`)).set(newEventGuest(`g-${uid}`, uid)));
    }
  });

  it('every active member reads events and guests; an outsider and a removed member do not', async () => {
    const hid = await household('event-read', seedBoth);
    for (const uid of [OWNER, EDITOR, VIEWER]) {
      await assertSucceeds(dbOf(uid).doc(eventPath(hid)).get());
      await assertSucceeds(dbOf(uid).collection(`households/${hid}/events`).get());
      await assertSucceeds(dbOf(uid).doc(guestPath(hid)).get());
      await assertSucceeds(dbOf(uid).collection(`households/${hid}/event_guests`).get());
    }
    for (const uid of [OUTSIDER, ROLE_UIDS.removed]) {
      await assertFails(dbOf(uid).doc(eventPath(hid)).get());
      await assertFails(dbOf(uid).collection(`households/${hid}/event_guests`).get());
    }
  });

  it('refuses an event with a bad type, label, name, day, text, budget, items or status', async () => {
    const hid = await household('event-shape');
    const db = dbOf(OWNER);
    let count = 0;
    const attempt = (extra: Record<string, unknown>) => {
      const id = `e-${count++}`;
      return db.doc(eventPath(hid, id)).set(newEvent(id, OWNER, extra));
    };
    await assertFails(attempt({ event_type: 'party' }));
    await assertFails(attempt({ event_type: null }));
    await assertFails(attempt({ event_type_label: 'Thôi nôi' }));
    await assertFails(attempt({ event_type: 'other', event_type_label: 'x'.repeat(41) }));
    await assertFails(attempt({ event_type: 'other', event_type_label: 5 }));
    await assertFails(attempt({ name: '' }));
    await assertFails(attempt({ name: '   ' }));
    await assertFails(attempt({ name: 'a'.repeat(81) }));
    await assertFails(attempt({ name: 5 }));
    await assertFails(attempt({ starts_on: '2026-13-01' }));
    await assertFails(attempt({ starts_on: '2026-12' }));
    await assertFails(attempt({ starts_on: null }));
    await assertFails(attempt({ ends_on: '2026-12-19' }));
    await assertFails(attempt({ ends_on: '20261221' }));
    await assertFails(attempt({ venue: 'a'.repeat(201) }));
    await assertFails(attempt({ venue: 5 }));
    await assertFails(attempt({ vendor_notes: 'a'.repeat(1001) }));
    await assertFails(attempt({ notes: 'a'.repeat(1001) }));
    await assertFails(attempt({ budget_amount: 1.5 }));
    await assertFails(attempt({ budget_amount: -1 }));
    await assertFails(attempt({ budget_amount: '5' }));
    await assertFails(attempt({ budget_amount: 100, currency: null }));
    await assertFails(attempt({ currency: 'vnd' }));
    await assertFails(attempt({ budget_items: 'many' }));
    await assertFails(attempt({ budget_items: manyItems(51) }));
    await assertFails(attempt({ budget_amount: null, currency: null }));
    await assertFails(attempt({ status: 'cancelled' }));
    await assertFails(attempt({ id: 'other' }));
    await assertFails(attempt({ created_by: EDITOR }));
    await assertFails(attempt({ deleted_at: ago(0) }));
    await assertSucceeds(attempt({ event_type: 'other', event_type_label: 'x'.repeat(40) }));
    await assertSucceeds(attempt({ name: 'a'.repeat(80), venue: 'a'.repeat(200), notes: 'a'.repeat(1000) }));
    await assertSucceeds(attempt({ ends_on: '2026-12-20' }));
    await assertSucceeds(attempt({ ends_on: '2026-12-22', status: 'done' }));
    await assertSucceeds(attempt({ budget_amount: 0 }));
    await assertSucceeds(attempt({ budget_amount: null, currency: null, budget_items: [] }));
    await assertSucceeds(attempt({ budget_items: manyItems(50) }));
    await assertSucceeds(attempt({ unknown_field: 'kept' }));
  });

  it('refuses a guest with a bad event, name, text, gift, companions, attendance or in-kind gift', async () => {
    const hid = await household('guest-shape');
    const db = dbOf(OWNER);
    let count = 0;
    const attempt = (extra: Record<string, unknown>) => {
      const id = `g-${count++}`;
      return db.doc(guestPath(hid, id)).set(newEventGuest(id, OWNER, extra));
    };
    await assertFails(attempt({ event_id: '' }));
    await assertFails(attempt({ event_id: 'e'.repeat(37) }));
    await assertFails(attempt({ event_id: 5 }));
    await assertFails(attempt({ event_id: null }));
    await assertFails(attempt({ name: '' }));
    await assertFails(attempt({ name: ' ' }));
    await assertFails(attempt({ name: 'a'.repeat(101) }));
    await assertFails(attempt({ name: 5 }));
    await assertFails(attempt({ relation: 'a'.repeat(41) }));
    await assertFails(attempt({ relation: 5 }));
    await assertFails(attempt({ gift_amount: 1.5 }));
    await assertFails(attempt({ gift_amount: -1 }));
    await assertFails(attempt({ gift_amount: '100' }));
    await assertFails(attempt({ gift_amount: null }));
    await assertFails(attempt({ currency: 'vnd' }));
    await assertFails(attempt({ currency: null }));
    await assertFails(attempt({ companions: -1 }));
    await assertFails(attempt({ companions: 100 }));
    await assertFails(attempt({ companions: 1.5 }));
    await assertFails(attempt({ attendance: 'maybe' }));
    await assertFails(attempt({ attendance: null }));
    await assertFails(attempt({ gift_via: 'gold' }));
    await assertFails(attempt({ gift_in_kind: 'a'.repeat(201) }));
    await assertFails(attempt({ gift_in_kind: 5 }));
    await assertFails(attempt({ note: 'a'.repeat(501) }));
    await assertFails(attempt({ import_batch_id: 5 }));
    await assertFails(attempt({ id: 'other' }));
    await assertFails(attempt({ created_by: EDITOR }));
    await assertFails(attempt({ deleted_at: ago(0) }));
    await assertSucceeds(attempt({ event_id: 'e'.repeat(36), name: 'a'.repeat(100) }));
    await assertSucceeds(attempt({ gift_amount: 0, companions: 0, attendance: 'no', gift_via: null }));
    await assertSucceeds(attempt({ companions: 99, attendance: 'unknown', gift_via: 'transfer' }));
    await assertSucceeds(attempt({ gift_in_kind: 'a'.repeat(200), note: 'a'.repeat(500) }));
    await assertSucceeds(attempt({ gift_in_kind: null, import_batch_id: 'batch-1' }));
    await assertSucceeds(attempt({ unknown_field: 'kept' }));
  });

  it('a guest of an event that does not exist is taken: no rule looks the event up', async () => {
    const hid = await household('guest-no-event');
    await assertSucceeds(
      dbOf(OWNER).doc(guestPath(hid, 'g-orphan')).set(newEventGuest('g-orphan', OWNER, { event_id: 'no-such-event' })),
    );
  });

  it('an editor edits an event and a guest with a later edit; an older edit, a bad value and a viewer are refused', async () => {
    const hid = await household('event-update', seedBoth);
    await assertSucceeds(
      dbOf(EDITOR)
        .doc(eventPath(hid))
        .set({ name: 'Đổi tên', budget_amount: null, ...stamp('update', EDITOR) }, { merge: true }),
    );
    await assertFails(
      dbOf(EDITOR)
        .doc(eventPath(hid))
        .set({ name: 'Cũ', ...stamp('update', EDITOR, { editedAt: ago(DAY) }) }, { merge: true }),
    );
    await assertFails(dbOf(EDITOR).doc(eventPath(hid)).set({ status: 'x', ...stamp('update', EDITOR) }, { merge: true }));
    await assertFails(dbOf(VIEWER).doc(eventPath(hid)).set({ name: 'Đổi', ...stamp('update', VIEWER) }, { merge: true }));
    await assertSucceeds(
      dbOf(EDITOR)
        .doc(guestPath(hid))
        .set({ gift_amount: 2000000, companions: 3, ...stamp('update', EDITOR) }, { merge: true }),
    );
    await assertFails(
      dbOf(EDITOR).doc(guestPath(hid)).set({ companions: 100, ...stamp('update', EDITOR) }, { merge: true }),
    );
    await assertFails(
      dbOf(EDITOR)
        .doc(guestPath(hid))
        .set({ note: 'Cũ', ...stamp('update', EDITOR, { editedAt: ago(DAY) }) }, { merge: true }),
    );
    await assertFails(dbOf(VIEWER).doc(guestPath(hid)).set({ note: 'x', ...stamp('update', VIEWER) }, { merge: true }));
  });

  it('a recorder soft-deletes and restores an event and a guest; nobody deletes one for real', async () => {
    const hid = await household('event-delete', seedBoth);
    for (const path of [eventPath(hid), guestPath(hid)]) {
      await assertFails(dbOf(OWNER).doc(path).delete());
      await assertFails(dbOf(VIEWER).doc(path).set({ deleted_at: ago(0), ...stamp('delete', VIEWER) }, { merge: true }));
      await assertSucceeds(dbOf(EDITOR).doc(path).set({ deleted_at: ago(0), ...stamp('delete', EDITOR) }, { merge: true }));
      await assertFails(dbOf(OWNER).doc(path).set({ note: 'Sau xoá', ...stamp('update', OWNER) }, { merge: true }));
      await assertSucceeds(dbOf(OWNER).doc(path).set({ deleted_at: null, ...stamp('restore', OWNER) }, { merge: true }));
    }
  });

  it('deleting an event is one document: its transactions stay writable as they were', async () => {
    const hid = await household('event-delete-one', async (admin, id) => {
      await seedBoth(admin, id);
      await admin.doc(txPath(id, TX)).set({ ...expenseContent(TX, OWNER), event_id: EVENT, ...stored('create', OWNER) });
    });
    const db = dbOf(OWNER);
    await assertSucceeds(db.doc(eventPath(hid)).set({ deleted_at: ago(0), ...stamp('delete', OWNER) }, { merge: true }));
    await assertSucceeds(db.doc(txPath(hid, TX)).set({ note: 'vẫn sửa được', ...stamp('update', OWNER) }, { merge: true }));
  });

  it('events and guests live in the shared book only: no private zone path takes one', async () => {
    const hid = await household('event-zone');
    const zone = zoneOf(hid, OWNER);
    await assertFails(dbOf(OWNER).doc(`${zone}/events/e-new`).set(newEvent('e-new', OWNER)));
    await assertFails(dbOf(OWNER).doc(`${zone}/event_guests/g-new`).set(newEventGuest('g-new', OWNER)));
  });

  describe('event_id on a transaction', () => {
    const seedFund =
      (uid: string) =>
      async (admin: AdminDb, hid: string): Promise<void> => {
        await admin
          .doc(`${zoneOf(hid, uid)}/accounts/${FUND}`)
          .set({ ...newAccount(FUND, uid), ...stored('create', uid) });
      };

    it('an income or an expense carries an event_id of 1 to 36 characters, or null, in the shared book', async () => {
      const hid = await household('txevent-shared');
      const db = dbOf(OWNER);
      await assertSucceeds(db.doc(txPath(hid, 'a')).set({ ...newExpense('a', OWNER), event_id: EVENT }));
      await assertSucceeds(db.doc(txPath(hid, 'b')).set({ ...newExpense('b', OWNER), event_id: null }));
      await assertSucceeds(db.doc(txPath(hid, 'c')).set({ ...newExpense('c', OWNER), event_id: 'e'.repeat(36) }));
      await assertSucceeds(db.doc(txPath(hid, 'd')).set({ ...newExpense('d', OWNER), kind: 'income', event_id: EVENT }));
      await assertSucceeds(db.doc(txPath(hid, 'no-event')).set(newExpense('no-event', OWNER)));
      await assertFails(db.doc(txPath(hid, 'e')).set({ ...newExpense('e', OWNER), event_id: 'e'.repeat(37) }));
      await assertFails(db.doc(txPath(hid, 'f')).set({ ...newExpense('f', OWNER), event_id: '' }));
      await assertFails(db.doc(txPath(hid, 'g')).set({ ...newExpense('g', OWNER), event_id: 5 }));
      await assertFails(db.doc(txPath(hid, 'h')).set({ ...newExpense('h', OWNER), event_id: { id: EVENT } }));
    });

    it('an income or an expense carries an event_id in the private zone of its own member', async () => {
      const hid = await household('txevent-private', seedFund(OWNER));
      const db = dbOf(OWNER);
      const zone = zoneOf(hid, OWNER);
      await assertSucceeds(db.doc(`${zone}/transactions/a`).set({ ...newExpense('a', OWNER, FUND), event_id: EVENT }));
      await assertSucceeds(db.doc(`${zone}/transactions/b`).set({ ...newExpense('b', OWNER, FUND), event_id: null }));
      await assertFails(
        db.doc(`${zone}/transactions/c`).set({ ...newExpense('c', OWNER, FUND), event_id: 'e'.repeat(37) }),
      );
      await assertFails(db.doc(`${zone}/transactions/d`).set({ ...newExpense('d', OWNER, FUND), event_id: 5 }));
      await assertFails(
        dbOf(EDITOR).doc(`${zone}/transactions/e`).set({ ...newExpense('e', EDITOR, FUND), event_id: EVENT }),
      );
    });

    it('a transfer never carries an event_id', async () => {
      const hid = await household('txevent-transfer');
      const db = dbOf(OWNER);
      const transfer = (id: string, extra: Record<string, unknown>): Promise<void> =>
        db.doc(txPath(hid, id)).set({
          ...transferContent(id, OWNER, ACCOUNT_A, ACCOUNT_B),
          ...stamp('create', OWNER),
          ...extra,
        });
      await assertSucceeds(transfer('a', { event_id: null }));
      await assertSucceeds(transfer('b', {}));
      await assertFails(transfer('c', { event_id: EVENT }));
    });

    it('a fee never carries an event_id', async () => {
      const hid = await household('txevent-fee', async (admin, id) => {
        await admin.doc(txPath(id, 'tr-1')).set({
          ...transferContent('tr-1', OWNER, ACCOUNT_A, ACCOUNT_B),
          ...stored('create', OWNER),
        });
      });
      const db = dbOf(OWNER);
      const fee = (id: string, extra: Record<string, unknown>): Promise<void> =>
        db.doc(txPath(hid, id)).set({
          ...expenseContent(id, OWNER),
          origin: 'fee',
          fee_of: 'tr-1',
          ...stamp('create', OWNER),
          ...extra,
        });
      await assertSucceeds(fee('fee-ok', { event_id: null }));
      await assertFails(fee('fee-ev', { event_id: EVENT }));
    });

    it('an update keeps the event_id, changes it or clears it, and refuses a bad one', async () => {
      const hid = await household('txevent-update', async (admin, id) => {
        await seedFund(OWNER)(admin, id);
        await admin.doc(txPath(id, TX)).set({ ...expenseContent(TX, OWNER), event_id: EVENT, ...stored('create', OWNER) });
        await admin
          .doc(`${zoneOf(id, OWNER)}/transactions/${TX}`)
          .set({ ...expenseContent(TX, OWNER, FUND), event_id: EVENT, ...stored('create', OWNER) });
      });
      const db = dbOf(OWNER);
      for (const path of [txPath(hid, TX), `${zoneOf(hid, OWNER)}/transactions/${TX}`]) {
        await assertSucceeds(db.doc(path).set({ note: 'giữ', ...stamp('update', OWNER) }, { merge: true }));
        await assertFails(db.doc(path).set({ event_id: 'e'.repeat(37), ...stamp('update', OWNER) }, { merge: true }));
        await assertFails(db.doc(path).set({ event_id: 5, ...stamp('update', OWNER) }, { merge: true }));
        await assertSucceeds(db.doc(path).set({ event_id: 'event-2', ...stamp('update', OWNER) }, { merge: true }));
        await assertSucceeds(db.doc(path).set({ event_id: null, ...stamp('update', OWNER) }, { merge: true }));
      }
    });

    it('a delete and a restore of a transaction with an event_id keep it', async () => {
      const hid = await household('txevent-delete', async (admin, id) => {
        await admin.doc(txPath(id, TX)).set({ ...expenseContent(TX, OWNER), event_id: EVENT, ...stored('create', OWNER) });
      });
      const db = dbOf(OWNER);
      await assertSucceeds(db.doc(txPath(hid, TX)).set({ deleted_at: ago(0), ...stamp('delete', OWNER) }, { merge: true }));
      await assertSucceeds(db.doc(txPath(hid, TX)).set({ deleted_at: null, ...stamp('restore', OWNER) }, { merge: true }));
    });
  });
});

/** A new receipt photo document as the app creates it, in the zone `membershipId` (`null`: the shared book). */
function newAttachment(
  hid: string,
  id: string,
  uid: string,
  membershipId: string | null,
  extra: Record<string, unknown> = {},
): Record<string, unknown> {
  const path =
    membershipId === null
      ? `households/${hid}/attachments/${id}.jpg`
      : `households/${hid}/private/${membershipId}/attachments/${id}.jpg`;
  return {
    id,
    transaction_id: 'tx-photo',
    status: 'pending_upload',
    path,
    source_path: null,
    deleted_at: null,
    created_by: uid,
    created_at: ago(0),
    ...stamp('create', uid),
    ...extra,
  };
}

describe('receipt photos (Story 11.4)', () => {
  const sharedPath = (hid: string, id = 'att-1'): string => `households/${hid}/attachments/${id}`;
  const zonePath = (hid: string, uid: string, id = 'att-1'): string =>
    `households/${hid}/private/${membershipIdOf(uid)}/attachments/${id}`;
  const seedShared = async (admin: AdminDb, hid: string): Promise<void> => {
    await admin.doc(sharedPath(hid)).set({
      ...newAttachment(hid, 'att-1', OWNER, null),
      created_at: ago(DAY),
      ...stored('create', OWNER),
    });
  };
  const seedZone = async (admin: AdminDb, hid: string): Promise<void> => {
    await admin.doc(zonePath(hid, EDITOR)).set({
      ...newAttachment(hid, 'att-1', EDITOR, membershipIdOf(EDITOR)),
      created_at: ago(DAY),
      ...stored('create', EDITOR),
    });
  };

  it('every member reads the shared photos; an outsider does not', async () => {
    const hid = await household('att-read', seedShared);
    for (const uid of [OWNER, EDITOR, VIEWER]) {
      await assertSucceeds(dbOf(uid).doc(sharedPath(hid)).get());
      await assertSucceeds(dbOf(uid).collection(`households/${hid}/attachments`).get());
    }
    await assertFails(dbOf(OUTSIDER).doc(sharedPath(hid)).get());
    await assertFails(dbOf(OUTSIDER).collection(`households/${hid}/attachments`).get());
  });

  it('the owner and an unlocked editor create a shared photo; a viewer, a locked editor and an outsider cannot', async () => {
    const hid = await household('att-create');
    await assertSucceeds(dbOf(OWNER).doc(sharedPath(hid, 'a-owner')).set(newAttachment(hid, 'a-owner', OWNER, null)));
    await assertSucceeds(
      dbOf(EDITOR).doc(sharedPath(hid, 'a-editor')).set(newAttachment(hid, 'a-editor', EDITOR, null)),
    );
    for (const uid of [VIEWER, ROLE_UIDS.locked_editor, OUTSIDER]) {
      await assertFails(dbOf(uid).doc(sharedPath(hid, `a-${uid}`)).set(newAttachment(hid, `a-${uid}`, uid, null)));
    }
  });

  it('refuses a photo with a bad shape, path or status', async () => {
    const hid = await household('att-shape');
    const db = dbOf(OWNER);
    let count = 0;
    const attempt = (extra: Record<string, unknown>) => {
      const id = `a-${count++}`;
      return db.doc(sharedPath(hid, id)).set(newAttachment(hid, id, OWNER, null, extra));
    };
    await assertFails(attempt({ transaction_id: null }));
    await assertFails(attempt({ transaction_id: 'a/b' }));
    await assertFails(attempt({ status: 'uploaded' }));
    await assertFails(attempt({ status: 'done' }));
    await assertFails(attempt({ path: 'households/other/attachments/x.jpg' }));
    await assertFails(attempt({ path: null }));
    await assertFails(attempt({ source_path: 'households/x/attachments/y.jpg' }));
    await assertFails(attempt({ status: 'pending_move', source_path: null }));
    await assertFails(attempt({ status: 'pending_move', source_path: 'households/other/attachments/y.jpg' }));
    await assertFails(attempt({ id: 'other' }));
    await assertFails(attempt({ created_by: EDITOR }));
    await assertFails(attempt({ deleted_at: ago(0) }));
    await assertSucceeds(
      attempt({ status: 'pending_move', source_path: `households/${hid}/private/m/attachments/z.jpg` }),
    );
    await assertSucceeds(attempt({}));
  });

  it('a photo goes uploaded once; its transaction and path stay; no way back', async () => {
    const hid = await household('att-update', seedShared);
    const db = dbOf(EDITOR);
    await assertFails(
      db.doc(sharedPath(hid)).set({ transaction_id: 'other', ...stamp('update', EDITOR) }, { merge: true }),
    );
    await assertFails(
      db
        .doc(sharedPath(hid))
        .set({ path: `households/${hid}/attachments/x.jpg`, ...stamp('update', EDITOR) }, { merge: true }),
    );
    await assertFails(db.doc(sharedPath(hid)).set({ status: 'bogus', ...stamp('update', EDITOR) }, { merge: true }));
    await assertFails(
      dbOf(VIEWER).doc(sharedPath(hid)).set({ status: 'uploaded', ...stamp('update', VIEWER) }, { merge: true }),
    );
    await assertSucceeds(
      db.doc(sharedPath(hid)).set({ status: 'uploaded', ...stamp('update', EDITOR) }, { merge: true }),
    );
    await assertFails(
      db
        .doc(sharedPath(hid))
        .set({ status: 'pending_upload', ...stamp('update', EDITOR, { editedAt: ago(-MINUTE) }) }, { merge: true }),
    );
  });

  it('a recorder soft-deletes a photo; nobody deletes one for real', async () => {
    const hid = await household('att-delete', seedShared);
    await assertFails(dbOf(OWNER).doc(sharedPath(hid)).delete());
    await assertFails(
      dbOf(VIEWER).doc(sharedPath(hid)).set({ deleted_at: ago(0), ...stamp('delete', VIEWER) }, { merge: true }),
    );
    await assertSucceeds(
      dbOf(EDITOR).doc(sharedPath(hid)).set({ deleted_at: ago(0), ...stamp('delete', EDITOR) }, { merge: true }),
    );
  });

  it('only the holder of a private zone reads and writes its photos, the owner included', async () => {
    const hid = await household('att-zone', seedZone);
    const collection = `households/${hid}/private/${membershipIdOf(EDITOR)}/attachments`;
    await assertSucceeds(dbOf(EDITOR).doc(zonePath(hid, EDITOR)).get());
    await assertSucceeds(dbOf(EDITOR).collection(collection).get());
    await assertFails(dbOf(OWNER).doc(zonePath(hid, EDITOR)).get());
    await assertFails(dbOf(OWNER).collection(collection).get());
    await assertFails(dbOf(OUTSIDER).doc(zonePath(hid, EDITOR)).get());
    await assertSucceeds(
      dbOf(EDITOR)
        .doc(zonePath(hid, EDITOR, 'a-new'))
        .set(newAttachment(hid, 'a-new', EDITOR, membershipIdOf(EDITOR))),
    );
    await assertFails(
      dbOf(OWNER)
        .doc(zonePath(hid, EDITOR, 'a-owner'))
        .set(newAttachment(hid, 'a-owner', OWNER, membershipIdOf(EDITOR))),
    );
    // A path of another zone is refused.
    await assertFails(
      dbOf(EDITOR).doc(zonePath(hid, EDITOR, 'a-bad')).set(newAttachment(hid, 'a-bad', EDITOR, null)),
    );
    await assertSucceeds(
      dbOf(EDITOR).doc(zonePath(hid, EDITOR)).set({ status: 'uploaded', ...stamp('update', EDITOR) }, { merge: true }),
    );
    await assertFails(
      dbOf(OWNER).doc(zonePath(hid, EDITOR)).set({ status: 'uploaded', ...stamp('update', OWNER) }, { merge: true }),
    );
    await assertFails(dbOf(EDITOR).doc(zonePath(hid, EDITOR)).delete());
  });

  it('a transaction with many photos is one batch within the lookup limit, in either zone', async () => {
    const hid = await household('att-batch');
    const db = dbOf(EDITOR);
    const shared = db.batch();
    shared.set(db.doc(`households/${hid}/transactions/tx-photo`), newExpense('tx-photo', EDITOR, ACCOUNT_A));
    for (let i = 0; i < 12; i += 1) {
      shared.set(db.doc(sharedPath(hid, `b-${i}`)), newAttachment(hid, `b-${i}`, EDITOR, null));
    }
    await assertSucceeds(shared.commit());

    const zone = db.batch();
    zone.set(db.doc(`households/${hid}/private/${membershipIdOf(EDITOR)}/accounts/${FUND}`), {
      ...newAccount(FUND, EDITOR),
    });
    await assertSucceeds(zone.commit());
    const own = db.batch();
    own.set(
      db.doc(`households/${hid}/private/${membershipIdOf(EDITOR)}/transactions/tx-own`),
      newExpense('tx-own', EDITOR, FUND),
    );
    for (let i = 0; i < 12; i += 1) {
      own.set(db.doc(zonePath(hid, EDITOR, `z-${i}`)), newAttachment(hid, `z-${i}`, EDITOR, membershipIdOf(EDITOR)));
    }
    await assertSucceeds(own.commit());
  });

  it('a viewer or a locked editor cannot write in their own private zone', async () => {
    const hid = await household('att-zone-ro');
    for (const uid of [VIEWER, ROLE_UIDS.locked_editor]) {
      await assertFails(
        dbOf(uid).doc(zonePath(hid, uid, 'a-new')).set(newAttachment(hid, 'a-new', uid, membershipIdOf(uid))),
      );
    }
  });
});
