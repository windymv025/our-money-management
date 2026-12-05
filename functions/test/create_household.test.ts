// Tests of the `createHousehold` Command (Story 2.1) on the Firestore
// Emulator, called through firebase-functions-test like the other Command
// tests.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp, type DocumentData } from 'firebase-admin/firestore';
import type { CallableRequest } from 'firebase-functions/https';
import functionsTest from 'firebase-functions-test';
import { v4 as uuidv4, v7 as uuidv7, validate as uuidValidate, version as uuidVersion } from 'uuid';

import { AUDIT_LOG_COLLECTION } from '../src/command/audit_log.ts';
import { commandLog } from '../src/command/logger.ts';
import {
  createHousehold,
  displayNameOf,
  parseCreateHouseholdRequest,
} from '../src/commands/create_household.ts';
import { defaultCategories } from '../src/commands/default_categories.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callCreateHousehold = testEnv.wrap(createHousehold);

const VI_EXPENSE = [
  'Ăn uống',
  'Xã giao',
  'Thú cưng',
  'Đi lại',
  'Văn hoá',
  'Nhà cửa',
  'Quần áo',
  'Làm đẹp',
  'Sức khoẻ',
  'Giáo dục',
  'Quà tặng',
  'Khác',
  'Phí',
];
const VI_INCOME = ['Trợ cấp', 'Lương', 'Tiền lặt vặt', 'Thưởng', 'Khác'];
const EN_EXPENSE = [
  'Food',
  'Social Life',
  'Pets',
  'Transport',
  'Culture',
  'Household',
  'Apparel',
  'Beauty',
  'Health',
  'Education',
  'Gift',
  'Other',
  'Fee',
];
const EN_INCOME = ['Allowance', 'Salary', 'Petty cash', 'Bonus', 'Other'];

function request(data: unknown, uid?: string, name?: unknown): CallableRequest {
  const token: Record<string, unknown> = { uid };
  if (name !== undefined) token.name = name;
  const auth = uid === undefined ? undefined : { uid, token, rawToken: 'test-token' };
  return { data, auth, rawRequest: {}, acceptsStreaming: false } as unknown as CallableRequest;
}

function payload(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    household_id: uuidv7(),
    name: 'Nhà Minh',
    period_start_day: 5,
    main_currency: 'VND',
    locale: 'vi',
    ...overrides,
  };
}

function newUid(): string {
  return `user-${uuidv7()}`;
}

function householdDoc(hid: string) {
  return getFirestore().collection('households').doc(hid);
}

async function documentsOf(hid: string, collection: string): Promise<DocumentData[]> {
  const snapshot = await householdDoc(hid).collection(collection).get();
  return snapshot.docs.map((doc) => ({ ...doc.data(), __id: doc.id }));
}

async function categoriesOf(hid: string): Promise<DocumentData[]> {
  const categories = await documentsOf(hid, 'categories');
  return categories.sort((a, b) =>
    a.kind === b.kind ? (a.sort_order as number) - (b.sort_order as number) : a.kind === 'expense' ? -1 : 1,
  );
}

async function auditRowsOf(uid: string): Promise<DocumentData[]> {
  const snapshot = await getFirestore().collection(AUDIT_LOG_COLLECTION).where('uid', '==', uid).get();
  return snapshot.docs.map((doc) => doc.data());
}

function assertUuidV7(id: unknown): void {
  assert.ok(typeof id === 'string' && uuidValidate(id) && uuidVersion(id) === 7, `not a UUID v7: ${String(id)}`);
}

function withoutId(data: DocumentData): DocumentData {
  const copy = { ...data };
  delete copy.__id;
  return copy;
}

async function assertNothingWritten(hid: string): Promise<void> {
  assert.equal((await householdDoc(hid).get()).exists, false);
  for (const collection of ['members', 'memberships', 'settings', 'categories']) {
    assert.equal((await documentsOf(hid, collection)).length, 0, collection);
  }
}

describe('createHousehold', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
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

  describe('a valid call', () => {
    it('creates the household, owner, membership, settings and Vietnamese categories', async () => {
      const uid = newUid();
      const data = payload({ name: '  Nhà Minh  ' });
      const hid = data.household_id as string;

      const response = (await callCreateHousehold(request(data, uid, 'Minh'))) as {
        household_id: string;
        membership_id: string;
      };

      assert.deepEqual(Object.keys(response).sort(), ['household_id', 'membership_id']);
      assert.equal(response.household_id, hid);
      assertUuidV7(response.membership_id);

      const household = (await householdDoc(hid).get()).data()!;
      assert.deepEqual(Object.keys(household).sort(), [
        'created_at',
        'created_by',
        'deleted_at',
        'id',
        'name',
        'owner_uid',
        'schema_version',
        'server_updated_at',
      ]);
      assert.equal(household.id, hid);
      assert.equal(household.name, 'Nhà Minh');
      assert.equal(household.owner_uid, uid);
      assert.equal(household.created_by, uid);
      assert.equal(household.deleted_at, null);
      assert.equal(household.schema_version, 1);
      assert.ok(household.created_at instanceof Timestamp);

      const members = await documentsOf(hid, 'members');
      assert.equal(members.length, 1);
      const member = members[0]!;
      assert.equal(member.__id, uid);
      assert.deepEqual(Object.keys(withoutId(member)).sort(), [
        'display_name',
        'is_child',
        'joined_at',
        'membership_id',
        'role',
        'server_updated_at',
        'status',
        'uid',
        'write_locked',
      ]);
      assert.equal(member.uid, uid);
      assert.equal(member.role, 'owner');
      assert.equal(member.status, 'active');
      assert.equal(member.membership_id, response.membership_id);
      assert.equal(member.write_locked, false);
      assert.equal(member.is_child, false);
      assert.equal(member.display_name, 'Minh');
      assert.ok(member.joined_at instanceof Timestamp);

      const memberships = await documentsOf(hid, 'memberships');
      assert.equal(memberships.length, 1);
      const membership = memberships[0]!;
      assert.equal(membership.__id, response.membership_id);
      assert.deepEqual(Object.keys(withoutId(membership)).sort(), [
        'created_at',
        'id',
        'server_updated_at',
        'status',
        'uid',
      ]);
      assert.equal(membership.id, response.membership_id);
      assert.equal(membership.uid, uid);
      assert.equal(membership.status, 'active');
      assert.ok(membership.created_at instanceof Timestamp);

      const period = (await householdDoc(hid).collection('settings').doc('period').get()).data()!;
      assert.deepEqual(Object.keys(period).sort(), ['server_updated_at', 'start_day']);
      assert.equal(period.start_day, 5);
      const currency = (await householdDoc(hid).collection('settings').doc('currency').get()).data()!;
      assert.deepEqual(Object.keys(currency).sort(), ['main_currency', 'server_updated_at']);
      assert.equal(currency.main_currency, 'VND');
      assert.equal((await documentsOf(hid, 'settings')).length, 2);

      const categories = await categoriesOf(hid);
      assert.equal(categories.length, 18);
      const expense = categories.filter((c) => c.kind === 'expense');
      const income = categories.filter((c) => c.kind === 'income');
      assert.deepEqual(
        expense.map((c) => c.name as string),
        VI_EXPENSE,
      );
      assert.deepEqual(
        income.map((c) => c.name as string),
        VI_INCOME,
      );
      assert.deepEqual(
        expense.map((c) => c.sort_order as number),
        VI_EXPENSE.map((_, i) => i),
      );
      assert.deepEqual(
        income.map((c) => c.sort_order as number),
        VI_INCOME.map((_, i) => i),
      );
      assert.equal(expense[0]?.icon, 'fork-knife');
      assert.equal(income.find((c) => c.name === 'Lương')?.icon, 'money');
      for (const category of categories) {
        assert.deepEqual(Object.keys(withoutId(category)).sort(), [
          'created_at',
          'created_by',
          'deleted_at',
          'edited_at',
          'hidden',
          'icon',
          'id',
          'kind',
          'name',
          'parent_id',
          'schema_version',
          'server_updated_at',
          'sort_order',
          'updated_by',
          'write_id',
          'write_op',
        ]);
        assertUuidV7(category.id);
        assert.equal(category.id, category.__id);
        assert.match(String(category.icon), /^[a-z0-9-]{1,40}$/);
        assert.equal(category.parent_id, null);
        assert.equal(category.created_by, uid);
        assert.equal(category.deleted_at, null);
        assert.equal(category.schema_version, 1);
        assert.ok(category.created_at instanceof Timestamp);
        assert.ok(category.edited_at instanceof Timestamp);
        // A fixed past time, so any later client edit is newer.
        assert.equal(category.edited_at.toMillis(), 0);
        // The write protocol of AD-12, so the app's ledger sync reads it.
        assert.equal(category.hidden, false);
        assert.equal(category.write_op, 'create');
        assert.equal(category.updated_by, uid);
        assertUuidV7(category.write_id);
        assert.equal(category.write_id, categories[0]!.write_id);
      }

      for (const doc of [household, member, membership, period, currency, ...categories]) {
        assert.ok(doc.server_updated_at instanceof Timestamp, 'server_updated_at missing');
      }

      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, 1);
      const row = rows[0]!;
      assert.equal(row.command, 'createHousehold');
      assert.equal(row.result, 'succeeded');
      assert.equal(row.household_id, hid);
      const expectedIds = [
        hid,
        uid,
        response.membership_id,
        'period',
        'currency',
        ...categories.map((c) => c.id as string),
      ];
      assert.deepEqual([...(row.target_ids as string[])].sort(), expectedIds.sort());
      const text = JSON.stringify(row);
      for (const name of ['Nhà Minh', 'Minh"', ...VI_EXPENSE, ...VI_INCOME]) {
        assert.ok(!text.includes(name), `name in audit row: ${name}`);
      }
    });

    it('uses the English default categories for locale en', async () => {
      const uid = newUid();
      const data = payload({ locale: 'en', name: 'Our home', period_start_day: 1, main_currency: 'USD' });
      const hid = data.household_id as string;

      await callCreateHousehold(request(data, uid));

      const categories = await categoriesOf(hid);
      assert.equal(categories.length, 18);
      assert.deepEqual(
        categories.filter((c) => c.kind === 'expense').map((c) => c.name as string),
        EN_EXPENSE,
      );
      assert.deepEqual(
        categories.filter((c) => c.kind === 'income').map((c) => c.name as string),
        EN_INCOME,
      );
      const settings = householdDoc(hid).collection('settings');
      assert.equal((await settings.doc('period').get()).get('start_day'), 1);
      assert.equal((await settings.doc('currency').get()).get('main_currency'), 'USD');
    });

    it('accepts 50 code points, with Vietnamese letters and emoji, and day 28 in EUR', async () => {
      const uid = newUid();
      // 8 × 6 code points + 2: the emoji is one code point, two UTF-16 units.
      const fifty = `${'Nhà 🏠 '.repeat(8)}Ạẹ`;
      assert.equal([...fifty].length, 50);
      assert.ok(fifty.length > 50);
      const data = payload({ name: fifty, period_start_day: 28, main_currency: 'EUR' });

      await callCreateHousehold(request(data, uid));

      const household = (await householdDoc(data.household_id as string).get()).data()!;
      assert.equal(household.name, fifty);
    });

    for (const [label, tokenName, expected] of [
      ['no profile name', undefined, null],
      ['a blank profile name', '   ', null],
      ['a profile name that is not a string', 42, null],
      ['a long profile name', `  ${'Ạ'.repeat(60)}  `, 'Ạ'.repeat(50)],
    ] as const) {
      it(`stores display_name from ${label}`, async () => {
        const uid = newUid();
        const data = payload();

        await callCreateHousehold(request(data, uid, tokenName));

        const member = await householdDoc(data.household_id as string).collection('members').doc(uid).get();
        assert.equal(member.get('display_name'), expected);
      });
    }

    it('the default category data lists 13 expense then 5 income categories', () => {
      for (const locale of ['vi', 'en'] as const) {
        const kinds = defaultCategories(locale).map((c) => c.kind);
        assert.deepEqual(kinds, [...Array<string>(13).fill('expense'), ...Array<string>(5).fill('income')]);
      }
    });
  });

  describe('a repeated call with the same household_id', () => {
    it('by the owner returns the same IDs and writes no household document, only an audit row without target IDs', async () => {
      const uid = newUid();
      const data = payload();
      const hid = data.household_id as string;
      const first = (await callCreateHousehold(request(data, uid))) as { membership_id: string };
      const before = (await householdDoc(hid).get()).get('server_updated_at') as Timestamp;
      const categoriesBefore = (await categoriesOf(hid)).map((c) => c.id as string).sort();

      const second = (await callCreateHousehold(
        request({ ...data, name: 'Another name', locale: 'en' }, uid),
      )) as { household_id: string; membership_id: string };

      assert.deepEqual(second, { household_id: hid, membership_id: first.membership_id });
      const household = (await householdDoc(hid).get()).data()!;
      assert.equal(household.name, 'Nhà Minh');
      assert.ok((household.server_updated_at as Timestamp).isEqual(before));
      assert.deepEqual((await categoriesOf(hid)).map((c) => c.id as string).sort(), categoriesBefore);
      assert.equal((await documentsOf(hid, 'members')).length, 1);
      assert.equal((await documentsOf(hid, 'memberships')).length, 1);

      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, 2);
      const replay = rows.find((row) => (row.target_ids as string[]).length === 0)!;
      assert.equal(replay.result, 'succeeded');
      assert.equal(replay.household_id, hid);
    });
  });

  describe('a household_id that is not the caller’s', () => {
    async function seed(hid: string, member?: { uid: string; data: DocumentData }): Promise<void> {
      await householdDoc(hid).set({ id: hid, name: 'Nhà Lan', owner_uid: 'lan', deleted_at: null });
      if (member) await householdDoc(hid).collection('members').doc(member.uid).set(member.data);
    }

    const cases: [string, (uid: string) => DocumentData | undefined][] = [
      ['someone else’s household', () => undefined],
      ['a household where the caller is an editor', (uid) => ({ uid, role: 'editor', status: 'active', membership_id: 'm1' })],
      ['a household the caller left as owner', (uid) => ({ uid, role: 'owner', status: 'left', membership_id: 'm1' })],
    ];

    for (const [label, memberData] of cases) {
      it(`fails with already-exists for ${label} and writes nothing`, async () => {
        const uid = newUid();
        const data = payload();
        const hid = data.household_id as string;
        const member = memberData(uid);
        await seed(hid, member === undefined ? undefined : { uid, data: member });

        await assert.rejects(callCreateHousehold(request(data, uid)), { code: 'already-exists' });

        const household = (await householdDoc(hid).get()).data()!;
        assert.equal(household.name, 'Nhà Lan');
        assert.equal(household.owner_uid, 'lan');
        assert.equal((await documentsOf(hid, 'categories')).length, 0);
        assert.equal((await documentsOf(hid, 'memberships')).length, 0);
        assert.equal((await documentsOf(hid, 'settings')).length, 0);
        const rows = await auditRowsOf(uid);
        assert.equal(rows.length, 1);
        assert.equal(rows[0]!.result, 'failed');
        assert.equal(rows[0]!.failure_code, 'already-exists');
        assert.deepEqual(rows[0]!.target_ids, []);
        assert.ok(!JSON.stringify(rows[0]).includes('Nhà'));
      });
    }
  });

  describe('wrong data', () => {
    const withoutKey = (key: string) => {
      const data = payload();
      delete data[key];
      return data;
    };
    const cases: [string, unknown][] = [
      ['a UUID v4 household_id', payload({ household_id: uuidv4() })],
      ['an upper-case household_id', payload({ household_id: uuidv7().toUpperCase() })],
      ['a household_id that is not a UUID', payload({ household_id: 'h1' })],
      ['a household_id with a wrong variant', payload({ household_id: '0190a0b4-1c2d-7e3f-c123-456789abcdef' })],
      ['a household_id that is a number', payload({ household_id: 7 })],
      ['period_start_day 0', payload({ period_start_day: 0 })],
      ['period_start_day 29', payload({ period_start_day: 29 })],
      ['period_start_day 1.5', payload({ period_start_day: 1.5 })],
      ['period_start_day as a string', payload({ period_start_day: '5' })],
      ['main_currency JPY', payload({ main_currency: 'JPY' })],
      ['main_currency in lower case', payload({ main_currency: 'vnd' })],
      ['locale fr', payload({ locale: 'fr' })],
      ['an empty name', payload({ name: '' })],
      ['a name of spaces only', payload({ name: '   ' })],
      ['a name of 51 code points', payload({ name: 'Ạ'.repeat(51) })],
      ['a name that is not a string', payload({ name: 42 })],
      ['a missing key', withoutKey('locale')],
      ['an extra key', payload({ owner_uid: 'someone' })],
      ['an array', [payload()]],
      ['no data', null],
    ];

    for (const [label, data] of cases) {
      it(`refuses ${label} with invalid-argument and writes nothing`, async () => {
        const uid = newUid();

        await assert.rejects(callCreateHousehold(request(data, uid)), {
          code: 'invalid-argument',
          message: 'Invalid household request.',
        });

        const hid = (data as Record<string, unknown> | null)?.household_id;
        if (typeof hid === 'string') await assertNothingWritten(hid);
        const rows = await auditRowsOf(uid);
        assert.equal(rows.length, 1);
        assert.equal(rows[0]!.command, 'createHousehold');
        assert.equal(rows[0]!.result, 'failed');
        assert.equal(rows[0]!.failure_code, 'invalid-argument');
        assert.deepEqual(rows[0]!.target_ids, []);
        assert.ok(!('household_id' in rows[0]!));
      });
    }
  });

  describe('caller not signed in', () => {
    it('fails with unauthenticated and writes nothing', async () => {
      const data = payload();
      await assert.rejects(callCreateHousehold(request(data)), { code: 'unauthenticated' });
      await assertNothingWritten(data.household_id as string);
    });
  });

  describe('parseCreateHouseholdRequest', () => {
    it('returns the typed request with the name trimmed', () => {
      const hid = uuidv7();
      assert.deepEqual(parseCreateHouseholdRequest(payload({ household_id: hid, name: ' Nhà Minh ' })), {
        householdId: hid,
        name: 'Nhà Minh',
        periodStartDay: 5,
        mainCurrency: 'VND',
        locale: 'vi',
      });
    });

    it('never puts the request data into the error message', () => {
      assert.throws(
        () => parseCreateHouseholdRequest(payload({ name: 'secret'.repeat(20) })),
        (error: Error) => !error.message.includes('secret'),
      );
    });

    it('displayNameOf reads only a non-empty string name', () => {
      const auth = (name: unknown) =>
        ({ uid: 'u', token: { name }, rawToken: 't' }) as unknown as Parameters<typeof displayNameOf>[0];
      assert.equal(displayNameOf(auth(' Lan ')), 'Lan');
      assert.equal(displayNameOf(auth('')), null);
      assert.equal(displayNameOf(auth(undefined)), null);
    });
  });
});
