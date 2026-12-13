// Tests of the gold rules of firestore.rules (Story 16.1, AD-31) on the
// Firestore Emulator: gold types in `currencies/{code}` (Household and
// private), and gold codes as the currency of transactions, accounts,
// templates, recurring rules and installment plans in both zones.
import { after, before, describe, it } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';

import { serverTimestamp, setLogLevel, Timestamp } from 'firebase/firestore';

import { firestoreEmulator, PROJECT_ID, rulesFile } from './emulator.ts';
import { membershipIdOf, ROLE_CATEGORY_ID, ROLE_UIDS, seedRoleHousehold, type AdminDb, type RoleDb } from './roles.ts';

setLogLevel('error');

let testEnv: RulesTestEnvironment;

const RUN_ID = Date.now().toString(36);

const OWNER = ROLE_UIDS.owner;
const EDITOR = ROLE_UIDS.editor;
const VIEWER = ROLE_UIDS.viewer;
const OUTSIDER = ROLE_UIDS.outsider;

const SJC = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';
const LUONG = 'XAU-LUONG-018f1b6e-7c3a-7d2b-9a4e-0123456789ac';
const PRIVATE_GOLD = 'XAU-GRAM-018f1b6e-7c3a-7d2b-9a4e-0123456789ae';
const UNKNOWN_GOLD = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789af';

const ACCOUNT_A = 'acc-a';
const ACCOUNT_B = 'acc-b';
const FUND = 'fund-1';
const DAY = 24 * 60 * 60 * 1000;

function ago(ms: number): Timestamp {
  return Timestamp.fromMillis(Date.now() - ms);
}

let writeCount = 0;

function stamp(op: string, uid: string): Record<string, unknown> {
  return {
    write_op: op,
    write_id: `w-${op}-${++writeCount}`,
    edited_at: ago(0),
    updated_by: uid,
    schema_version: 1,
    server_updated_at: serverTimestamp(),
  };
}

function stored(op: string, uid: string): Record<string, unknown> {
  return {
    write_op: op,
    write_id: 'w-stored',
    edited_at: ago(10 * 60 * 1000),
    updated_by: uid,
    schema_version: 1,
    server_updated_at: ago(10 * 60 * 1000),
  };
}

function newAccount(id: string, uid: string, extra: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    id,
    name: 'Tài khoản',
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
    ...extra,
  };
}

function newExpense(id: string, uid: string, extra: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    id,
    kind: 'expense',
    amount: 125,
    currency: SJC,
    occurred_on: '2026-12-13',
    occurred_at: Timestamp.fromMillis(Date.UTC(2026, 11, 13, 3)),
    account_id: ACCOUNT_A,
    to_account_id: null,
    category_id: ROLE_CATEGORY_ID,
    note: '',
    tags: [],
    origin: 'normal',
    fx_to_main: '7000000',
    fee_of: null,
    to_amount: null,
    to_currency: null,
    to_fx_to_main: null,
    deleted_at: null,
    created_by: uid,
    created_at: Timestamp.fromMillis(Date.UTC(2026, 11, 13, 3)),
    ...stamp('create', uid),
    ...extra,
  };
}

function newTemplate(id: string, uid: string, extra: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    id,
    name: 'Mua vàng',
    kind: 'expense',
    amount: 100,
    currency: SJC,
    account_id: ACCOUNT_A,
    to_account_id: null,
    category_id: ROLE_CATEGORY_ID,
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

function newRule(id: string, uid: string, extra: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    id,
    kind: 'expense',
    amount: 100,
    currency: SJC,
    account_id: ACCOUNT_A,
    to_account_id: null,
    category_id: ROLE_CATEGORY_ID,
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

/** A gold type document as the app writes it. */
function goldType(unit: string, extra: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    kind: 'gold',
    label: 'SJC',
    unit,
    price_key: 'sjc',
    fx_to_main: '7000000',
    rate_source: 'manual',
    server_updated_at: serverTimestamp(),
    ...extra,
  };
}

const sharedType = (hid: string, code: string): string => `households/${hid}/currencies/${code}`;
const zoneOf = (hid: string, uid: string): string => `households/${hid}/private/${membershipIdOf(uid)}`;

function dbOf(uid: string): RoleDb {
  return testEnv.authenticatedContext(uid).firestore();
}

async function household(name: string, seed?: (admin: AdminDb, hid: string) => Promise<void>): Promise<string> {
  const hid = `gold-${name}-${RUN_ID}`;
  await seedRoleHousehold(testEnv, hid, {
    seed: async (admin, id) => {
      for (const account of [ACCOUNT_A, ACCOUNT_B]) {
        await admin.doc(`households/${id}/accounts/${account}`).set({
          ...newAccount(account, OWNER),
          created_at: ago(DAY),
          ...stored('create', OWNER),
        });
      }
      // The Household gold types of every test household.
      await admin.doc(sharedType(id, SJC)).set(goldType('chi'));
      await admin.doc(sharedType(id, LUONG)).set(goldType('luong', { label: 'Nhẫn' }));
      await admin.doc(`${zoneOf(id, EDITOR)}/currencies/${PRIVATE_GOLD}`).set(goldType('gram', { label: 'Riêng' }));
      // The zone document and a private fund of the editor.
      await admin.doc(`${zoneOf(id, EDITOR)}/accounts/${FUND}`).set({
        ...newAccount(FUND, EDITOR, { type: 'fund' }),
        created_at: ago(DAY),
        ...stored('create', EDITOR),
      });
      if (seed !== undefined) await seed(admin, id);
    },
  });
  return hid;
}

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: rulesFile('firestore.rules'), ...firestoreEmulator() },
  });
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await context.firestore().doc('config/app').set({ min_write_schema: 1 }, { merge: true });
  });
});

after(async () => {
  await testEnv.cleanup();
});

describe('Household gold types (Story 16.1)', () => {
  it('the owner creates a gold type of every unit, offline-style set', async () => {
    const hid = await household('type-create');
    const db = dbOf(OWNER);
    const codes: [string, string][] = [
      ['XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-000000000001', 'chi'],
      ['XAU-LUONG-018f1b6e-7c3a-7d2b-9a4e-000000000002', 'luong'],
      ['XAU-GRAM-018f1b6e-7c3a-7d2b-9a4e-000000000003', 'gram'],
    ];
    for (const [code, unit] of codes) {
      await assertSucceeds(db.doc(sharedType(hid, code)).set(goldType(unit)));
    }
    await assertSucceeds(db.doc(sharedType(hid, UNKNOWN_GOLD)).set(goldType('chi', { price_key: null })));
  });

  it('a writer, a viewer and an outsider cannot create one; members read', async () => {
    const hid = await household('type-roles');
    for (const uid of [EDITOR, VIEWER, OUTSIDER]) {
      await assertFails(dbOf(uid).doc(sharedType(hid, UNKNOWN_GOLD)).set(goldType('chi')));
    }
    await assertSucceeds(dbOf(VIEWER).doc(sharedType(hid, SJC)).get());
    await assertFails(dbOf(OUTSIDER).doc(sharedType(hid, SJC)).get());
  });

  it('refuses a bad unit, kind, label, price, keys and code', async () => {
    const hid = await household('type-bad');
    const db = dbOf(OWNER);
    const bad = (extra: Record<string, unknown>, code = UNKNOWN_GOLD, unit = 'chi'): Promise<void> =>
      db.doc(sharedType(hid, code)).set(goldType(unit, extra));
    await assertFails(bad({}, UNKNOWN_GOLD, 'luong'));
    await assertFails(bad({}, UNKNOWN_GOLD, 'CHI'));
    await assertFails(bad({ kind: 'iso' }));
    await assertFails(bad({ label: '' }));
    await assertFails(bad({ label: '   ' }));
    await assertFails(bad({ label: 'x'.repeat(41) }));
    await assertFails(bad({ label: 5 }));
    for (const price of [7000000, null, '', '0', '0.0', '-1', '1e3', '1,5', '1.', '.5', '1.12345678901']) {
      await assertFails(bad({ fx_to_main: price }));
    }
    await assertFails(bad({ rate_source: 'guess' }));
    await assertFails(bad({ extra: 1 }));
    await assertFails(bad({ server_updated_at: Timestamp.fromMillis(5) }));
    await assertFails(db.doc(sharedType(hid, 'XAU-CHI-018f1b6e-7c3a-4d2b-9a4e-0123456789ab')).set(goldType('chi')));
    await assertFails(db.doc(sharedType(hid, 'XAU-OUNCE-018f1b6e-7c3a-7d2b-9a4e-0123456789ab')).set(goldType('chi')));
    await assertSucceeds(bad({ label: 'x'.repeat(40), rate_source: 'market', rate_source_at: ago(0) }));
  });

  it('the owner edits label, price and source; kind and unit never change', async () => {
    const hid = await household('type-edit');
    const db = dbOf(OWNER);
    const ref = db.doc(sharedType(hid, SJC));
    await assertSucceeds(
      ref.update({ label: 'SJC 9999', fx_to_main: '7100000', rate_source: 'market', rate_source_at: ago(0), server_updated_at: serverTimestamp() }),
    );
    await assertFails(ref.update({ unit: 'luong', server_updated_at: serverTimestamp() }));
    await assertFails(ref.update({ kind: 'iso', server_updated_at: serverTimestamp() }));
    await assertFails(ref.update({ label: 'x'.repeat(41), server_updated_at: serverTimestamp() }));
    await assertFails(ref.update({ fx_to_main: '0', server_updated_at: serverTimestamp() }));
    await assertFails(ref.update({ extra: 1, server_updated_at: serverTimestamp() }));
    await assertFails(dbOf(EDITOR).doc(sharedType(hid, SJC)).update({ label: 'Hack', server_updated_at: serverTimestamp() }));
  });

  it('nobody deletes a gold type', async () => {
    const hid = await household('type-delete');
    await assertFails(dbOf(OWNER).doc(sharedType(hid, SJC)).delete());
  });

  it('ISO secondary currencies still work', async () => {
    const hid = await household('type-iso');
    await assertSucceeds(
      dbOf(OWNER).doc(sharedType(hid, 'USD')).set({ fx_to_main: '25000', server_updated_at: serverTimestamp() }),
    );
  });
});

describe('private gold types (Story 16.1)', () => {
  it('the holder, an owner or writer of the zone, creates, edits and reads', async () => {
    const hid = await household('private-type');
    const db = dbOf(EDITOR);
    const path = `${zoneOf(hid, EDITOR)}/currencies/${UNKNOWN_GOLD}`;
    await assertSucceeds(db.doc(path).set(goldType('chi')));
    await assertSucceeds(db.doc(path).update({ fx_to_main: '8000000', server_updated_at: serverTimestamp() }));
    await assertFails(db.doc(path).update({ unit: 'gram', server_updated_at: serverTimestamp() }));
    await assertSucceeds(db.doc(path).get());
    await assertSucceeds(dbOf(OWNER).doc(`${zoneOf(hid, OWNER)}/currencies/${UNKNOWN_GOLD}`).set(goldType('chi')));
  });

  it('nobody else reads or writes it, the owner of the household included', async () => {
    const hid = await household('private-type-others');
    const path = `${zoneOf(hid, EDITOR)}/currencies/${PRIVATE_GOLD}`;
    for (const uid of [OWNER, VIEWER, OUTSIDER]) {
      await assertFails(dbOf(uid).doc(path).get());
      await assertFails(dbOf(uid).doc(path).set(goldType('gram')));
    }
  });

  it('a viewer cannot create one in their own zone', async () => {
    const hid = await household('private-type-viewer');
    await assertFails(dbOf(VIEWER).doc(`${zoneOf(hid, VIEWER)}/currencies/${UNKNOWN_GOLD}`).set(goldType('chi')));
  });

  it('only gold codes with the same checks, and no delete', async () => {
    const hid = await household('private-type-bad');
    const db = dbOf(EDITOR);
    const zone = zoneOf(hid, EDITOR);
    await assertFails(db.doc(`${zone}/currencies/USD`).set({ fx_to_main: '25000', server_updated_at: serverTimestamp() }));
    await assertFails(db.doc(`${zone}/currencies/${UNKNOWN_GOLD}`).set(goldType('gram')));
    await assertFails(db.doc(`${zone}/currencies/${UNKNOWN_GOLD}`).set(goldType('chi', { label: 'x'.repeat(41) })));
    await assertFails(db.doc(`${zone}/currencies/${UNKNOWN_GOLD}`).set(goldType('chi', { fx_to_main: '0' })));
    await assertFails(db.doc(`${zone}/currencies/${UNKNOWN_GOLD}`).set(goldType('chi', { extra: 1 })));
    await assertFails(db.doc(`${zone}/currencies/${PRIVATE_GOLD}`).delete());
  });
});

describe('gold codes in the shared book (Story 16.1)', () => {
  it('a transaction in a Household gold type is accepted; unknown and private codes are refused', async () => {
    const hid = await household('shared-tx');
    const db = dbOf(OWNER);
    const path = (id: string): string => `households/${hid}/transactions/${id}`;
    await assertSucceeds(db.doc(path('a')).set(newExpense('a', OWNER)));
    await assertSucceeds(db.doc(path('b')).set(newExpense('b', OWNER, { currency: LUONG })));
    await assertFails(db.doc(path('c')).set(newExpense('c', OWNER, { currency: UNKNOWN_GOLD })));
    await assertFails(db.doc(path('d')).set(newExpense('d', OWNER, { currency: PRIVATE_GOLD })));
    await assertFails(db.doc(path('e')).set(newExpense('e', OWNER, { currency: 'xau-chi' })));
    await assertSucceeds(db.doc(path('f')).set(newExpense('f', OWNER, { currency: 'USD' })));
  });

  it('a transfer between money and gold carries the gold code, to_amount and to_fx_to_main', async () => {
    const hid = await household('shared-transfer');
    const db = dbOf(OWNER);
    const transfer = (id: string, extra: Record<string, unknown>): Promise<void> =>
      db.doc(`households/${hid}/transactions/${id}`).set(
        newExpense(id, OWNER, {
          kind: 'transfer',
          currency: 'VND',
          amount: 70000000,
          fx_to_main: null,
          to_account_id: ACCOUNT_B,
          category_id: null,
          to_amount: 1000,
          to_currency: SJC,
          to_fx_to_main: '7000000',
          ...extra,
        }),
      );
    await assertSucceeds(transfer('a', {}));
    await assertFails(transfer('b', { to_currency: UNKNOWN_GOLD }));
    await assertFails(transfer('c', { to_currency: PRIVATE_GOLD }));
  });

  it('a gold account and a template, a rule and a plan in gold follow the same check', async () => {
    const hid = await household('shared-others');
    const db = dbOf(OWNER);
    await assertSucceeds(db.doc(`households/${hid}/accounts/g1`).set(newAccount('g1', OWNER, { type: 'gold', currency: SJC })));
    await assertFails(db.doc(`households/${hid}/accounts/g2`).set(newAccount('g2', OWNER, { type: 'gold', currency: UNKNOWN_GOLD })));
    await assertFails(db.doc(`households/${hid}/accounts/g3`).set(newAccount('g3', OWNER, { type: 'gold', currency: 'VND' })));
    await assertFails(db.doc(`households/${hid}/accounts/g4`).set(newAccount('g4', OWNER, { type: 'bank', currency: PRIVATE_GOLD })));
    await assertSucceeds(db.doc(`households/${hid}/accounts/g5`).set(newAccount('g5', OWNER, { type: 'bank', currency: 'USD' })));
    await assertSucceeds(dbOf(EDITOR).doc(`households/${hid}/templates/t1`).set(newTemplate('t1', EDITOR)));
    await assertFails(
      dbOf(EDITOR).doc(`households/${hid}/templates/t2`).set(newTemplate('t2', EDITOR, { currency: UNKNOWN_GOLD })),
    );
    await assertSucceeds(dbOf(EDITOR).doc(`households/${hid}/recurring_rules/r1`).set(newRule('r1', EDITOR)));
    await assertFails(
      dbOf(EDITOR).doc(`households/${hid}/recurring_rules/r2`).set(newRule('r2', EDITOR, { currency: PRIVATE_GOLD })),
    );
  });

  it('a gold type created in the same batch counts', async () => {
    const hid = await household('shared-batch');
    const db = dbOf(OWNER);
    const batch = db.batch();
    batch.set(db.doc(sharedType(hid, UNKNOWN_GOLD)), goldType('chi'));
    batch.set(db.doc(`households/${hid}/accounts/g1`), newAccount('g1', OWNER, { type: 'gold', currency: UNKNOWN_GOLD }));
    await assertSucceeds(batch.commit());
  });
});

describe('gold codes in a private zone (Story 16.1)', () => {
  it('a private fund in a Household or the holder’s private gold type is accepted', async () => {
    const hid = await household('zone-fund');
    const db = dbOf(EDITOR);
    const zone = zoneOf(hid, EDITOR);
    await assertSucceeds(db.doc(`${zone}/accounts/f1`).set(newAccount('f1', EDITOR, { type: 'fund', currency: SJC })));
    await assertSucceeds(db.doc(`${zone}/accounts/f2`).set(newAccount('f2', EDITOR, { type: 'fund', currency: PRIVATE_GOLD })));
    await assertFails(db.doc(`${zone}/accounts/f3`).set(newAccount('f3', EDITOR, { type: 'fund', currency: UNKNOWN_GOLD })));
    await assertSucceeds(db.doc(`${zone}/accounts/f4`).set(newAccount('f4', EDITOR, { type: 'fund', currency: 'USD' })));
  });

  it('refuses a gold account in a private zone and a gold code on another type', async () => {
    const hid = await household('zone-gold-account');
    const db = dbOf(EDITOR);
    const zone = zoneOf(hid, EDITOR);
    await assertFails(db.doc(`${zone}/accounts/a1`).set(newAccount('a1', EDITOR, { type: 'gold', currency: SJC })));
    await assertFails(db.doc(`${zone}/accounts/a2`).set(newAccount('a2', EDITOR, { type: 'bank', currency: SJC })));
    await assertSucceeds(db.doc(`${zone}/accounts/a3`).set(newAccount('a3', EDITOR, { type: 'bank', currency: 'VND' })));
  });

  it('another member’s private gold type does not count', async () => {
    const hid = await household('zone-other');
    const db = dbOf(OWNER);
    await assertFails(
      db.doc(`${zoneOf(hid, OWNER)}/accounts/f1`).set(newAccount('f1', OWNER, { type: 'fund', currency: PRIVATE_GOLD })),
    );
  });

  it('a private transaction, template and rule in gold follow the same check', async () => {
    const hid = await household('zone-tx');
    const db = dbOf(EDITOR);
    const zone = zoneOf(hid, EDITOR);
    await assertSucceeds(db.doc(`${zone}/transactions/a`).set(newExpense('a', EDITOR, { account_id: FUND })));
    await assertSucceeds(
      db.doc(`${zone}/transactions/b`).set(newExpense('b', EDITOR, { account_id: FUND, currency: PRIVATE_GOLD })),
    );
    await assertFails(
      db.doc(`${zone}/transactions/c`).set(newExpense('c', EDITOR, { account_id: FUND, currency: UNKNOWN_GOLD })),
    );
    await assertSucceeds(
      db.doc(`${zone}/templates/t1`).set(newTemplate('t1', EDITOR, { account_id: FUND, currency: PRIVATE_GOLD })),
    );
    await assertFails(
      db.doc(`${zone}/templates/t2`).set(newTemplate('t2', EDITOR, { account_id: FUND, currency: UNKNOWN_GOLD })),
    );
    await assertSucceeds(
      db.doc(`${zone}/recurring_rules/r1`).set(newRule('r1', EDITOR, { account_id: FUND, currency: PRIVATE_GOLD })),
    );
    await assertFails(
      db.doc(`${zone}/recurring_rules/r2`).set(newRule('r2', EDITOR, { account_id: FUND, currency: UNKNOWN_GOLD })),
    );
  });

  it('the shared book never accepts the private code', async () => {
    const hid = await household('zone-leak');
    await assertFails(
      dbOf(EDITOR).doc(`households/${hid}/transactions/x`).set(newExpense('x', EDITOR, { currency: PRIVATE_GOLD })),
    );
  });
});

describe('private_receiving_currency stays an ISO code (Story 16.1)', () => {
  it('refuses a gold code', async () => {
    const hid = await household('receiving');
    await assertFails(
      dbOf(EDITOR)
        .doc(`households/${hid}/members/${EDITOR}`)
        .update({ private_receiving_currency: SJC, server_updated_at: serverTimestamp() }),
    );
  });
});

describe('gold stays out of budgets, events and guests; plans take it (Story 16.1)', () => {
  const batchPlan = async (hid: string, currency: string): Promise<void> => {
    const db = dbOf(OWNER);
    const batch = db.batch();
    batch.set(db.doc(`households/${hid}/transactions/tx-1`), newExpense('tx-1', OWNER, { currency: 'VND', fx_to_main: null }));
    batch.set(db.doc(`households/${hid}/installment_plans/plan-1`), {
      id: 'plan-1',
      transaction_id: 'tx-1',
      card_account_id: ACCOUNT_A,
      n: 6,
      start_cycle: '2027-03-20',
      part_amount: 2000,
      currency,
      deleted_at: null,
      created_by: OWNER,
      created_at: ago(0),
      ...stamp('create', OWNER),
    });
    await batch.commit();
  };

  it('an installment plan accepts a Household gold code and refuses an unknown one', async () => {
    await assertSucceeds(batchPlan(await household('plan-ok'), SJC));
    await assertFails(batchPlan(await household('plan-unknown'), UNKNOWN_GOLD));
    await assertSucceeds(batchPlan(await household('plan-iso'), 'VND'));
  });

  it('a budget refuses a gold code, and takes USD', async () => {
    const hid = await household('budget');
    const budget = (id: string, currency: string): Record<string, unknown> => ({
      id,
      category_id: ROLE_CATEGORY_ID,
      period_label: '2026-12',
      amount: 5000000,
      currency,
      deleted_at: null,
      created_by: OWNER,
      created_at: ago(0),
      ...stamp('create', OWNER),
    });
    await assertFails(dbOf(OWNER).doc(`households/${hid}/budgets/b1`).set(budget('b1', SJC)));
    await assertSucceeds(dbOf(OWNER).doc(`households/${hid}/budgets/b2`).set(budget('b2', 'USD')));
  });

  it('an event budget and a guest gift refuse a gold code, and take USD', async () => {
    const hid = await household('event');
    const event = (id: string, currency: string): Record<string, unknown> => ({
      id,
      event_type: 'wedding',
      event_type_label: null,
      name: 'Đám cưới',
      starts_on: '2026-12-20',
      ends_on: null,
      venue: '',
      vendor_notes: '',
      notes: '',
      budget_amount: 1000,
      currency,
      budget_items: [],
      status: 'planned',
      deleted_at: null,
      created_by: OWNER,
      created_at: ago(0),
      ...stamp('create', OWNER),
    });
    await assertFails(dbOf(OWNER).doc(`households/${hid}/events/e1`).set(event('e1', SJC)));
    await assertSucceeds(dbOf(OWNER).doc(`households/${hid}/events/e2`).set(event('e2', 'USD')));
    const guest = (id: string, currency: string): Record<string, unknown> => ({
      id,
      event_id: 'e2',
      name: 'Chú Ba',
      relation: '',
      gift_amount: 1000,
      currency,
      companions: 0,
      attendance: 'yes',
      gift_via: 'cash',
      gift_in_kind: null,
      note: '',
      import_batch_id: null,
      deleted_at: null,
      created_by: OWNER,
      created_at: ago(0),
      ...stamp('create', OWNER),
    });
    await assertFails(dbOf(OWNER).doc(`households/${hid}/event_guests/g1`).set(guest('g1', SJC)));
    await assertSucceeds(dbOf(OWNER).doc(`households/${hid}/event_guests/g2`).set(guest('g2', 'USD')));
  });

  it('a guest gift gold takes both fields or neither, a whole quantity above 0 and a Household gold type', async () => {
    const hid = await household('guest-gold');
    const guest = (id: string, extra: Record<string, unknown>): Record<string, unknown> => ({
      id,
      event_id: 'e2',
      name: 'Chú Ba',
      relation: '',
      gift_amount: 0,
      currency: 'VND',
      companions: 0,
      attendance: 'yes',
      gift_via: null,
      gift_in_kind: null,
      note: '',
      import_batch_id: null,
      deleted_at: null,
      created_by: OWNER,
      created_at: ago(0),
      ...stamp('create', OWNER),
      ...extra,
    });
    const path = (id: string): string => `households/${hid}/event_guests/${id}`;
    const db = dbOf(OWNER);
    await assertSucceeds(db.doc(path('ok')).set(guest('ok', { gift_gold_amount: 200, gift_gold_currency: SJC })));
    await assertSucceeds(db.doc(path('ok2')).set(guest('ok2', { gift_gold_amount: 1, gift_gold_currency: LUONG })));
    await assertSucceeds(db.doc(path('none')).set(guest('none', {})));
    await assertSucceeds(
      db.doc(path('nulls')).set(guest('nulls', { gift_gold_amount: null, gift_gold_currency: null })),
    );
    // An update clears them.
    await assertSucceeds(
      db.doc(path('ok')).update({ gift_gold_amount: null, gift_gold_currency: null, ...stamp('update', OWNER) }),
    );
    const refused: [string, Record<string, unknown>][] = [
      ['fraction', { gift_gold_amount: 1.5, gift_gold_currency: SJC }],
      ['zero', { gift_gold_amount: 0, gift_gold_currency: SJC }],
      ['negative', { gift_gold_amount: -1, gift_gold_currency: SJC }],
      ['string', { gift_gold_amount: '2', gift_gold_currency: SJC }],
      ['too-big', { gift_gold_amount: 9007199254740992, gift_gold_currency: SJC }],
      ['amount-only', { gift_gold_amount: 2 }],
      ['currency-only', { gift_gold_currency: SJC }],
      ['amount-null-currency', { gift_gold_amount: null, gift_gold_currency: SJC }],
      ['iso', { gift_gold_amount: 2, gift_gold_currency: 'USD' }],
      ['unknown-type', { gift_gold_amount: 2, gift_gold_currency: UNKNOWN_GOLD }],
      ['private-type', { gift_gold_amount: 2, gift_gold_currency: PRIVATE_GOLD }],
    ];
    for (const [name, extra] of refused) {
      await assertFails(db.doc(path(`bad-${name}`)).set(guest(`bad-${name}`, extra)));
    }
  });

  it('XAU alone is not a currency', async () => {
    const hid = await household('xau');
    const db = dbOf(OWNER);
    await assertFails(db.doc(`households/${hid}/transactions/x1`).set(newExpense('x1', OWNER, { currency: 'XAU' })));
    await assertSucceeds(db.doc(`households/${hid}/transactions/x2`).set(newExpense('x2', OWNER, { currency: 'USD' })));
  });
});

describe('private gold funds and private gold types (Story 16.2)', () => {
  const LOCKED = ROLE_UIDS.locked_editor;
  const LEFT = ROLE_UIDS.left;
  const REMOVED = ROLE_UIDS.removed;

  it('the holder creates, edits and reads a gold fund and its gold transactions', async () => {
    const hid = await household('p2-fund');
    for (const uid of [OWNER, EDITOR]) {
      const db = dbOf(uid);
      const zone = zoneOf(hid, uid);
      const fund = `gf-${uid}`;
      const code = uid === EDITOR ? PRIVATE_GOLD : SJC;
      await assertSucceeds(db.doc(`${zone}/accounts/${fund}`).set(newAccount(fund, uid, { type: 'fund', currency: code })));
      await assertSucceeds(db.doc(`${zone}/accounts/${fund}`).update({ name: 'Vàng của tôi', ...stamp('update', uid) }));
      await assertSucceeds(db.doc(`${zone}/accounts/${fund}`).get());
      await assertSucceeds(
        db.doc(`${zone}/transactions/t-${uid}`).set(newExpense(`t-${uid}`, uid, { account_id: fund, currency: code })),
      );
    }
  });

  it('the owner of the household, other members, outsiders and ended memberships neither read nor write it', async () => {
    const hid = await household('p2-fund-others', async (admin, id) => {
      await admin
        .doc(`${zoneOf(id, EDITOR)}/accounts/gf`)
        .set({ ...newAccount('gf', EDITOR, { type: 'fund', currency: PRIVATE_GOLD }), ...stored('create', EDITOR) });
      await admin.doc(`${zoneOf(id, EDITOR)}/transactions/gt`).set({
        ...newExpense('gt', EDITOR, { account_id: 'gf', currency: PRIVATE_GOLD }),
        ...stored('create', EDITOR),
      });
    });
    for (const uid of [OWNER, VIEWER, OUTSIDER, LEFT, REMOVED]) {
      const db = dbOf(uid);
      const zone = zoneOf(hid, EDITOR);
      await assertFails(db.doc(`${zone}/accounts/gf`).get());
      await assertFails(db.doc(`${zone}/transactions/gt`).get());
      await assertFails(db.doc(`${zone}/accounts/gf`).update({ name: 'x', ...stamp('update', uid) }));
      await assertFails(db.doc(`${zone}/accounts/gf2`).set(newAccount('gf2', uid, { type: 'fund', currency: PRIVATE_GOLD })));
    }
  });

  it('a viewer and a suspended writer create no gold fund and no private gold type', async () => {
    const hid = await household('p2-nocreate');
    for (const uid of [VIEWER, LOCKED]) {
      const zone = zoneOf(hid, uid);
      await assertFails(dbOf(uid).doc(`${zone}/accounts/gf`).set(newAccount('gf', uid, { type: 'fund', currency: SJC })));
      await assertFails(dbOf(uid).doc(`${zone}/currencies/${UNKNOWN_GOLD}`).set(goldType('chi')));
    }
  });

  it('a private gold type takes only a well-formed gold code, a matching unit and its own fields', async () => {
    const hid = await household('p2-type-fields');
    const db = dbOf(EDITOR);
    const zone = zoneOf(hid, EDITOR);
    const path = (code: string): string => `${zone}/currencies/${code}`;
    // An ISO code, a code that is not v7, a unit that differs from the code.
    await assertFails(db.doc(path('VND')).set(goldType('chi')));
    await assertFails(db.doc(path('XAU-CHI-not-a-uuid')).set(goldType('chi')));
    await assertFails(db.doc(path(UNKNOWN_GOLD)).set(goldType('luong')));
    // Price: not a decimal, negative, zero.
    for (const price of ['abc', '-5', '1e3', '0', '0.0', '']) {
      await assertFails(db.doc(path(UNKNOWN_GOLD)).set(goldType('chi', { fx_to_main: price })));
    }
    // An unknown field, a wrong kind.
    await assertFails(db.doc(path(UNKNOWN_GOLD)).set(goldType('chi', { extra: 1 })));
    await assertFails(db.doc(path(UNKNOWN_GOLD)).set(goldType('chi', { kind: 'currency' })));
    // The same type created right.
    await assertSucceeds(db.doc(path(UNKNOWN_GOLD)).set(goldType('chi')));
    // Kind and unit never change; the label stays within 40 characters.
    await assertFails(db.doc(path(UNKNOWN_GOLD)).update({ kind: 'currency', server_updated_at: serverTimestamp() }));
    await assertFails(db.doc(path(UNKNOWN_GOLD)).update({ unit: 'gram', server_updated_at: serverTimestamp() }));
    await assertFails(db.doc(path(UNKNOWN_GOLD)).update({ label: 'x'.repeat(41), server_updated_at: serverTimestamp() }));
    await assertSucceeds(db.doc(path(UNKNOWN_GOLD)).update({ label: 'Nhẫn', server_updated_at: serverTimestamp() }));
    await assertFails(db.doc(path(UNKNOWN_GOLD)).delete());
  });

  it('members/{uid}.private_receiving_currency never holds a gold code', async () => {
    const hid = await household('p2-receiving');
    for (const code of [SJC, PRIVATE_GOLD]) {
      await assertFails(
        dbOf(EDITOR)
          .doc(`households/${hid}/members/${EDITOR}`)
          .update({ private_receiving_currency: code, server_updated_at: serverTimestamp() }),
      );
    }
  });

  it('a shared transfer into a private gold fund carries the pf: alias only; the gold code, amount and price live in the transfer side', async () => {
    const hid = await household('p2-pf-transfer', async (admin, id) => {
      await admin
        .doc(`${zoneOf(id, EDITOR)}/accounts/gf`)
        .set({ ...newAccount('gf', EDITOR, { type: 'fund', currency: PRIVATE_GOLD }), ...stored('create', EDITOR) });
    });
    const db = dbOf(EDITOR);
    const alias = `pf:${membershipIdOf(EDITOR)}`;
    const writeId = `w-pf-gold-${++writeCount}`;
    const protocol = { ...stamp('create', EDITOR), write_id: writeId };
    const batch = db.batch();
    batch.set(db.doc(`households/${hid}/transactions/tx-g`), {
      ...newExpense('tx-g', EDITOR, {
        kind: 'transfer',
        category_id: null,
        account_id: ACCOUNT_A,
        to_account_id: alias,
        amount: 17040000,
        currency: 'VND',
        fx_to_main: null,
      }),
      ...protocol,
    });
    batch.set(db.doc(`${zoneOf(hid, EDITOR)}/transfer_sides/tx-g`), {
      id: 'tx-g',
      side: 'dest',
      fund_id: 'gf',
      to_amount: 200,
      to_currency: PRIVATE_GOLD,
      to_fx_to_main: '2000000',
      created_by: EDITOR,
      created_at: ago(0),
      ...protocol,
    });
    await assertSucceeds(batch.commit());
  });

  it('the shared transfer document never names the private gold type or a real private fund', async () => {
    const hid = await household('p2-pf-leak', async (admin, id) => {
      await admin
        .doc(`${zoneOf(id, EDITOR)}/accounts/gf`)
        .set({ ...newAccount('gf', EDITOR, { type: 'fund', currency: PRIVATE_GOLD }), ...stored('create', EDITOR) });
    });
    const db = dbOf(EDITOR);
    const base = (id: string, extra: Record<string, unknown>): Record<string, unknown> =>
      newExpense(id, EDITOR, {
        kind: 'transfer',
        category_id: null,
        account_id: ACCOUNT_A,
        amount: 17040000,
        currency: 'VND',
        fx_to_main: null,
        ...extra,
      });
    const path = (id: string): string => `households/${hid}/transactions/${id}`;
    // The private gold code as the destination currency of a shared document.
    await assertFails(
      db.doc(path('l1')).set(
        base('l1', {
          to_account_id: `pf:${membershipIdOf(EDITOR)}`,
          to_amount: 200,
          to_currency: PRIVATE_GOLD,
          to_fx_to_main: '2000000',
        }),
      ),
    );
    // The real ID of the fund instead of the alias.
    await assertFails(db.doc(path('l2')).set(base('l2', { to_account_id: 'gf' })));
    // A private gold fund as the source of a shared transfer.
    await assertFails(
      db.doc(path('l3')).set(
        base('l3', { account_id: `pf:${membershipIdOf(EDITOR)}`, to_account_id: ACCOUNT_B, currency: PRIVATE_GOLD }),
      ),
    );
  });
});
