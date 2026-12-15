// Tests of the `recordConsent` Command (Story 1.6) on the Firestore Emulator,
// called through firebase-functions-test like the template tests.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp, type DocumentData } from 'firebase-admin/firestore';
import type { CallableRequest } from 'firebase-functions/https';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7, validate as uuidValidate, version as uuidVersion } from 'uuid';

import { AUDIT_LOG_COLLECTION } from '../src/command/audit_log.ts';
import { commandLog } from '../src/command/logger.ts';
import { seedHousehold, type SeededHousehold } from './support/members.ts';
import {
  CONSENTS_COLLECTION,
  currentPolicyVersion,
  DEFAULT_POLICY_VERSION,
  parseConsentRequest,
  recordConsent,
} from '../src/commands/record_consent.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callRecordConsent = testEnv.wrap(recordConsent);

const CONSENT_FIELDS = [
  'id',
  'uid',
  'purpose',
  'accepted',
  'policy_version',
  'locale',
  'platform',
  'app_version',
  'server_time',
  'server_updated_at',
];

function request(data: unknown, uid?: string): CallableRequest {
  const auth = uid === undefined ? undefined : { uid, token: { uid }, rawToken: 'test-token' };
  return { data, auth, rawRequest: {}, acceptsStreaming: false } as unknown as CallableRequest;
}

function payload(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    policy_version: 1,
    locale: 'vi',
    platform: 'android',
    app_version: '0.1.0+1',
    choices: { core: true, analytics: false, error_reports: true },
    ...overrides,
  };
}

function newUid(): string {
  return `user-${uuidv7()}`;
}

async function consentsOf(uid: string): Promise<DocumentData[]> {
  const snapshot = await getFirestore().collection(CONSENTS_COLLECTION).where('uid', '==', uid).get();
  return snapshot.docs.map((doc) => doc.data());
}

async function auditRowsOf(uid: string): Promise<DocumentData[]> {
  const snapshot = await getFirestore().collection(AUDIT_LOG_COLLECTION).where('uid', '==', uid).get();
  return snapshot.docs.map((doc) => doc.data());
}

async function setConfig(data: DocumentData | undefined): Promise<void> {
  const ref = getFirestore().doc('config/app');
  if (data === undefined) {
    await ref.delete();
  } else {
    await ref.set(data);
  }
}

describe('recordConsent', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
  });

  beforeEach(async () => {
    // Keep the structured logs out of the test output.
    mock.method(commandLog, 'write', () => {});
    await setConfig(undefined);
  });

  afterEach(async () => {
    mock.restoreAll();
    await setConfig(undefined);
  });

  after(() => {
    testEnv.cleanup();
  });

  describe('a valid call', () => {
    it('writes one record per purpose and audits only their IDs', async () => {
      const uid = newUid();

      const response = (await callRecordConsent(request(payload(), uid))) as { consent_ids: string[] };

      assert.equal(response.consent_ids.length, 3);
      for (const id of response.consent_ids) {
        assert.ok(uuidValidate(id) && uuidVersion(id) === 7, `not a UUID v7: ${id}`);
      }
      const records = await consentsOf(uid);
      assert.equal(records.length, 3);
      const byPurpose = new Map(records.map((record) => [record.purpose as string, record]));
      assert.deepEqual([...byPurpose.keys()].sort(), ['analytics', 'core', 'error_reports']);
      assert.equal(byPurpose.get('core')!.accepted, true);
      assert.equal(byPurpose.get('analytics')!.accepted, false);
      assert.equal(byPurpose.get('error_reports')!.accepted, true);
      for (const record of records) {
        assert.deepEqual(Object.keys(record).sort(), [...CONSENT_FIELDS].sort());
        assert.ok(response.consent_ids.includes(record.id as string));
        assert.equal(record.uid, uid);
        assert.equal(record.policy_version, 1);
        assert.equal(record.locale, 'vi');
        assert.equal(record.platform, 'android');
        assert.equal(record.app_version, '0.1.0+1');
        assert.ok(record.server_time instanceof Timestamp);
        assert.ok(record.server_updated_at instanceof Timestamp);
      }

      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, 1);
      const row = rows[0]!;
      assert.equal(row.command, 'recordConsent');
      assert.equal(row.result, 'succeeded');
      assert.deepEqual([...(row.target_ids as string[])].sort(), [...response.consent_ids].sort());
      const text = JSON.stringify(row);
      assert.ok(!text.includes('0.1.0+1'), `app_version in audit row: ${text}`);
      assert.ok(!text.includes('"vi"'), `locale in audit row: ${text}`);
      assert.ok(!('locale' in row) && !('app_version' in row));
    });

    it('keeps the record document ID in its id field', async () => {
      const uid = newUid();

      await callRecordConsent(request(payload({ locale: 'en', platform: 'web' }), uid));

      const snapshot = await getFirestore().collection(CONSENTS_COLLECTION).where('uid', '==', uid).get();
      for (const doc of snapshot.docs) {
        assert.equal(doc.get('id'), doc.id);
        assert.equal(doc.get('locale'), 'en');
        assert.equal(doc.get('platform'), 'web');
      }
    });
  });

  describe('wrong data', () => {
    const cases: [string, unknown][] = [
      ['core not accepted', payload({ choices: { core: false, analytics: true, error_reports: true } })],
      ['a missing choice', payload({ choices: { core: true, analytics: true } })],
      ['an extra choice', payload({ choices: { core: true, analytics: true, error_reports: true, ads: true } })],
      ['a choice that is not a boolean', payload({ choices: { core: true, analytics: 'yes', error_reports: true } })],
      ['a missing key', (() => {
        const data = payload();
        delete data.app_version;
        return data;
      })()],
      ['an extra key', payload({ email: 'lan@example.com' })],
      ['locale fr', payload({ locale: 'fr' })],
      ['platform ios', payload({ platform: 'ios' })],
      ['app_version with a space', payload({ app_version: '0.1.0 beta' })],
      ['app_version too long', payload({ app_version: '1'.repeat(33) })],
      ['policy_version 0', payload({ policy_version: 0 })],
      ['policy_version 1.5', payload({ policy_version: 1.5 })],
      ['policy_version as a string', payload({ policy_version: '1' })],
      ['choices as an array', payload({ choices: [true, false, true] })],
      ['no data', null],
    ];

    for (const [name, data] of cases) {
      it(`refuses ${name} with invalid-argument and writes no record`, async () => {
        const uid = newUid();

        await assert.rejects(callRecordConsent(request(data, uid)), { code: 'invalid-argument' });

        assert.equal((await consentsOf(uid)).length, 0);
        const rows = await auditRowsOf(uid);
        assert.equal(rows.length, 1);
        assert.equal(rows[0]!.result, 'failed');
        assert.equal(rows[0]!.failure_code, 'invalid-argument');
        assert.deepEqual(rows[0]!.target_ids, []);
      });
    }
  });

  describe('the terms version', () => {
    it('refuses an old version with failed-precondition and accepts the current one', async () => {
      await setConfig({ policy_version: 2 });
      const uid = newUid();

      await assert.rejects(callRecordConsent(request(payload({ policy_version: 1 }), uid)), {
        code: 'failed-precondition',
      });
      assert.equal((await consentsOf(uid)).length, 0);
      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, 1);
      assert.equal(rows[0]!.result, 'failed');
      assert.equal(rows[0]!.failure_code, 'failed-precondition');
      assert.deepEqual(rows[0]!.target_ids, []);

      await callRecordConsent(request(payload({ policy_version: 2 }), uid));
      const records = await consentsOf(uid);
      assert.equal(records.length, 3);
      for (const record of records) assert.equal(record.policy_version, 2);
    });

    it('refuses a newer version than the current one', async () => {
      const uid = newUid();

      await assert.rejects(callRecordConsent(request(payload({ policy_version: 2 }), uid)), {
        code: 'failed-precondition',
      });
      assert.equal((await consentsOf(uid)).length, 0);
    });

    for (const value of ['2', 0, -1, 1.5, null]) {
      it(`counts a config policy_version of ${JSON.stringify(value)} as 1`, async () => {
        await setConfig({ policy_version: value });
        const uid = newUid();

        await callRecordConsent(request(payload({ policy_version: 1 }), uid));

        assert.equal((await consentsOf(uid)).length, 3);
      });
    }

    it('uses 1 when config/app does not exist', () => {
      assert.equal(currentPolicyVersion(undefined), DEFAULT_POLICY_VERSION);
      assert.equal(currentPolicyVersion({}), 1);
      assert.equal(currentPolicyVersion({ policy_version: 3 }), 3);
    });
  });

  describe('caller not signed in', () => {
    it('fails with unauthenticated and writes nothing', async () => {
      await assert.rejects(callRecordConsent(request(payload())), { code: 'unauthenticated' });
    });
  });

  describe('the mcp purpose (Story 14.1)', () => {
    function mcpPayload(overrides: Record<string, unknown> = {}): Record<string, unknown> {
      return { policy_version: 1, locale: 'vi', platform: 'web', app_version: '0.1.0+1', purpose: 'mcp', ...overrides };
    }

    it('writes one accepted record for the purpose alone', async () => {
      const uid = newUid();

      const response = (await callRecordConsent(request(mcpPayload(), uid))) as { consent_ids: string[] };

      assert.equal(response.consent_ids.length, 1);
      const records = await consentsOf(uid);
      assert.equal(records.length, 1);
      assert.equal(records[0]!.purpose, 'mcp');
      assert.equal(records[0]!.accepted, true);
      assert.equal(records[0]!.policy_version, 1);
      assert.equal(records[0]!.platform, 'web');
      assert.deepEqual(Object.keys(records[0]!).sort(), [...CONSENT_FIELDS].sort());
    });

    it('refuses another terms version', async () => {
      const uid = newUid();
      await assert.rejects(callRecordConsent(request(mcpPayload({ policy_version: 2 }), uid)), {
        code: 'failed-precondition',
      });
      assert.deepEqual(await consentsOf(uid), []);
    });

    it('refuses a purpose other than mcp and extra or missing keys', async () => {
      const uid = newUid();
      for (const bad of [
        mcpPayload({ purpose: 'core' }),
        mcpPayload({ purpose: 'analytics' }),
        mcpPayload({ extra: 1 }),
        mcpPayload({ locale: 'fr' }),
        mcpPayload({ app_version: 'secret value' }),
      ]) {
        await assert.rejects(callRecordConsent(request(bad, uid)), { code: 'invalid-argument' });
      }
      assert.deepEqual(await consentsOf(uid), []);
    });
  });

  describe('the nutrition purposes (Story 21.2, AD-35)', () => {
    let family: SeededHousehold;

    before(async () => {
      family = await seedHousehold({
        owner: { role: 'owner' },
        editor: { role: 'editor' },
        locked: { role: 'editor', writeLocked: true },
        viewer: { role: 'viewer' },
        left: { role: 'editor', status: 'left' },
      });
    });

    function nutritionPayload(overrides: Record<string, unknown> = {}): Record<string, unknown> {
      return {
        policy_version: 1,
        locale: 'vi',
        platform: 'android',
        app_version: '0.1.0+1',
        purpose: 'nutrition',
        household_id: family.hid,
        ...overrides,
      };
    }

    function profilePayload(overrides: Record<string, unknown> = {}): Record<string, unknown> {
      return nutritionPayload({
        purpose: 'nutrition_profile',
        subject_profile_id: uuidv7(),
        subject_is_self: true,
        ...overrides,
      });
    }

    it('the owner records the nutrition consent and gets its ID', async () => {
      const uid = family.uids.owner!;

      const response = (await callRecordConsent(request(nutritionPayload(), uid))) as {
        consent_ids: string[];
        consent_id: string;
      };

      assert.equal(response.consent_ids.length, 1);
      assert.equal(response.consent_id, response.consent_ids[0]);
      const stored = await getFirestore().collection(CONSENTS_COLLECTION).doc(response.consent_id).get();
      assert.equal(stored.get('purpose'), 'nutrition');
      assert.equal(stored.get('accepted'), true);
      assert.equal(stored.get('uid'), uid);
      assert.equal(stored.get('household_id'), family.hid);
      assert.equal(stored.exists, true);
      assert.equal(stored.get('subject_profile_id'), undefined);
      assert.equal(stored.get('subject_is_self'), undefined);
    });

    it('an owner or an editor records a profile consent with its subject', async () => {
      for (const name of ['owner', 'editor']) {
        const uid = family.uids[name]!;
        const subject = uuidv7();

        const response = (await callRecordConsent(
          request(profilePayload({ subject_profile_id: subject, subject_is_self: name === 'editor' }), uid),
        )) as { consent_id: string };

        const stored = await getFirestore().collection(CONSENTS_COLLECTION).doc(response.consent_id).get();
        assert.equal(stored.get('purpose'), 'nutrition_profile');
        assert.equal(stored.get('subject_profile_id'), subject);
        assert.equal(stored.get('subject_is_self'), name === 'editor');
        assert.equal(stored.get('household_id'), family.hid);
      }
    });

    it('audits only IDs: no household name, profile id or subject flag', async () => {
      const uid = family.uids.owner!;
      const subject = uuidv7();
      const response = (await callRecordConsent(
        request(profilePayload({ subject_profile_id: subject, subject_is_self: true }), uid),
      )) as { consent_id: string };

      const rows = (await auditRowsOf(uid)).filter((row) => row.household_id === family.hid);
      assert.ok(rows.length > 0);
      const mine = rows.filter((row) => (row.target_ids as string[]).includes(response.consent_id));
      assert.equal(mine.length, 1);
      for (const row of rows) {
        const text = JSON.stringify(row);
        assert.ok(!text.includes(subject), `profile id in audit row: ${text}`);
        assert.ok(!text.includes('Nhà Minh'), text);
        assert.ok(!('subject_profile_id' in row) && !('subject_is_self' in row), text);
        assert.ok(!text.includes('subject_'), text);
      }
    });

    it('refuses the nutrition consent to everyone but the owner', async () => {
      for (const name of ['editor', 'locked', 'viewer', 'left']) {
        const uid = family.uids[name]!;
        const before = (await consentsOf(uid)).length;
        await assert.rejects(callRecordConsent(request(nutritionPayload(), uid)), { code: 'permission-denied' });
        assert.equal((await consentsOf(uid)).length, before);
      }
    });

    it('refuses the profile consent to a locked editor, a viewer and a former member', async () => {
      for (const name of ['locked', 'viewer', 'left']) {
        const uid = family.uids[name]!;
        await assert.rejects(callRecordConsent(request(profilePayload(), uid)), { code: 'permission-denied' });
        assert.deepEqual(await consentsOf(uid), []);
      }
    });

    it('refuses a stranger and a household that does not exist', async () => {
      const stranger = newUid();
      await assert.rejects(callRecordConsent(request(nutritionPayload(), stranger)), { code: 'permission-denied' });
      await assert.rejects(
        callRecordConsent(request(nutritionPayload({ household_id: uuidv7() }), family.uids.owner)),
        { code: 'permission-denied' },
      );
    });

    it('refuses a missing or wrong field with invalid-argument', async () => {
      const uid = family.uids.owner!;
      const before = (await consentsOf(uid)).length;
      const withoutHousehold = nutritionPayload();
      delete withoutHousehold.household_id;
      const withoutSubject = profilePayload();
      delete withoutSubject.subject_profile_id;
      const withoutSelf = profilePayload();
      delete withoutSelf.subject_is_self;
      for (const bad of [
        withoutHousehold,
        withoutSubject,
        withoutSelf,
        nutritionPayload({ household_id: 'not-a-uuid' }),
        nutritionPayload({ subject_profile_id: uuidv7() }),
        nutritionPayload({ extra: 1 }),
        profilePayload({ subject_is_self: 'yes' }),
        profilePayload({ subject_profile_id: '' }),
        profilePayload({ subject_profile_id: 'a/b' }),
        profilePayload({ subject_profile_id: 'x'.repeat(37) }),
        profilePayload({ locale: 'fr' }),
        profilePayload({ extra: 1 }),
      ]) {
        await assert.rejects(callRecordConsent(request(bad, uid)), { code: 'invalid-argument' });
      }
      assert.equal((await consentsOf(uid)).length, before);
    });

    it('refuses another terms version', async () => {
      const uid = family.uids.owner!;
      const before = (await consentsOf(uid)).length;
      await assert.rejects(callRecordConsent(request(nutritionPayload({ policy_version: 2 }), uid)), {
        code: 'failed-precondition',
      });
      assert.equal((await consentsOf(uid)).length, before);
    });
  });

  describe('parseConsentRequest', () => {
    it('returns the typed request', () => {
      assert.deepEqual(parseConsentRequest(payload()), {
        policyVersion: 1,
        locale: 'vi',
        platform: 'android',
        appVersion: '0.1.0+1',
        choices: { core: true, analytics: false, error_reports: true },
      });
    });

    it('never puts the request data into the error message', () => {
      assert.throws(
        () => parseConsentRequest(payload({ app_version: 'secret value' })),
        (error: Error) => !error.message.includes('secret'),
      );
    });
  });
});
