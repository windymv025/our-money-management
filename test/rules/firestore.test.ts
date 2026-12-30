// Tests of firestore.rules on the Firestore Emulator (AD-6): default deny,
// the paths only the server writes: `config/app`, `consents` (each user
// reads only their own), `audit_log` and `jobs` (Story 5.3); each user's own settings document
// `users/{uid}` (with `last_household_id`, Story 2.5), its `clock` (Story
// 3.12) and `note_suggestions` (Story 3.15), its `devices` (Story 12.2), and the writes of a deleted
// account (Story 5.4); and the household paths of
// Story 2.1 (`households`, `members` and their collection group,
// `memberships`, `settings`, `categories`); the invites of Story 2.3; and
// the FR-5 role table on those paths through the helper of roles.ts
// (Story 2.2). The ledger collections (Story 3.2) are in ledger.test.ts.
// "Admin SDK" cases run with the rules disabled, as the Commands do.
import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestContext,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';

import { deleteField, serverTimestamp, setLogLevel, Timestamp } from 'firebase/firestore';

import { firestoreEmulator, PROJECT_ID, rulesFile } from './emulator.ts';
import {
  ACCOUNT_MANAGERS,
  expectRoleAccess,
  membershipIdOf,
  NOBODY,
  OTHER_MEMBER_UID,
  OWNER_ONLY,
  READERS,
  RECORDERS,
  ROLE_CATEGORY_ID,
  ROLE_UIDS,
  seedRoleHousehold,
  type AdminDb,
  type RoleActor,
  type RoleAttempt,
} from './roles.ts';

// Refused writes are the point of these tests; keep the SDK from logging each one.
setLogLevel('error');

let testEnv: RulesTestEnvironment;

const ALICE = 'alice';
const BOB = 'bob';
const ALICE_CONSENT = 'consent-alice-core';
const BOB_CONSENT = 'consent-bob-core';
const AUDIT_ROW = 'audit-row-1';
const JOB = 'delete_household:hh-job';

/** Paths that no rule opens, at several depths. */
const UNMATCHED_DOCUMENTS = [
  // Below users/{uid}: its rule does not reach sub-collections.
  'users/alice/other/d1',
  // Only `server/plan` is open, to the active members (Story 18.1).
  'households/h1/server/other',
  'config/other',
  // Server only (Story 18.2): handled RevenueCat events and fraud flags.
  'revenuecat_events/e1',
  'fraud_flags/f1',
  'some_collection/some_doc',
  // The wrong-code counters of redeemInvite (Story 2.4): server only, the
  // user's own document included.
  'invite_attempts/u1',
  'invite_attempts/alice',
  // Below the server-only documents: their rules do not reach sub-collections.
  'config/app/sub/x',
  'consents/c1/sub/x',
  'audit_log/a1/sub/x',
  'jobs/j1/sub/x',
];

function alice(): RulesTestContext {
  return testEnv.authenticatedContext(ALICE);
}

function signedOut(): RulesTestContext {
  return testEnv.unauthenticatedContext();
}

function parentCollection(path: string): string {
  return path.slice(0, path.lastIndexOf('/'));
}

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: rulesFile('firestore.rules'), ...firestoreEmulator() },
  });
  // Start empty: a rerun on the same Emulator must not see the last run's documents.
  await testEnv.clearFirestore();
  // Seed with the rules off, as a Command (Admin SDK) would.
  await testEnv.withSecurityRulesDisabled(async (admin) => {
    const db = admin.firestore();
    for (const path of UNMATCHED_DOCUMENTS) await db.doc(path).set({ seeded: true });
    await db.doc('config/app').set({ min_write_schema: 1 });
    await db.doc(`consents/${ALICE_CONSENT}`).set({ uid: ALICE, purpose: 'core', accepted: true });
    await db.doc(`consents/${BOB_CONSENT}`).set({ uid: BOB, purpose: 'core', accepted: true });
    await db
      .doc(`audit_log/${AUDIT_ROW}`)
      .set({ command: 'recordConsent', uid: ALICE, result: 'succeeded' });
    await db.doc(`jobs/${JOB}`).set({
      kind: 'delete_household',
      household_id: 'hh-job',
      uid: ALICE,
      member_uids: [ALICE, BOB],
      status: 'running',
    });
  });
});

after(async () => {
  await testEnv.cleanup();
});

const CLIENTS = [
  ['signed out', signedOut],
  ['signed in', alice],
] as const;

describe('a path without a rule', () => {
  for (const [who, context] of CLIENTS) {
    for (const path of UNMATCHED_DOCUMENTS) {
      it(`refuses every read and write of ${path} (${who})`, async () => {
        const db = context().firestore();
        await assertFails(db.doc(path).get());
        await assertFails(db.collection(parentCollection(path)).get());
        await assertFails(db.doc(path).set({ value: 1 }));
        await assertFails(db.doc(`${path}-new`).set({ value: 1 }));
        await assertFails(db.doc(path).update({ value: 2 }));
        await assertFails(db.doc(path).delete());
      });
    }
  }
});

describe('config/app', () => {
  it('can be read by a signed-in client', async () => {
    await assertSucceeds(alice().firestore().doc('config/app').get());
  });

  it('cannot be read by a signed-out client', async () => {
    await assertFails(signedOut().firestore().doc('config/app').get());
  });

  for (const [who, context] of CLIENTS) {
    it(`cannot be written by a client (${who})`, async () => {
      const ref = context().firestore().doc('config/app');
      await assertFails(ref.set({ min_write_schema: 0 }));
      await assertFails(ref.update({ min_write_schema: 0 }));
      await assertFails(ref.delete());
    });
  }

  it('can be written by the Admin SDK', async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await assertSucceeds(admin.firestore().doc('config/app').set({ min_write_schema: 1 }));
    });
  });
});

describe('market_prices (Story 16.3, AD-31)', () => {
  const SNAPSHOT = { schema_version: 1, gold: {}, fx: {}, sources: {} };

  before(async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await admin.firestore().doc('market_prices/latest').set(SNAPSHOT);
    });
  });

  it('can be read by a signed-in client', async () => {
    await assertSucceeds(alice().firestore().doc('market_prices/latest').get());
  });

  it('cannot be read by a signed-out client', async () => {
    await assertFails(signedOut().firestore().doc('market_prices/latest').get());
  });

  it('keeps the held prices of the server away from clients', async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await admin.firestore().doc('market_prices/pending').set({ gold: {}, fx: {} });
    });
    await assertFails(alice().firestore().doc('market_prices/pending').get());
    await assertFails(alice().firestore().doc('market_prices/pending').set({ gold: {} }));
  });

  for (const [who, context] of CLIENTS) {
    it(`cannot be written by a client (${who})`, async () => {
      const ref = context().firestore().doc('market_prices/latest');
      await assertFails(ref.set(SNAPSHOT));
      await assertFails(ref.update({ schema_version: 2 }));
      await assertFails(ref.delete());
      await assertFails(context().firestore().doc('market_prices/new').set(SNAPSHOT));
    });
  }

  it('can be written by the Admin SDK', async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await assertSucceeds(admin.firestore().doc('market_prices/latest').set(SNAPSHOT));
    });
  });
});

describe('consents', () => {
  it('a signed-in client can get its own record', async () => {
    await assertSucceeds(alice().firestore().doc(`consents/${ALICE_CONSENT}`).get());
  });

  it("a signed-in client cannot get another user's record", async () => {
    await assertFails(alice().firestore().doc(`consents/${BOB_CONSENT}`).get());
  });

  it('a signed-in client can list its own records, filtered on its uid', async () => {
    await assertSucceeds(alice().firestore().collection('consents').where('uid', '==', ALICE).get());
  });

  it("a signed-in client cannot list another user's records or all records", async () => {
    const db = alice().firestore();
    await assertFails(db.collection('consents').where('uid', '==', BOB).get());
    await assertFails(db.collection('consents').get());
    await assertFails(db.collection('consents').where('purpose', '==', 'core').get());
  });

  it('a signed-out client cannot read any record', async () => {
    const db = signedOut().firestore();
    await assertFails(db.doc(`consents/${ALICE_CONSENT}`).get());
    await assertFails(db.collection('consents').where('uid', '==', ALICE).get());
    await assertFails(db.collection('consents').get());
  });

  for (const [who, context] of CLIENTS) {
    it(`cannot be created, changed or deleted by a client, even for oneself (${who})`, async () => {
      const db = context().firestore();
      await assertFails(
        db.doc('consents/consent-alice-new').set({ uid: ALICE, purpose: 'core', accepted: true }),
      );
      await assertFails(db.doc(`consents/${ALICE_CONSENT}`).set({ uid: ALICE, purpose: 'core', accepted: false }));
      await assertFails(db.doc(`consents/${ALICE_CONSENT}`).update({ accepted: false }));
      await assertFails(db.doc(`consents/${ALICE_CONSENT}`).delete());
      await assertFails(db.doc(`consents/${BOB_CONSENT}`).update({ accepted: false }));
    });
  }

  it('can be written by the Admin SDK', async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await assertSucceeds(
        admin
          .firestore()
          .doc('consents/consent-admin')
          .set({ uid: ALICE, purpose: 'analytics', accepted: false }),
      );
    });
  });
});

describe('audit_log', () => {
  for (const [who, context] of CLIENTS) {
    it(`cannot be read by a client (${who})`, async () => {
      const db = context().firestore();
      await assertFails(db.doc(`audit_log/${AUDIT_ROW}`).get());
      await assertFails(db.collection('audit_log').where('uid', '==', ALICE).get());
    });

    it(`cannot be written by a client (${who})`, async () => {
      const db = context().firestore();
      await assertFails(
        db.doc('audit_log/audit-row-new').set({ command: 'recordConsent', uid: ALICE }),
      );
      await assertFails(db.doc(`audit_log/${AUDIT_ROW}`).update({ result: 'failed' }));
      await assertFails(db.doc(`audit_log/${AUDIT_ROW}`).delete());
    });
  }

  it('can be written by the Admin SDK', async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await assertSucceeds(
        admin.firestore().doc('audit_log/audit-row-admin').set({ command: 'recordConsent' }),
      );
    });
  });
});

describe('jobs (Story 5.3)', () => {
  // Alice started the job: she still cannot read or change it.
  const JOB_CLIENTS = [...CLIENTS, ['the job member bob', () => testEnv.authenticatedContext(BOB)]] as const;

  for (const [who, context] of JOB_CLIENTS) {
    it(`cannot be read by a client (${who})`, async () => {
      const db = context().firestore();
      await assertFails(db.doc(`jobs/${JOB}`).get());
      await assertFails(db.collection('jobs').get());
      await assertFails(db.collection('jobs').where('uid', '==', ALICE).get());
    });

    it(`cannot be written by a client (${who})`, async () => {
      const db = context().firestore();
      await assertFails(db.doc('jobs/delete_household:hh-new').set({ kind: 'delete_household', uid: ALICE }));
      await assertFails(db.doc(`jobs/${JOB}`).update({ status: 'done' }));
      await assertFails(db.doc(`jobs/${JOB}`).delete());
    });
  }

  it('can be written by the Admin SDK', async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await assertSucceeds(admin.firestore().doc(`jobs/${JOB}`).update({ status: 'done' }));
    });
  });
});

describe('users/{uid} (settings, Story 1.7)', () => {
  /** Seeds users/{uid} with `data`, as the server (Admin SDK) would. */
  async function seedUser(uid: string, data: Record<string, unknown>): Promise<void> {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await admin.firestore().doc(`users/${uid}`).set(data);
    });
  }

  function userDoc(uid: string, as: string = uid) {
    return testEnv.authenticatedContext(as).firestore().doc(`users/${uid}`);
  }

  const VALID = { locale: 'en', theme_mode: 'dark', text_scale_percent: 200 };

  it('the owner can create it with the three settings', async () => {
    await assertSucceeds(userDoc('u-create').set(VALID));
  });

  it('the owner can create it with one setting, as a merge of one field', async () => {
    await assertSucceeds(userDoc('u-create-one').set({ locale: 'vi' }, { merge: true }));
    await assertSucceeds(userDoc('u-create-null').set({ text_scale_percent: null }, { merge: true }));
  });

  it('the owner can read it; nobody else can, signed in or not', async () => {
    await seedUser('u-read', VALID);
    await assertSucceeds(userDoc('u-read').get());
    await assertFails(userDoc('u-read', 'someone-else').get());
    await assertFails(signedOut().firestore().doc('users/u-read').get());
  });

  it('the owner can read it before it exists (first listener after sign-in)', async () => {
    await assertSucceeds(userDoc('u-never-written').get());
  });

  it('nobody can list users, not even their own document', async () => {
    await seedUser('u-list', VALID);
    await assertFails(userDoc('u-list').parent.get());
    await assertFails(
      testEnv
        .authenticatedContext('u-list')
        .firestore()
        .collection('users')
        .where('locale', '==', 'en')
        .get(),
    );
  });

  it('the owner can change each setting to every valid value', async () => {
    await seedUser('u-update', { locale: 'vi' });
    const ref = userDoc('u-update');
    for (const locale of ['vi', 'en']) {
      await assertSucceeds(ref.set({ locale }, { merge: true }));
    }
    for (const theme_mode of ['system', 'light', 'dark']) {
      await assertSucceeds(ref.set({ theme_mode }, { merge: true }));
    }
    for (const text_scale_percent of [50, 100, 150, 200, null]) {
      await assertSucceeds(ref.set({ text_scale_percent }, { merge: true }));
    }
    await assertSucceeds(ref.update({ locale: 'en' }));
  });

  it('a change of locale keeps the fields the server wrote', async () => {
    await seedUser('u-server-fields', { display_name: 'Lan', locale: 'vi' });
    await assertSucceeds(userDoc('u-server-fields').set({ locale: 'en' }, { merge: true }));
    await assertSucceeds(userDoc('u-server-fields').update({ locale: 'vi' }));
  });

  it('a value left invalid by the server does not block changing another setting', async () => {
    await seedUser('u-old-value', { locale: 'fr', theme_mode: 'light' });
    await assertSucceeds(userDoc('u-old-value').set({ theme_mode: 'dark' }, { merge: true }));
  });

  it('refuses any other field, on create and on update', async () => {
    await assertFails(userDoc('u-other-create').set({ locale: 'vi', display_name: 'Lan' }));
    await assertFails(userDoc('u-other-create2').set({ deleted_at: 1 }));
    await seedUser('u-other-update', { locale: 'vi', display_name: 'Lan' });
    const ref = userDoc('u-other-update');
    await assertFails(ref.set({ display_name: 'Mai' }, { merge: true }));
    await assertFails(ref.set({ color_scheme: 'green' }, { merge: true }));
    await assertFails(ref.set({ locale: 'en', deleted_at: 1 }, { merge: true }));
    // A full set without merge would remove `display_name`.
    await assertFails(ref.set({ locale: 'en' }));
  });

  it('refuses invalid values, on create and on update', async () => {
    const invalid: Record<string, unknown>[] = [
      { locale: 'fr' },
      { locale: 'VI' },
      { locale: null },
      { locale: 1 },
      { theme_mode: 'blue' },
      { theme_mode: null },
      { text_scale_percent: 49 },
      { text_scale_percent: 201 },
      { text_scale_percent: 1.5 },
      { text_scale_percent: 150.5 },
      { text_scale_percent: '150' },
      { text_scale_percent: true },
    ];
    await seedUser('u-invalid', VALID);
    for (const [i, data] of invalid.entries()) {
      await assertFails(userDoc(`u-invalid-create-${i}`).set(data));
      await assertFails(userDoc('u-invalid').set(data, { merge: true }));
    }
  });

  it('refuses removing a setting', async () => {
    await seedUser('u-remove', VALID);
    // A full set without `locale` removes it.
    await assertFails(userDoc('u-remove').set({ theme_mode: 'dark', text_scale_percent: 200 }));
  });

  it("refuses writing another user's document, or writing signed out", async () => {
    await seedUser('u-victim', VALID);
    await assertFails(userDoc('u-victim', 'someone-else').set({ locale: 'vi' }, { merge: true }));
    await assertFails(userDoc('u-victim-new', 'someone-else').set({ locale: 'vi' }));
    const db = signedOut().firestore();
    await assertFails(db.doc('users/u-victim').set({ locale: 'vi' }, { merge: true }));
    await assertFails(db.doc('users/u-victim-new2').set({ locale: 'vi' }));
  });

  it('refuses every write once the account has the deleted_at tombstone', async () => {
    await seedUser('u-deleted', { locale: 'vi', deleted_at: 1 });
    const ref = userDoc('u-deleted');
    await assertFails(ref.set({ locale: 'en' }, { merge: true }));
    await assertFails(ref.update({ theme_mode: 'dark' }));
    // Neither can the client remove the tombstone.
    await assertFails(ref.set({ locale: 'vi' }));
  });

  it('cannot be deleted by a client, not even by the owner', async () => {
    await seedUser('u-delete', VALID);
    await assertFails(userDoc('u-delete').delete());
    await assertFails(signedOut().firestore().doc('users/u-delete').delete());
  });

  it('can be written by the Admin SDK', async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await assertSucceeds(
        admin.firestore().doc('users/u-admin').set({ display_name: 'Lan', deleted_at: 1 }),
      );
    });
  });

  describe('theme_scheme (Story 1.11)', () => {
    it('the owner can create it and change it to a string of 1 to 32 characters', async () => {
      await assertSucceeds(userDoc('u-scheme-create').set({ theme_scheme: 'deepBlue' }, { merge: true }));
      await seedUser('u-scheme', { locale: 'vi' });
      const ref = userDoc('u-scheme');
      for (const theme_scheme of ['bigStone', 'x', 'a'.repeat(32), 'oldTheme']) {
        await assertSucceeds(ref.set({ theme_scheme }, { merge: true }));
      }
      await assertSucceeds(ref.update({ theme_scheme: 'sakura' }));
    });

    it('refuses an empty, longer than 32, or non-string value, on create and on update', async () => {
      const invalid: Record<string, unknown>[] = [
        { theme_scheme: '' },
        { theme_scheme: 'a'.repeat(33) },
        { theme_scheme: null },
        { theme_scheme: 1 },
        { theme_scheme: true },
        { theme_scheme: ['deepBlue'] },
      ];
      await seedUser('u-scheme-invalid', { theme_scheme: 'deepBlue' });
      for (const [i, data] of invalid.entries()) {
        await assertFails(userDoc(`u-scheme-invalid-create-${i}`).set(data));
        await assertFails(userDoc('u-scheme-invalid').set(data, { merge: true }));
      }
    });

    it('refuses removing it', async () => {
      await seedUser('u-scheme-remove', { locale: 'vi', theme_scheme: 'money' });
      await assertFails(userDoc('u-scheme-remove').set({ locale: 'vi' }));
    });

    it("refuses another user's or a signed-out write", async () => {
      await seedUser('u-scheme-victim', { theme_scheme: 'money' });
      await assertFails(userDoc('u-scheme-victim', 'someone-else').set({ theme_scheme: 'sakura' }, { merge: true }));
      await assertFails(signedOut().firestore().doc('users/u-scheme-victim').set({ theme_scheme: 'sakura' }, { merge: true }));
    });
  });

  describe('income_expense_colors (Story 13.1)', () => {
    const IDS = ['green_red', 'blue_red', 'red_green', 'teal_orange', 'blue_orange'];

    it('the owner can create it and change it between the known ids', async () => {
      await assertSucceeds(userDoc('u-iec-create').set({ income_expense_colors: 'blue_red' }, { merge: true }));
      await seedUser('u-iec', { locale: 'vi' });
      const ref = userDoc('u-iec');
      for (const income_expense_colors of IDS) {
        await assertSucceeds(ref.set({ income_expense_colors }, { merge: true }));
      }
      await assertSucceeds(ref.update({ income_expense_colors: 'red_green' }));
    });

    it('refuses an unknown id or a non-string value, on create and on update', async () => {
      const invalid: Record<string, unknown>[] = [
        { income_expense_colors: '' },
        { income_expense_colors: 'zzz' },
        { income_expense_colors: 'GREEN_RED' },
        { income_expense_colors: 'green_red ' },
        { income_expense_colors: null },
        { income_expense_colors: 1 },
        { income_expense_colors: true },
        { income_expense_colors: ['green_red'] },
      ];
      await seedUser('u-iec-invalid', { income_expense_colors: 'green_red' });
      for (const [i, data] of invalid.entries()) {
        await assertFails(userDoc(`u-iec-invalid-create-${i}`).set(data));
        await assertFails(userDoc('u-iec-invalid').set(data, { merge: true }));
      }
    });

    it('refuses removing it', async () => {
      await seedUser('u-iec-remove', { locale: 'vi', income_expense_colors: 'blue_orange' });
      await assertFails(userDoc('u-iec-remove').set({ locale: 'vi' }));
    });

    it('keeps theme_scheme and the other settings working next to it', async () => {
      await seedUser('u-iec-next', { theme_scheme: 'money', income_expense_colors: 'teal_orange' });
      await assertSucceeds(userDoc('u-iec-next').set({ theme_scheme: 'sakura' }, { merge: true }));
    });

    it("refuses another user's or a signed-out write", async () => {
      await seedUser('u-iec-victim', { income_expense_colors: 'green_red' });
      await assertFails(userDoc('u-iec-victim', 'someone-else').set({ income_expense_colors: 'red_green' }, { merge: true }));
      await assertFails(signedOut().firestore().doc('users/u-iec-victim').set({ income_expense_colors: 'red_green' }, { merge: true }));
    });
  });

  describe('note_suggestions_cleared_at (Story 13.4)', () => {
    it('the owner can create it and move it', async () => {
      await assertSucceeds(userDoc('u-nsc-create').set({ note_suggestions_cleared_at: Timestamp.now() }, { merge: true }));
      await seedUser('u-nsc', { locale: 'vi' });
      const ref = userDoc('u-nsc');
      await assertSucceeds(ref.set({ note_suggestions_cleared_at: Timestamp.fromMillis(1) }, { merge: true }));
      await assertSucceeds(ref.update({ note_suggestions_cleared_at: Timestamp.now() }));
    });

    it('refuses a value that is not a timestamp, and removing it', async () => {
      await seedUser('u-nsc-invalid', { note_suggestions_cleared_at: Timestamp.fromMillis(1) });
      for (const value of ['2026-12-11', 1_700_000_000_000, null, true]) {
        await assertFails(userDoc('u-nsc-invalid').set({ note_suggestions_cleared_at: value }, { merge: true }));
      }
      await assertFails(userDoc('u-nsc-invalid').set({ locale: 'vi' }));
    });

    it("refuses another user's or a signed-out write", async () => {
      await seedUser('u-nsc-victim', { locale: 'vi' });
      const at = { note_suggestions_cleared_at: Timestamp.now() };
      await assertFails(userDoc('u-nsc-victim', 'someone-else').set(at, { merge: true }));
      await assertFails(signedOut().firestore().doc('users/u-nsc-victim').set(at, { merge: true }));
    });
  });

  describe('widget_opacity (Story 13.3)', () => {
    it('the owner can create it and change it between the allowed levels', async () => {
      await assertSucceeds(userDoc('u-wo-create').set({ widget_opacity: 80 }, { merge: true }));
      await seedUser('u-wo', { locale: 'vi' });
      const ref = userDoc('u-wo');
      for (const level of [80, 90, 100]) {
        await assertSucceeds(ref.set({ widget_opacity: level }, { merge: true }));
      }
      await assertSucceeds(ref.update({ widget_opacity: 90 }));
    });

    it('refuses any other value, on create and on update', async () => {
      const invalid: Record<string, unknown>[] = [
        { widget_opacity: 0 },
        { widget_opacity: 60 },
        { widget_opacity: 70 },
        { widget_opacity: 50 },
        { widget_opacity: 65 },
        { widget_opacity: 110 },
        { widget_opacity: -10 },
        { widget_opacity: 70.5 },
        { widget_opacity: '70' },
        { widget_opacity: null },
        { widget_opacity: true },
        { widget_opacity: [70] },
      ];
      await seedUser('u-wo-invalid', { widget_opacity: 100 });
      for (const [i, data] of invalid.entries()) {
        await assertFails(userDoc(`u-wo-invalid-create-${i}`).set(data));
        await assertFails(userDoc('u-wo-invalid').set(data, { merge: true }));
      }
    });

    it('refuses removing it', async () => {
      await seedUser('u-wo-remove', { locale: 'vi', widget_opacity: 70 });
      await assertFails(userDoc('u-wo-remove').set({ locale: 'vi' }));
    });

    it("refuses another user's or a signed-out write", async () => {
      await seedUser('u-wo-victim', { widget_opacity: 100 });
      await assertFails(userDoc('u-wo-victim', 'someone-else').set({ widget_opacity: 70 }, { merge: true }));
      await assertFails(signedOut().firestore().doc('users/u-wo-victim').set({ widget_opacity: 70 }, { merge: true }));
    });
  });

  describe('book_opening_view (Story 13.2)', () => {
    it('the owner can create it and change it between day and calendar', async () => {
      await assertSucceeds(userDoc('u-bov-create').set({ book_opening_view: 'calendar' }, { merge: true }));
      await seedUser('u-bov', { locale: 'vi' });
      const ref = userDoc('u-bov');
      await assertSucceeds(ref.set({ book_opening_view: 'calendar' }, { merge: true }));
      await assertSucceeds(ref.set({ book_opening_view: 'day' }, { merge: true }));
      await assertSucceeds(ref.update({ book_opening_view: 'calendar' }));
    });

    it('refuses another id or a non-string value, on create and on update', async () => {
      const invalid: Record<string, unknown>[] = [
        { book_opening_view: '' },
        { book_opening_view: 'week' },
        { book_opening_view: 'zzz' },
        { book_opening_view: 'Day' },
        { book_opening_view: 'day ' },
        { book_opening_view: null },
        { book_opening_view: 1 },
        { book_opening_view: true },
        { book_opening_view: ['day'] },
      ];
      await seedUser('u-bov-invalid', { book_opening_view: 'day' });
      for (const [i, data] of invalid.entries()) {
        await assertFails(userDoc(`u-bov-invalid-create-${i}`).set(data));
        await assertFails(userDoc('u-bov-invalid').set(data, { merge: true }));
      }
    });

    it('refuses removing it', async () => {
      await seedUser('u-bov-remove', { locale: 'vi', book_opening_view: 'calendar' });
      await assertFails(userDoc('u-bov-remove').set({ locale: 'vi' }));
    });

    it("refuses another user's or a signed-out write", async () => {
      await seedUser('u-bov-victim', { book_opening_view: 'day' });
      await assertFails(userDoc('u-bov-victim', 'someone-else').set({ book_opening_view: 'calendar' }, { merge: true }));
      await assertFails(signedOut().firestore().doc('users/u-bov-victim').set({ book_opening_view: 'calendar' }, { merge: true }));
    });
  });

  describe('category_icon_style (Story 4.21)', () => {
    it('the owner can create it and change it between the three values', async () => {
      await assertSucceeds(userDoc('u-cis-create').set({ category_icon_style: 'by_kind' }, { merge: true }));
      await seedUser('u-cis', { locale: 'vi' });
      const ref = userDoc('u-cis');
      await assertSucceeds(ref.set({ category_icon_style: 'by_kind' }, { merge: true }));
      await assertSucceeds(ref.set({ category_icon_style: 'mono' }, { merge: true }));
      await assertSucceeds(ref.set({ category_icon_style: 'by_category' }, { merge: true }));
      await assertSucceeds(ref.update({ category_icon_style: 'mono' }));
      await assertSucceeds(ref.update({ category_icon_style: 'by_kind' }));
    });

    it('refuses another string or a non-string value, on create and on update', async () => {
      const invalid: Record<string, unknown>[] = [
        { category_icon_style: 'x' },
        { category_icon_style: 'BY_KIND' },
        { category_icon_style: '' },
        { category_icon_style: null },
        { category_icon_style: 1 },
        { category_icon_style: true },
        { category_icon_style: ['mono'] },
      ];
      await seedUser('u-cis-invalid', { category_icon_style: 'mono' });
      for (const [i, data] of invalid.entries()) {
        await assertFails(userDoc(`u-cis-invalid-create-${i}`).set(data));
        await assertFails(userDoc('u-cis-invalid').set(data, { merge: true }));
        await assertFails(userDoc('u-cis-invalid').update(data));
      }
    });

    it('refuses removing it', async () => {
      await seedUser('u-cis-remove', { locale: 'vi', category_icon_style: 'mono' });
      await assertFails(userDoc('u-cis-remove').set({ locale: 'vi' }));
    });

    it("refuses another user's read or write and a signed-out write", async () => {
      await seedUser('u-cis-victim', { category_icon_style: 'mono' });
      await assertFails(userDoc('u-cis-victim', 'someone-else').get());
      await assertFails(userDoc('u-cis-victim', 'someone-else').set({ category_icon_style: 'by_kind' }, { merge: true }));
      await assertFails(signedOut().firestore().doc('users/u-cis-victim').set({ category_icon_style: 'by_kind' }, { merge: true }));
    });

    it('refuses every write once deleted_at is set', async () => {
      await seedUser('u-cis-deleted', { category_icon_style: 'mono', deleted_at: new Date() });
      await assertFails(userDoc('u-cis-deleted').set({ category_icon_style: 'by_kind' }, { merge: true }));
      await assertFails(userDoc('u-cis-deleted').update({ category_icon_style: 'by_kind' }));
    });
  });

  describe('last_household_id (Story 2.5)', () => {
    const HOUSEHOLD_A = '019a0000-0000-7000-8000-000000000001';
    const HOUSEHOLD_B = '019b1234-abcd-7def-b123-0123456789ab';

    it('the owner can create it with a lowercase UUID v7', async () => {
      await assertSucceeds(
        userDoc('u-last-create').set({ last_household_id: HOUSEHOLD_A }, { merge: true }),
      );
      await assertSucceeds(userDoc('u-last-create-all').set({ ...VALID, last_household_id: HOUSEHOLD_B }));
    });

    it('the owner can change it to another UUID v7, keeping the other settings', async () => {
      await seedUser('u-last-update', { ...VALID, last_household_id: HOUSEHOLD_A });
      const ref = userDoc('u-last-update');
      await assertSucceeds(ref.set({ last_household_id: HOUSEHOLD_B }, { merge: true }));
      await assertSucceeds(ref.update({ last_household_id: HOUSEHOLD_A }));
      // Changing another setting leaves it alone.
      await assertSucceeds(ref.set({ locale: 'vi' }, { merge: true }));
    });

    it('a server field next to it stays allowed', async () => {
      await seedUser('u-last-server', { display_name: 'Lan' });
      await assertSucceeds(
        userDoc('u-last-server').set({ last_household_id: HOUSEHOLD_A }, { merge: true }),
      );
    });

    it('refuses a value that is not a lowercase UUID v7, on create and on update', async () => {
      const invalid: unknown[] = [
        1,
        true,
        null,
        '',
        'not-a-uuid',
        HOUSEHOLD_A.toUpperCase(),
        // UUID v4.
        '019a0000-0000-4000-8000-000000000001',
        // Wrong variant.
        '019a0000-0000-7000-c000-000000000001',
        // Too long, too short.
        `${HOUSEHOLD_A}0`,
        HOUSEHOLD_A.slice(1),
        `x${HOUSEHOLD_A}`,
        { id: HOUSEHOLD_A },
      ];
      await seedUser('u-last-invalid', { ...VALID, last_household_id: HOUSEHOLD_A });
      for (const [i, value] of invalid.entries()) {
        await assertFails(userDoc(`u-last-invalid-create-${i}`).set({ last_household_id: value }));
        await assertFails(
          userDoc('u-last-invalid').set({ last_household_id: value }, { merge: true }),
        );
      }
    });

    it('refuses removing it', async () => {
      await seedUser('u-last-remove', { ...VALID, last_household_id: HOUSEHOLD_A });
      // A full set without `last_household_id` removes it.
      await assertFails(userDoc('u-last-remove').set(VALID));
      await assertFails(userDoc('u-last-remove').update({ last_household_id: deleteField() }));
    });

    it("refuses writing it into another user's document, or signed out", async () => {
      await seedUser('u-last-victim', { ...VALID, last_household_id: HOUSEHOLD_A });
      await assertFails(
        userDoc('u-last-victim', 'someone-else').set(
          { last_household_id: HOUSEHOLD_B },
          { merge: true },
        ),
      );
      await assertFails(
        userDoc('u-last-victim-new', 'someone-else').set({ last_household_id: HOUSEHOLD_B }),
      );
      await assertFails(
        signedOut()
          .firestore()
          .doc('users/u-last-victim')
          .set({ last_household_id: HOUSEHOLD_B }, { merge: true }),
      );
    });

    it('refuses it once the account has the deleted_at tombstone', async () => {
      await seedUser('u-last-deleted', { locale: 'vi', deleted_at: 1 });
      await assertFails(
        userDoc('u-last-deleted').set({ last_household_id: HOUSEHOLD_A }, { merge: true }),
      );
    });
  });
});

// The server clock the outbox measures (Story 3.12, AD-20): one document,
// `users/{uid}/clock/now`, holding only `at`, the server time of the write.
describe('users/{uid}/clock/now (Story 3.12)', () => {
  function clockDoc(uid: string, as: string = uid, docId = 'now') {
    return testEnv.authenticatedContext(as).firestore().doc(`users/${uid}/clock/${docId}`);
  }

  async function seedClock(uid: string): Promise<void> {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await admin.firestore().doc(`users/${uid}/clock/now`).set({ at: Timestamp.fromMillis(1) });
    });
  }

  it('the owner can create it with the server time, write it again and read it', async () => {
    const ref = clockDoc('u-clock');
    await assertSucceeds(ref.set({ at: serverTimestamp() }));
    await assertSucceeds(ref.set({ at: serverTimestamp() }));
    await assertSucceeds(ref.update({ at: serverTimestamp() }));
    await assertSucceeds(ref.set({ at: serverTimestamp() }, { merge: true }));
    const snapshot = await assertSucceeds(ref.get());
    assert.equal(typeof (snapshot.get('at') as Timestamp).toMillis(), 'number');
  });

  it('the owner can read it before it exists', async () => {
    await assertSucceeds(clockDoc('u-clock-never').get());
  });

  it('refuses a time that is not the server time of the write', async () => {
    await assertFails(clockDoc('u-clock-client').set({ at: Timestamp.fromMillis(5) }));
    await assertFails(clockDoc('u-clock-client').set({ at: Timestamp.now() }));
    await assertFails(clockDoc('u-clock-client').set({ at: 'now' }));
    await assertFails(clockDoc('u-clock-client').set({ at: null }));
    await seedClock('u-clock-client-update');
    await assertFails(clockDoc('u-clock-client-update').update({ at: Timestamp.fromMillis(5) }));
  });

  it('refuses another key, or a missing at', async () => {
    await assertFails(clockDoc('u-clock-shape').set({ at: serverTimestamp(), extra: 1 }));
    await assertFails(clockDoc('u-clock-shape').set({ other: serverTimestamp() }));
    await assertFails(clockDoc('u-clock-shape').set({}));
    await seedClock('u-clock-shape-update');
    const ref = clockDoc('u-clock-shape-update');
    await assertFails(ref.update({ at: serverTimestamp(), extra: 1 }));
    await assertFails(ref.set({ extra: 1 }, { merge: true }));
    await assertFails(ref.set({ other: serverTimestamp() }));
  });

  it('refuses a document other than now', async () => {
    await assertFails(clockDoc('u-clock-other', 'u-clock-other', 'later').set({ at: serverTimestamp() }));
    await assertFails(clockDoc('u-clock-other', 'u-clock-other', 'later').get());
  });

  it("refuses reading or writing another user's clock", async () => {
    await seedClock('u-clock-victim');
    await assertFails(clockDoc('u-clock-victim', 'someone-else').get());
    await assertFails(clockDoc('u-clock-victim', 'someone-else').set({ at: serverTimestamp() }));
    await assertFails(clockDoc('u-clock-victim', 'someone-else').update({ at: serverTimestamp() }));
    await assertFails(clockDoc('u-clock-victim-new', 'someone-else').set({ at: serverTimestamp() }));
  });

  it('refuses a signed-out client', async () => {
    await seedClock('u-clock-signed-out');
    const ref = signedOut().firestore().doc('users/u-clock-signed-out/clock/now');
    await assertFails(ref.get());
    await assertFails(ref.set({ at: serverTimestamp() }));
    await assertFails(ref.update({ at: serverTimestamp() }));
    await assertFails(ref.delete());
  });

  it('nobody deletes it, not even the owner', async () => {
    await seedClock('u-clock-delete');
    await assertFails(clockDoc('u-clock-delete').delete());
  });

  it('nobody lists the clock collection, not even the owner', async () => {
    await seedClock('u-clock-list');
    await assertFails(clockDoc('u-clock-list').parent.get());
    await assertFails(clockDoc('u-clock-list').parent.where('at', '>', Timestamp.fromMillis(0)).get());
  });
});

// The note suggestions of one user (Story 3.15):
// `users/{uid}/note_suggestions/{id}` holding exactly `id`, `household_id`,
// `text` and `last_used_at`, listed only with a `limit` of at most 500,
// deleted only by the owner (Story 13.4).
describe('users/{uid}/note_suggestions (Story 3.15)', () => {
  const HOUSEHOLD = '0190a0b0-0000-7000-8000-00000000aa01';
  const OTHER_HOUSEHOLD = '0190a0b0-0000-7000-8000-00000000aa02';
  let next = 0;

  /** A new lowercase UUID v7 for a suggestion. */
  function newSuggestionId(): string {
    next++;
    return `0190a0b0-0000-7000-8000-${next.toString(16).padStart(12, '0')}`;
  }

  function suggestionsOf(uid: string, as: string = uid) {
    return testEnv.authenticatedContext(as).firestore().collection(`users/${uid}/note_suggestions`);
  }

  function suggestion(id: string, overrides: Record<string, unknown> = {}): Record<string, unknown> {
    return {
      id,
      household_id: HOUSEHOLD,
      text: 'Đi chợ Big C',
      last_used_at: Timestamp.fromMillis(1_700_000_000_000),
      ...overrides,
    };
  }

  async function seedSuggestion(uid: string, id: string = newSuggestionId()): Promise<string> {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await admin.firestore().doc(`users/${uid}/note_suggestions/${id}`).set(suggestion(id));
    });
    return id;
  }

  it('the owner creates, rewrites and reads one', async () => {
    const id = newSuggestionId();
    const ref = suggestionsOf('u-ns').doc(id);
    await assertSucceeds(ref.set(suggestion(id)));
    await assertSucceeds(
      ref.set(suggestion(id, { text: 'đi chợ big c', last_used_at: Timestamp.fromMillis(1_800_000_000_000) })),
    );
    await assertSucceeds(ref.update({ text: 'Đi chợ', last_used_at: Timestamp.now() }));
    const snapshot = await assertSucceeds(ref.get());
    assert.equal(snapshot.get('text'), 'Đi chợ');
  });

  it('accepts text of 1 and of 500 characters', async () => {
    const short = newSuggestionId();
    await assertSucceeds(suggestionsOf('u-ns-size').doc(short).set(suggestion(short, { text: 'x' })));
    const long = newSuggestionId();
    await assertSucceeds(suggestionsOf('u-ns-size').doc(long).set(suggestion(long, { text: 'x'.repeat(500) })));
  });

  it('counts precomposed Vietnamese letters as one character each, as the app does', async () => {
    // 'ệ' (U+1EC7) is one UTF-16 code unit, the length the app checks.
    const collection = suggestionsOf('u-ns-size-vi');
    const fits = newSuggestionId();
    await assertSucceeds(collection.doc(fits).set(suggestion(fits, { text: 'ệ'.repeat(500) })));
    const tooLong = newSuggestionId();
    await assertFails(collection.doc(tooLong).set(suggestion(tooLong, { text: 'ệ'.repeat(501) })));
  });

  it('the owner lists them with a limit of at most 500', async () => {
    await seedSuggestion('u-ns-list');
    const collection = suggestionsOf('u-ns-list');
    await assertSucceeds(
      collection.where('household_id', '==', HOUSEHOLD).orderBy('last_used_at', 'desc').limit(500).get(),
    );
    await assertSucceeds(collection.limit(5).get());
  });

  it('refuses a list without a limit or with a limit above 500', async () => {
    await seedSuggestion('u-ns-nolimit');
    const collection = suggestionsOf('u-ns-nolimit');
    await assertFails(collection.get());
    await assertFails(collection.where('household_id', '==', HOUSEHOLD).orderBy('last_used_at', 'desc').get());
    await assertFails(collection.limit(501).get());
  });

  it("refuses reading, listing or writing another user's suggestions", async () => {
    const id = await seedSuggestion('u-ns-victim');
    const other = suggestionsOf('u-ns-victim', 'someone-else');
    await assertFails(other.doc(id).get());
    await assertFails(other.limit(5).get());
    await assertFails(other.doc(id).set(suggestion(id)));
    await assertFails(other.doc(id).update({ text: 'x' }));
    const fresh = newSuggestionId();
    await assertFails(other.doc(fresh).set(suggestion(fresh)));
  });

  it('refuses a signed-out client', async () => {
    const id = await seedSuggestion('u-ns-signed-out');
    const collection = signedOut().firestore().collection('users/u-ns-signed-out/note_suggestions');
    await assertFails(collection.doc(id).get());
    await assertFails(collection.limit(5).get());
    await assertFails(collection.doc(id).set(suggestion(id)));
    await assertFails(collection.doc(id).delete());
  });

  it('refuses an unknown key or a missing one', async () => {
    const id = newSuggestionId();
    const ref = suggestionsOf('u-ns-keys').doc(id);
    await assertFails(ref.set({ ...suggestion(id), extra: 1 }));
    for (const key of ['id', 'household_id', 'text', 'last_used_at']) {
      const data = suggestion(id);
      delete data[key];
      await assertFails(ref.set(data));
    }
    const seeded = await seedSuggestion('u-ns-keys');
    const stored = suggestionsOf('u-ns-keys').doc(seeded);
    await assertFails(stored.update({ extra: 1 }));
    await assertFails(stored.update({ text: deleteField() }));
  });

  it('refuses empty, too long or non-string text', async () => {
    const collection = suggestionsOf('u-ns-text');
    for (const text of ['', 'x'.repeat(501), 42, null, ['Đi chợ']]) {
      const id = newSuggestionId();
      await assertFails(collection.doc(id).set(suggestion(id, { text })));
    }
    const seeded = await seedSuggestion('u-ns-text');
    await assertFails(collection.doc(seeded).update({ text: '' }));
    await assertFails(collection.doc(seeded).update({ text: 'x'.repeat(501) }));
  });

  it('refuses an id that is wrong or not the document ID', async () => {
    const id = newSuggestionId();
    const collection = suggestionsOf('u-ns-id');
    await assertFails(collection.doc(id).set(suggestion(id, { id: newSuggestionId() })));
    await assertFails(collection.doc(id).set(suggestion(id, { id: id.toUpperCase() })));
    const v4 = '0190a0b0-0000-4000-8000-0000000000ff';
    await assertFails(collection.doc(v4).set(suggestion(v4)));
    await assertFails(collection.doc('not-a-uuid').set(suggestion('not-a-uuid')));
    const seeded = await seedSuggestion('u-ns-id');
    await assertFails(collection.doc(seeded).update({ id: newSuggestionId() }));
  });

  it('refuses a wrong household_id, and changing it', async () => {
    const collection = suggestionsOf('u-ns-hid');
    for (const householdId of ['not-a-uuid', HOUSEHOLD.toUpperCase(), '', 7, null]) {
      const id = newSuggestionId();
      await assertFails(collection.doc(id).set(suggestion(id, { household_id: householdId })));
    }
    const seeded = await seedSuggestion('u-ns-hid');
    await assertFails(collection.doc(seeded).update({ household_id: OTHER_HOUSEHOLD }));
    await assertFails(collection.doc(seeded).set(suggestion(seeded, { household_id: OTHER_HOUSEHOLD })));
  });

  it('refuses last_used_at that is not a timestamp', async () => {
    for (const lastUsedAt of ['2026-12-02', 1_700_000_000_000, null]) {
      const id = newSuggestionId();
      await assertFails(suggestionsOf('u-ns-time').doc(id).set(suggestion(id, { last_used_at: lastUsedAt })));
    }
  });

  it('only the owner deletes one (Story 13.4)', async () => {
    const id = await seedSuggestion('u-ns-delete');
    await assertFails(suggestionsOf('u-ns-delete', 'someone-else').doc(id).delete());
    await assertFails(signedOut().firestore().doc(`users/u-ns-delete/note_suggestions/${id}`).delete());
    await assertSucceeds(suggestionsOf('u-ns-delete').doc(id).delete());
  });

  it('the owner deletes a batch of them (Story 13.4)', async () => {
    const ids = [await seedSuggestion('u-ns-clear'), await seedSuggestion('u-ns-clear')];
    const db = testEnv.authenticatedContext('u-ns-clear').firestore();
    const batch = db.batch();
    for (const id of ids) batch.delete(db.doc(`users/u-ns-clear/note_suggestions/${id}`));
    await assertSucceeds(batch.commit());
  });
});

// The reminder of one user on one device (Stories 12.2, 12.3):
// `users/{uid}/devices/{deviceId}` holding `reminder_enabled`,
// `reminder_hour` and `reminder_minute`, and on the web `push_token` and
// `time_zone`; only that user reads and writes it, nobody lists or deletes it
// from a client.
describe('users/{uid}/devices (Stories 12.2, 12.3)', () => {
  const DEVICE = '0190a0b0-0000-7000-8000-00000000dd01';
  const OTHER_DEVICE = '0190a0b0-0000-7000-8000-00000000dd02';
  const reminder = (overrides: Record<string, unknown> = {}): Record<string, unknown> => ({
    reminder_enabled: true,
    reminder_hour: 20,
    reminder_minute: 0,
    ...overrides,
  });
  const devicesOf = (uid: string, as: string = uid) =>
    testEnv.authenticatedContext(as).firestore().collection(`users/${uid}/devices`);

  it('the owner creates, merges and reads a device document', async () => {
    const ref = devicesOf('u-dev').doc(DEVICE);
    await assertSucceeds(ref.set(reminder(), { merge: true }));
    await assertSucceeds(ref.set(reminder({ reminder_hour: 7, reminder_minute: 45 }), { merge: true }));
    await assertSucceeds(ref.set(reminder({ reminder_enabled: false }), { merge: true }));
    await assertSucceeds(ref.get());
  });

  it('refuses a device ID that is not a lowercase UUID v7', async () => {
    await assertFails(devicesOf('u-dev').doc('d1').set(reminder()));
    await assertFails(devicesOf('u-dev').doc(DEVICE.toUpperCase()).set(reminder()));
  });

  it('refuses a missing, extra or wrongly typed field', async () => {
    const ref = devicesOf('u-dev').doc(OTHER_DEVICE);
    await assertFails(ref.set({ reminder_enabled: true }));
    await assertFails(ref.set(reminder({ note: 'abc' })));
    await assertFails(ref.set(reminder({ reminder_enabled: 'yes' })));
    await assertFails(ref.set(reminder({ reminder_hour: 20.5 })));
    await assertFails(ref.set(reminder({ reminder_hour: '20' })));
  });

  it('refuses an hour or minute out of range', async () => {
    const ref = devicesOf('u-dev').doc(OTHER_DEVICE);
    await assertFails(ref.set(reminder({ reminder_hour: 24 })));
    await assertFails(ref.set(reminder({ reminder_hour: -1 })));
    await assertFails(ref.set(reminder({ reminder_minute: 60 })));
    await assertFails(ref.set(reminder({ reminder_minute: -1 })));
    await assertSucceeds(ref.set(reminder({ reminder_hour: 23, reminder_minute: 59 })));
    await assertSucceeds(ref.set(reminder({ reminder_hour: 0, reminder_minute: 0 })));
  });

  it('refuses to change a field the server owns', async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await admin
        .firestore()
        .doc(`users/u-dev2/devices/${DEVICE}`)
        .set(reminder({ reminder_last_sent_on: '2026-12-08' }));
    });
    const ref = devicesOf('u-dev2').doc(DEVICE);
    await assertSucceeds(ref.set(reminder({ reminder_hour: 9 }), { merge: true }));
    await assertFails(ref.update({ reminder_last_sent_on: '2026-12-09' }));
    await assertFails(ref.update({ reminder_last_sent_on: deleteField() }));
  });

  it('the owner keeps the Web Push token and time zone of the browser', async () => {
    const ref = devicesOf('u-dev4').doc(DEVICE);
    await assertSucceeds(ref.set(reminder({ push_token: 'tok-1', time_zone: 'Asia/Ho_Chi_Minh' })));
    await assertSucceeds(ref.set(reminder({ push_token: 'tok-2' }), { merge: true }));
    await assertSucceeds(ref.update({ push_token: deleteField() }));
    await assertSucceeds(ref.get());
  });

  it('refuses a Web Push token or time zone of the wrong shape', async () => {
    const ref = devicesOf('u-dev4').doc(OTHER_DEVICE);
    await assertFails(ref.set(reminder({ push_token: '' })));
    await assertFails(ref.set(reminder({ push_token: 7 })));
    await assertFails(ref.set(reminder({ push_token: 'x'.repeat(4097) })));
    await assertFails(ref.set(reminder({ time_zone: '' })));
    await assertFails(ref.set(reminder({ time_zone: 'x'.repeat(65) })));
    await assertSucceeds(ref.set(reminder({ push_token: 'x'.repeat(4096), time_zone: 'UTC' })));
  });

  it('the owner sets announcements_enabled, a bool, and never the server topic field', async () => {
    const ref = devicesOf('u-dev6').doc(DEVICE);
    await assertSucceeds(ref.set(reminder({ announcements_enabled: false })));
    await assertSucceeds(ref.set(reminder({ announcements_enabled: true }), { merge: true }));
    await assertSucceeds(ref.update({ announcements_enabled: false }));
    await assertFails(ref.update({ announcements_enabled: 'no' }));
    await assertFails(ref.update({ announcements_enabled: null }));
    await assertFails(devicesOf('u-dev6').doc(OTHER_DEVICE).set(reminder({ announcements_enabled: 1 })));
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await admin
        .firestore()
        .doc(`users/u-dev6/devices/${DEVICE}`)
        .set(reminder({ announcement_topic: 'announcements_vi' }));
    });
    await assertSucceeds(ref.update({ announcements_enabled: true }));
    await assertFails(ref.update({ announcement_topic: 'announcements_en' }));
    await assertFails(ref.update({ announcement_topic: deleteField() }));
    await assertFails(devicesOf('u-dev6').doc(OTHER_DEVICE).set(reminder({ announcement_topic: 'x' })));
  });

  it('refuses another user for announcements_enabled', async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await admin.firestore().doc(`users/u-dev7/devices/${DEVICE}`).set(reminder());
    });
    await assertFails(
      devicesOf('u-dev7', 'someone-else').doc(DEVICE).update({ announcements_enabled: false }),
    );
  });

  it('refuses a token update on a device that has no document', async () => {
    const ref = devicesOf('u-dev5').doc(DEVICE);
    await assertFails(ref.update({ push_token: 'tok' }));
  });

  it('refuses other users, signed-out users, lists and deletes', async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await admin.firestore().doc(`users/u-dev3/devices/${DEVICE}`).set(reminder());
    });
    const other = devicesOf('u-dev3', 'someone-else');
    await assertFails(other.doc(DEVICE).get());
    await assertFails(other.doc(DEVICE).set(reminder({ reminder_hour: 1 })));
    await assertFails(
      signedOut().firestore().collection('users/u-dev3/devices').doc(DEVICE).get(),
    );
    const owner = devicesOf('u-dev3');
    await assertFails(owner.get());
    await assertFails(owner.doc(DEVICE).delete());
  });

  it('refuses every write once the account is deleted', async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await admin.firestore().doc('users/u-dev-gone').set({ deleted_at: Timestamp.fromMillis(5) });
    });
    await assertFails(devicesOf('u-dev-gone').doc(DEVICE).set(reminder()));
  });
});

// A deleted account (Story 5.4): `deleteAccount` leaves `users/{uid}` with
// only the `deleted_at` tombstone and ends every membership of the uid in
// the same commit, while its ID token may stay valid for up to an hour.
// Every write of that uid is refused: its own documents by the tombstone,
// the household paths because its membership is no longer `active`.
describe('a deleted account (Story 5.4)', () => {
  const GONE = 'u-gone';
  const HOUSEHOLD = 'hh-gone';
  const SUGGESTION = '0190a0b0-0000-7000-8000-0000000000e1';
  const NEW_SUGGESTION = '0190a0b0-0000-7000-8000-0000000000e2';
  const HOUSEHOLD_ID = '0190a0b0-0000-7000-8000-00000000aa01';

  function suggestion(id: string): Record<string, unknown> {
    return { id, household_id: HOUSEHOLD_ID, text: 'Đi chợ', last_used_at: Timestamp.fromMillis(1) };
  }

  before(async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      const db = admin.firestore();
      await db
        .doc(`users/${GONE}`)
        .set({ deleted_at: Timestamp.fromMillis(5), server_updated_at: Timestamp.fromMillis(5) });
      await db.doc(`users/${GONE}/clock/now`).set({ at: Timestamp.fromMillis(1) });
      await db.doc(`users/${GONE}/note_suggestions/${SUGGESTION}`).set(suggestion(SUGGESTION));
      await db.doc(`users/u-alive/clock/now`).set({ at: Timestamp.fromMillis(1) });
      await db.doc('users/u-alive').set({ locale: 'vi' });
      await db.doc(`households/${HOUSEHOLD}`).set({ id: HOUSEHOLD, owner_uid: 'u-new-owner', deleted_at: null });
      await db
        .doc(`households/${HOUSEHOLD}/members/u-new-owner`)
        .set({ uid: 'u-new-owner', role: 'owner', status: 'active' });
      await db.doc(`households/${HOUSEHOLD}/members/${GONE}`).set({
        uid: GONE,
        role: 'editor',
        status: 'left',
        membership_id: 'm-gone',
        display_name: 'Thành viên cũ',
        server_updated_at: Timestamp.fromMillis(5),
      });
    });
  });

  function gone() {
    return testEnv.authenticatedContext(GONE).firestore();
  }

  it('still reads its own tombstone, which the app watches to finish the deletion', async () => {
    await assertSucceeds(gone().doc(`users/${GONE}`).get());
  });

  it('refuses writing users/{uid}', async () => {
    await assertFails(gone().doc(`users/${GONE}`).set({ locale: 'en' }, { merge: true }));
    await assertFails(gone().doc(`users/${GONE}`).set({ locale: 'en' }));
  });

  it('refuses writing the clock', async () => {
    await assertFails(gone().doc(`users/${GONE}/clock/now`).set({ at: serverTimestamp() }));
    await assertFails(gone().doc(`users/${GONE}/clock/now`).update({ at: serverTimestamp() }));
  });

  it('refuses deleting a note suggestion', async () => {
    await assertFails(gone().doc(`users/${GONE}/note_suggestions/${SUGGESTION}`).delete());
  });

  it('refuses writing a note suggestion, new or stored', async () => {
    await assertFails(gone().doc(`users/${GONE}/note_suggestions/${NEW_SUGGESTION}`).set(suggestion(NEW_SUGGESTION)));
    await assertFails(gone().doc(`users/${GONE}/note_suggestions/${SUGGESTION}`).set(suggestion(SUGGESTION)));
    await assertFails(
      gone().doc(`users/${GONE}/note_suggestions/${SUGGESTION}`).update({ text: 'x', last_used_at: Timestamp.now() }),
    );
  });

  it('refuses changing its own member document, which left', async () => {
    await assertFails(
      gone()
        .doc(`households/${HOUSEHOLD}/members/${GONE}`)
        .update({ display_name: 'Lan', server_updated_at: serverTimestamp() }),
    );
  });

  it('refuses writing the book of the household, or reading the household', async () => {
    await assertFails(
      gone()
        .doc(`households/${HOUSEHOLD}/categories/c-gone`)
        .set({ id: 'c-gone', name: 'Ăn uống', kind: 'expense', deleted_at: null }),
    );
    await assertFails(gone().doc(`households/${HOUSEHOLD}`).get());
  });

  it('an account with a user document but no tombstone still writes its clock and suggestions', async () => {
    const alive = testEnv.authenticatedContext('u-alive').firestore();
    await assertSucceeds(alive.doc('users/u-alive/clock/now').set({ at: serverTimestamp() }));
    await assertSucceeds(alive.doc(`users/u-alive/note_suggestions/${NEW_SUGGESTION}`).set(suggestion(NEW_SUGGESTION)));
  });
});

// Household paths (Story 2.1). One live household with an owner, an editor,
// a viewer and a member who left; one deleted household whose owner is
// still `active`; and an outsider who belongs to neither.
const LIVE = 'hh-live';
const DELETED = 'hh-deleted';
const OWNER = 'hh-owner';
const EDITOR = 'hh-editor';
const VIEWER = 'hh-viewer';
const LEFT = 'hh-left';
const OUTSIDER = 'hh-outsider';
const DELETED_OWNER = 'hh-deleted-owner';
const ACTIVE_MEMBERS = [OWNER, EDITOR, VIEWER] as const;
/** Signed-in users who must not read the live household. */
const NOT_MEMBERS = [LEFT, OUTSIDER, DELETED_OWNER] as const;

function as(uid: string) {
  return testEnv.authenticatedContext(uid).firestore();
}

function memberData(uid: string, role: string, status = 'active'): Record<string, unknown> {
  return {
    uid,
    role,
    status,
    membership_id: `m-${uid}`,
    write_locked: false,
    is_child: false,
    display_name: null,
    joined_at: Timestamp.fromMillis(1),
    server_updated_at: Timestamp.fromMillis(1),
  };
}

/** Seeds both households, as `createHousehold` (Admin SDK) would. */
async function seedHouseholds(): Promise<void> {
  await testEnv.withSecurityRulesDisabled(async (admin) => {
    const db = admin.firestore();
    const seedHousehold = async (
      hid: string,
      deletedAt: Timestamp | null,
      members: [string, string, string][],
    ) => {
      await db.doc(`households/${hid}`).set({
        id: hid,
        name: 'Nhà Minh',
        owner_uid: members[0]![0],
        deleted_at: deletedAt,
      });
      for (const [uid, role, status] of members) {
        await db.doc(`households/${hid}/members/${uid}`).set(memberData(uid, role, status));
        await db.doc(`households/${hid}/memberships/m-${uid}`).set({ id: `m-${uid}`, uid, status });
      }
      await db.doc(`households/${hid}/settings/period`).set({ start_day: 1 });
      await db.doc(`households/${hid}/settings/currency`).set({ main_currency: 'VND' });
      await db.doc(`households/${hid}/settings/display`).set({ seeded: true });
      await db
        .doc(`households/${hid}/categories/c1`)
        .set({ id: 'c1', name: 'Ăn uống', kind: 'expense', deleted_at: null });
    };
    await seedHousehold(LIVE, null, [
      [OWNER, 'owner', 'active'],
      [EDITOR, 'editor', 'active'],
      [VIEWER, 'viewer', 'active'],
      [LEFT, 'editor', 'left'],
    ]);
    await seedHousehold(DELETED, Timestamp.fromMillis(2), [[DELETED_OWNER, 'owner', 'active']]);
  });
}

describe('households/{hid} (Story 2.1)', () => {
  before(seedHouseholds);

  for (const uid of ACTIVE_MEMBERS) {
    it(`an active member (${uid}) can get the household`, async () => {
      await assertSucceeds(as(uid).doc(`households/${LIVE}`).get());
    });
  }

  for (const uid of NOT_MEMBERS) {
    it(`${uid} cannot get the household`, async () => {
      await assertFails(as(uid).doc(`households/${LIVE}`).get());
    });
  }

  it('a signed-out client cannot get it', async () => {
    await assertFails(signedOut().firestore().doc(`households/${LIVE}`).get());
  });

  it('nobody can get a deleted household, not even its active owner', async () => {
    await assertFails(as(DELETED_OWNER).doc(`households/${DELETED}`).get());
  });

  it('nobody can list households', async () => {
    await assertFails(as(OWNER).collection('households').get());
    await assertFails(as(OWNER).collection('households').where('owner_uid', '==', OWNER).get());
  });

  it('no client can create, change or delete a household, not even its owner', async () => {
    for (const uid of [...ACTIVE_MEMBERS, OUTSIDER]) {
      const db = as(uid);
      await assertFails(
        db.doc('households/hh-new').set({ id: 'hh-new', name: 'Nhà', owner_uid: uid, deleted_at: null }),
      );
      await assertFails(db.doc(`households/${LIVE}`).update({ name: 'Nhà khác' }));
      await assertFails(db.doc(`households/${LIVE}`).update({ deleted_at: serverTimestamp() }));
      await assertFails(db.doc(`households/${LIVE}`).delete());
    }
    await assertFails(signedOut().firestore().doc('households/hh-new2').set({ name: 'Nhà' }));
  });
});

describe('households/{hid}/members/{uid} (Story 2.1)', () => {
  before(seedHouseholds);

  for (const uid of ACTIVE_MEMBERS) {
    it(`an active member (${uid}) can get and list every member`, async () => {
      const db = as(uid);
      await assertSucceeds(db.doc(`households/${LIVE}/members/${OWNER}`).get());
      await assertSucceeds(db.doc(`households/${LIVE}/members/${LEFT}`).get());
      await assertSucceeds(db.collection(`households/${LIVE}/members`).get());
    });
  }

  for (const uid of NOT_MEMBERS) {
    it(`${uid} cannot get another member or list the members`, async () => {
      const db = as(uid);
      await assertFails(db.doc(`households/${LIVE}/members/${OWNER}`).get());
      await assertFails(db.collection(`households/${LIVE}/members`).get());
    });
  }

  it('a signed-out client cannot read members', async () => {
    const db = signedOut().firestore();
    await assertFails(db.doc(`households/${LIVE}/members/${OWNER}`).get());
    await assertFails(db.collection(`households/${LIVE}/members`).get());
  });

  it('the active owner of a deleted household cannot list its members', async () => {
    await assertFails(as(DELETED_OWNER).collection(`households/${DELETED}/members`).get());
  });

  it('a member who left can still get their own member document, and nobody else’s', async () => {
    await assertSucceeds(as(LEFT).doc(`households/${LIVE}/members/${LEFT}`).get());
    await assertFails(as(LEFT).doc(`households/${LIVE}/members/${EDITOR}`).get());
  });

  it('an active member can change their own public fields with server_updated_at', async () => {
    const ref = as(EDITOR).doc(`households/${LIVE}/members/${EDITOR}`);
    await assertSucceeds(ref.update({ display_name: 'Lan', server_updated_at: serverTimestamp() }));
    await assertSucceeds(ref.update({ display_name: 'Ạ'.repeat(50), server_updated_at: serverTimestamp() }));
    await assertSucceeds(ref.update({ display_name: null, server_updated_at: serverTimestamp() }));
    await assertSucceeds(ref.update({ accepts_private_transfers: true, server_updated_at: serverTimestamp() }));
    await assertSucceeds(ref.update({ private_receiving_currency: 'USD', server_updated_at: serverTimestamp() }));
    await assertSucceeds(
      ref.set(
        {
          display_name: 'Lan',
          accepts_private_transfers: false,
          private_receiving_currency: 'VND',
          server_updated_at: serverTimestamp(),
        },
        { merge: true },
      ),
    );
    await assertSucceeds(
      as(OWNER)
        .doc(`households/${LIVE}/members/${OWNER}`)
        .update({ display_name: 'Minh', server_updated_at: serverTimestamp() }),
    );
  });

  it('refuses a self change without server_updated_at, or with a client time', async () => {
    const ref = as(VIEWER).doc(`households/${LIVE}/members/${VIEWER}`);
    await assertFails(ref.update({ display_name: 'Mai' }));
    await assertFails(ref.update({ display_name: 'Mai', server_updated_at: Timestamp.fromMillis(5) }));
  });

  it('refuses invalid values of the public fields', async () => {
    const ref = as(VIEWER).doc(`households/${LIVE}/members/${VIEWER}`);
    const invalid: Record<string, unknown>[] = [
      { display_name: '' },
      { display_name: 'a'.repeat(51) },
      { display_name: 42 },
      { accepts_private_transfers: 'yes' },
      { accepts_private_transfers: null },
      { private_receiving_currency: 'usd' },
      { private_receiving_currency: 'USDT' },
      { private_receiving_currency: null },
    ];
    for (const data of invalid) {
      await assertFails(ref.update({ ...data, server_updated_at: serverTimestamp() }));
    }
  });

  it('refuses changing a field only Commands write, even on one’s own document', async () => {
    const ref = as(EDITOR).doc(`households/${LIVE}/members/${EDITOR}`);
    const serverFields: Record<string, unknown>[] = [
      { role: 'owner' },
      { status: 'left' },
      { membership_id: 'm-other' },
      { write_locked: true },
      { is_child: true },
      { uid: OWNER },
      { joined_at: serverTimestamp() },
      { extra: 1 },
    ];
    for (const data of serverFields) {
      await assertFails(ref.update({ ...data, server_updated_at: serverTimestamp() }));
    }
    // A full set without merge would remove the server fields.
    await assertFails(ref.set({ display_name: 'Lan', server_updated_at: serverTimestamp() }));
  });

  it("refuses changing another member's document, even as owner", async () => {
    for (const uid of [OWNER, OUTSIDER]) {
      await assertFails(
        as(uid)
          .doc(`households/${LIVE}/members/${EDITOR}`)
          .update({ display_name: 'X', server_updated_at: serverTimestamp() }),
      );
    }
  });

  it('refuses a self change by a member who left, or in a deleted household', async () => {
    await assertFails(
      as(LEFT)
        .doc(`households/${LIVE}/members/${LEFT}`)
        .update({ display_name: 'X', server_updated_at: serverTimestamp() }),
    );
    await assertFails(
      as(DELETED_OWNER)
        .doc(`households/${DELETED}/members/${DELETED_OWNER}`)
        .update({ display_name: 'X', server_updated_at: serverTimestamp() }),
    );
  });

  it('no member writes household_deleted_at, not even on their own document (Story 5.3)', async () => {
    for (const uid of ACTIVE_MEMBERS) {
      await assertFails(
        as(uid)
          .doc(`households/${LIVE}/members/${uid}`)
          .update({ household_deleted_at: serverTimestamp(), server_updated_at: serverTimestamp() }),
      );
    }
    await assertFails(
      as(OWNER)
        .doc(`households/${LIVE}/members/${EDITOR}`)
        .update({ household_deleted_at: serverTimestamp(), server_updated_at: serverTimestamp() }),
    );
  });

  it('no member writes past_membership_ids, alone or with display_name, not even the owner (Story 6.6)', async () => {
    for (const uid of ACTIVE_MEMBERS) {
      const ref = as(uid).doc(`households/${LIVE}/members/${uid}`);
      await assertFails(ref.update({ past_membership_ids: ['m-old'], server_updated_at: serverTimestamp() }));
      await assertFails(
        ref.update({ display_name: 'Lan', past_membership_ids: ['m-old'], server_updated_at: serverTimestamp() }),
      );
      await assertFails(
        ref.set({ display_name: 'Lan', past_membership_ids: [], server_updated_at: serverTimestamp() }, { merge: true }),
      );
    }
    await assertFails(
      as(OWNER)
        .doc(`households/${LIVE}/members/${EDITOR}`)
        .update({ past_membership_ids: ['m-old'], server_updated_at: serverTimestamp() }),
    );
  });

  it('no client creates or deletes a member, not even for itself', async () => {
    await assertFails(as(OUTSIDER).doc(`households/${LIVE}/members/${OUTSIDER}`).set(memberData(OUTSIDER, 'owner')));
    await assertFails(as(OWNER).doc(`households/${LIVE}/members/${OUTSIDER}`).set(memberData(OUTSIDER, 'viewer')));
    await assertFails(as(EDITOR).doc(`households/${LIVE}/members/${EDITOR}`).delete());
    await assertFails(as(OWNER).doc(`households/${LIVE}/members/${EDITOR}`).delete());
  });
});

describe('collection group members (Story 2.1)', () => {
  before(seedHouseholds);

  it('a user can query their own member documents across households', async () => {
    await assertSucceeds(as(OWNER).collectionGroup('members').where('uid', '==', OWNER).get());
    await assertSucceeds(as(OUTSIDER).collectionGroup('members').where('uid', '==', OUTSIDER).get());
  });

  it('includes documents whose membership ended or whose household was deleted', async () => {
    const left = await assertSucceeds(as(LEFT).collectionGroup('members').where('uid', '==', LEFT).get());
    if (left.size !== 1 || left.docs[0]!.get('status') !== 'left') {
      throw new Error('the member who left should see their own document');
    }
    await assertSucceeds(as(DELETED_OWNER).collectionGroup('members').where('uid', '==', DELETED_OWNER).get());
  });

  it('a member of a household that deleteHousehold deleted reads their own tombstone (Story 5.3)', async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await admin
        .firestore()
        .doc(`households/${DELETED}/members/${DELETED_OWNER}`)
        .update({ household_deleted_at: Timestamp.fromMillis(2), server_updated_at: Timestamp.fromMillis(2) });
    });
    const own = await assertSucceeds(
      as(DELETED_OWNER).collectionGroup('members').where('uid', '==', DELETED_OWNER).get(),
    );
    if (own.size !== 1 || !(own.docs[0]!.get('household_deleted_at') instanceof Timestamp)) {
      throw new Error('the member should see household_deleted_at on their own document');
    }
    // The household and its other paths stay closed.
    await assertFails(as(DELETED_OWNER).doc(`households/${DELETED}`).get());
    await assertFails(as(DELETED_OWNER).doc(`households/${DELETED}/settings/period`).get());
  });

  it("refuses a query for another user's documents, or without the uid filter", async () => {
    await assertFails(as(OUTSIDER).collectionGroup('members').where('uid', '==', OWNER).get());
    await assertFails(as(OWNER).collectionGroup('members').where('uid', '==', EDITOR).get());
    await assertFails(as(OWNER).collectionGroup('members').get());
    await assertFails(as(OWNER).collectionGroup('members').where('role', '==', 'owner').get());
  });

  it('refuses a signed-out query', async () => {
    await assertFails(signedOut().firestore().collectionGroup('members').where('uid', '==', OWNER).get());
  });
});

describe('households/{hid}/memberships/{id} (Story 2.1)', () => {
  before(seedHouseholds);

  for (const uid of ACTIVE_MEMBERS) {
    it(`an active member (${uid}) reads only their own membership`, async () => {
      const db = as(uid);
      const memberships = db.collection(`households/${LIVE}/memberships`);
      await assertSucceeds(db.doc(`households/${LIVE}/memberships/m-${uid}`).get());
      await assertSucceeds(memberships.where('uid', '==', uid).get());
      const other = uid === OWNER ? EDITOR : OWNER;
      await assertFails(db.doc(`households/${LIVE}/memberships/m-${other}`).get());
      await assertFails(memberships.get());
      await assertFails(memberships.where('uid', '==', other).get());
    });
  }

  it('a member who left, an outsider, a signed-out client and a deleted household read nothing', async () => {
    await assertFails(as(LEFT).doc(`households/${LIVE}/memberships/m-${LEFT}`).get());
    await assertFails(as(OUTSIDER).doc(`households/${LIVE}/memberships/m-${OWNER}`).get());
    await assertFails(signedOut().firestore().doc(`households/${LIVE}/memberships/m-${OWNER}`).get());
    await assertFails(as(DELETED_OWNER).doc(`households/${DELETED}/memberships/m-${DELETED_OWNER}`).get());
  });

  it('no client writes a membership, not even the owner', async () => {
    for (const uid of [OWNER, EDITOR, OUTSIDER]) {
      const db = as(uid);
      await assertFails(
        db.doc(`households/${LIVE}/memberships/m-new-${uid}`).set({ id: `m-new-${uid}`, uid, status: 'active' }),
      );
      await assertFails(db.doc(`households/${LIVE}/memberships/m-${uid}`).update({ status: 'left' }));
      await assertFails(db.doc(`households/${LIVE}/memberships/m-${OWNER}`).delete());
    }
  });
});

describe('households/{hid}/settings/{id} (Story 2.1)', () => {
  before(seedHouseholds);

  function settings(uid: string, id: string) {
    return as(uid).doc(`households/${LIVE}/settings/${id}`);
  }

  for (const uid of ACTIVE_MEMBERS) {
    it(`an active member (${uid}) can get and list the settings`, async () => {
      await assertSucceeds(settings(uid, 'period').get());
      await assertSucceeds(settings(uid, 'currency').get());
      await assertSucceeds(as(uid).collection(`households/${LIVE}/settings`).get());
    });
  }

  it('a member who left, an outsider, a signed-out client and a deleted household read nothing', async () => {
    for (const uid of NOT_MEMBERS) {
      await assertFails(settings(uid, 'period').get());
      await assertFails(as(uid).collection(`households/${LIVE}/settings`).get());
    }
    await assertFails(signedOut().firestore().doc(`households/${LIVE}/settings/period`).get());
    await assertFails(as(DELETED_OWNER).doc(`households/${DELETED}/settings/period`).get());
  });

  it('the owner can change the period start day and the main currency', async () => {
    for (const day of [1, 15, 28]) {
      await assertSucceeds(settings(OWNER, 'period').update({ start_day: day, server_updated_at: serverTimestamp() }));
    }
    for (const code of ['USD', 'EUR', 'VND']) {
      await assertSucceeds(
        settings(OWNER, 'currency').update({ main_currency: code, server_updated_at: serverTimestamp() }),
      );
    }
    await assertSucceeds(
      settings(OWNER, 'period').set({ start_day: 1, server_updated_at: serverTimestamp() }, { merge: true }),
    );
  });

  it('an editor, a viewer, a member who left or an outsider cannot change the settings', async () => {
    for (const uid of [EDITOR, VIEWER, LEFT, OUTSIDER]) {
      await assertFails(settings(uid, 'period').update({ start_day: 2, server_updated_at: serverTimestamp() }));
      await assertFails(
        settings(uid, 'currency').update({ main_currency: 'USD', server_updated_at: serverTimestamp() }),
      );
    }
  });

  it('the owner of a deleted household cannot change its settings', async () => {
    await assertFails(
      as(DELETED_OWNER)
        .doc(`households/${DELETED}/settings/period`)
        .update({ start_day: 2, server_updated_at: serverTimestamp() }),
    );
  });

  it('refuses invalid values, other keys and a missing server_updated_at', async () => {
    const period = settings(OWNER, 'period');
    for (const day of [0, 29, 1.5, '5', null]) {
      await assertFails(period.update({ start_day: day, server_updated_at: serverTimestamp() }));
    }
    await assertFails(period.update({ start_day: 3 }));
    await assertFails(period.update({ start_day: 3, server_updated_at: Timestamp.fromMillis(5) }));
    await assertFails(period.update({ start_day: 3, extra: 1, server_updated_at: serverTimestamp() }));
    await assertFails(period.update({ main_currency: 'USD', server_updated_at: serverTimestamp() }));
    const currency = settings(OWNER, 'currency');
    for (const code of ['JPY', 'usd', 1, null]) {
      await assertFails(currency.update({ main_currency: code, server_updated_at: serverTimestamp() }));
    }
    await assertFails(currency.update({ start_day: 3, server_updated_at: serverTimestamp() }));
    // A full set without merge removes `main_currency`.
    await assertFails(currency.set({ server_updated_at: serverTimestamp() }));
  });

  it('refuses creating or deleting settings, and writing another settings document', async () => {
    await assertFails(
      as(OWNER).doc(`households/${LIVE}/settings/other`).set({ value: 1, server_updated_at: serverTimestamp() }),
    );
    await assertFails(settings(OWNER, 'display').update({ seeded: false, server_updated_at: serverTimestamp() }));
    await assertFails(settings(OWNER, 'period').delete());
    await assertFails(settings(OWNER, 'currency').delete());
    await assertFails(
      as(OWNER).doc('households/hh-unseeded/settings/period').set({ start_day: 1, server_updated_at: serverTimestamp() }),
    );
  });
});

// The "Danh mục con" switch (Story 3.6): `settings/display` has no document
// until the owner first changes it.

describe('households/{hid}/currencies/{code} (Story 7.8)', () => {
  before(seedHouseholds);

  function currency(uid: string, code: string, hid = LIVE) {
    return as(uid).doc(`households/${hid}/currencies/${code}`);
  }

  const rate = (value: unknown) => ({ fx_to_main: value, server_updated_at: serverTimestamp() });

  it('the owner adds and changes a secondary currency rate', async () => {
    await assertSucceeds(currency(OWNER, 'USD').set(rate('25000.5')));
    await assertSucceeds(currency(OWNER, 'USD').update(rate('25100')));
    await assertSucceeds(currency(OWNER, 'EUR').set(rate('27000.1234')));
  });

  for (const uid of ACTIVE_MEMBERS) {
    it(`an active member (${uid}) reads the rates`, async () => {
      await assertSucceeds(currency(uid, 'USD').get());
      await assertSucceeds(as(uid).collection(`households/${LIVE}/currencies`).get());
    });
  }

  it('a member who left, an outsider, a signed-out client and a deleted household read nothing', async () => {
    for (const uid of NOT_MEMBERS) {
      await assertFails(currency(uid, 'USD').get());
      await assertFails(as(uid).collection(`households/${LIVE}/currencies`).get());
    }
    await assertFails(signedOut().firestore().doc(`households/${LIVE}/currencies/USD`).get());
    await assertFails(currency(DELETED_OWNER, 'USD', DELETED).get());
  });

  it('an editor, a viewer, a member who left, an outsider and the owner of a deleted household cannot write', async () => {
    for (const uid of [EDITOR, VIEWER, LEFT, OUTSIDER]) {
      await assertFails(currency(uid, 'USD').set(rate('25000')));
    }
    await assertFails(currency(DELETED_OWNER, 'USD', DELETED).set(rate('25000')));
    await assertFails(signedOut().firestore().doc(`households/${LIVE}/currencies/USD`).set(rate('25000')));
  });

  it('refuses the main currency, unknown codes, bad rates, other keys and a missing server_updated_at', async () => {
    await assertFails(currency(OWNER, 'VND').set(rate('1')));
    for (const code of ['JPY', 'usd', 'US']) {
      await assertFails(currency(OWNER, code).set(rate('25000')));
    }
    for (const value of [25000, null, '', '0', '0.0', '00.00', '-1', '1e3', '1,5', '1.', '.5', ' 5', '1.12345678901']) {
      await assertFails(currency(OWNER, 'EUR').set(rate(value)));
    }
    await assertFails(currency(OWNER, 'EUR').set({ fx_to_main: '27000' }));
    await assertFails(currency(OWNER, 'EUR').set({ fx_to_main: '27000', server_updated_at: Timestamp.fromMillis(5) }));
    await assertFails(currency(OWNER, 'EUR').set({ ...rate('27000'), extra: 1 }));
    await assertFails(currency(OWNER, 'USD').update({ ...rate('25000'), extra: 1 }));
  });

  it('nobody deletes a currency', async () => {
    await assertFails(currency(OWNER, 'USD').delete());
  });

  describe('rate_source and rate_source_at (Story 16.4)', () => {
    const sourced = (value: string, extra: Record<string, unknown>) => ({ ...rate(value), ...extra });

    it('the owner applies a market rate and then a manual one', async () => {
      await assertSucceeds(
        currency(OWNER, 'USD').set(
          sourced('25400', { rate_source: 'market', rate_source_at: Timestamp.fromMillis(1_000_000) }),
        ),
      );
      await assertSucceeds(
        currency(OWNER, 'USD').update(
          sourced('25500', { rate_source: 'market', rate_source_at: Timestamp.fromMillis(2_000_000) }),
        ),
      );
      await assertSucceeds(currency(OWNER, 'USD').set(sourced('25000', { rate_source: 'manual' })));
    });

    it('refuses a bad rate_source and a rate_source_at that is not a timestamp', async () => {
      for (const value of ['auto', 'MARKET', '', 1, null, true]) {
        await assertFails(currency(OWNER, 'EUR').set(sourced('27000', { rate_source: value })));
      }
      for (const value of ['2026-12-08', 5, true, null]) {
        await assertFails(
          currency(OWNER, 'EUR').set(sourced('27000', { rate_source: 'market', rate_source_at: value })),
        );
      }
    });

    it('a non-owner cannot apply a market rate', async () => {
      for (const uid of [EDITOR, VIEWER, LEFT, OUTSIDER]) {
        await assertFails(
          currency(uid, 'USD').set(
            sourced('25400', { rate_source: 'market', rate_source_at: Timestamp.fromMillis(1_000_000) }),
          ),
        );
      }
    });
  });
});

describe('households/{hid}/settings/currency auto_apply_market_prices (Story 16.4)', () => {
  before(seedHouseholds);

  const currencySettings = (uid: string) => as(uid).doc(`households/${LIVE}/settings/currency`);
  const flag = (value: unknown) => ({ auto_apply_market_prices: value, server_updated_at: serverTimestamp() });

  it('the owner switches it on and off', async () => {
    await assertSucceeds(currencySettings(OWNER).update(flag(true)));
    await assertSucceeds(currencySettings(OWNER).update(flag(false)));
  });

  it('refuses a value that is not a bool', async () => {
    for (const value of ['true', 1, null]) {
      await assertFails(currencySettings(OWNER).update(flag(value)));
    }
  });

  it('an editor, a viewer, a member who left or an outsider cannot change it', async () => {
    for (const uid of [EDITOR, VIEWER, LEFT, OUTSIDER]) {
      await assertFails(currencySettings(uid).update(flag(true)));
    }
  });

  it('refuses other keys next to it', async () => {
    await assertFails(currencySettings(OWNER).update({ ...flag(true), extra: 1 }));
  });
});

describe('households/{hid}/settings/display (Story 3.6)', () => {
  let count = 0;
  async function freshHousehold(): Promise<string> {
    const hid = `display-${++count}-${Date.now().toString(36)}`;
    await seedRoleHousehold(testEnv, hid);
    return hid;
  }
  function display(uid: string, hid: string) {
    return as(uid).doc(`households/${hid}/settings/display`);
  }
  const value = (enabled: unknown): Record<string, unknown> => ({
    subcategories_enabled: enabled,
    server_updated_at: serverTimestamp(),
  });

  it('the owner creates it and then changes it, with merge as the app writes it', async () => {
    const hid = await freshHousehold();
    const owner = ROLE_UIDS.owner;
    await assertSucceeds(display(owner, hid).set(value(false), { merge: true }));
    await assertSucceeds(display(owner, hid).set(value(true), { merge: true }));
    await assertSucceeds(display(owner, hid).update(value(false)));
  });

  it('accepts the same write sent again once the server applied it (AD-12)', async () => {
    const hid = await freshHousehold();
    const owner = ROLE_UIDS.owner;
    await assertSucceeds(display(owner, hid).set(value(false), { merge: true }));
    // The resend changes only `server_updated_at`.
    await assertSucceeds(display(owner, hid).set(value(false), { merge: true }));
    for (const uid of [ROLE_UIDS.editor, ROLE_UIDS.viewer]) {
      await assertFails(display(uid, hid).set(value(false), { merge: true }));
    }
    await assertFails(display(owner, hid).set({ subcategories_enabled: false }, { merge: true }));
  });

  it('an editor or a viewer neither creates nor changes it', async () => {
    const hid = await freshHousehold();
    for (const uid of [ROLE_UIDS.editor, ROLE_UIDS.viewer]) {
      await assertFails(display(uid, hid).set(value(false), { merge: true }));
    }
    await assertSucceeds(display(ROLE_UIDS.owner, hid).set(value(false), { merge: true }));
    for (const uid of [ROLE_UIDS.editor, ROLE_UIDS.viewer]) {
      await assertFails(display(uid, hid).set(value(true), { merge: true }));
      await assertSucceeds(display(uid, hid).get());
    }
  });

  it('refuses other keys, a value that is not a bool and a missing server time', async () => {
    const hid = await freshHousehold();
    const owner = ROLE_UIDS.owner;
    for (const bad of ['false', 0, null]) {
      await assertFails(display(owner, hid).set(value(bad), { merge: true }));
    }
    await assertFails(display(owner, hid).set({ ...value(false), extra: 1 }, { merge: true }));
    await assertFails(display(owner, hid).set({ subcategories_enabled: false }, { merge: true }));
    await assertFails(
      display(owner, hid).set({ subcategories_enabled: false, server_updated_at: Timestamp.fromMillis(5) }),
    );
    await assertSucceeds(display(owner, hid).set(value(false), { merge: true }));
    for (const bad of ['true', 1, null]) {
      await assertFails(display(owner, hid).update(value(bad)));
    }
    await assertFails(display(owner, hid).update({ ...value(true), extra: 1 }));
    await assertFails(display(owner, hid).update({ subcategories_enabled: true }));
  });

  it('nobody deletes it', async () => {
    const hid = await freshHousehold();
    await assertSucceeds(display(ROLE_UIDS.owner, hid).set(value(false), { merge: true }));
    await assertFails(display(ROLE_UIDS.owner, hid).delete());
  });
});

describe('households/{hid}/settings/display carry_over_enabled (Story 8.4)', () => {
  let count = 0;
  async function freshHousehold(): Promise<string> {
    const hid = `carry-${++count}-${Date.now().toString(36)}`;
    await seedRoleHousehold(testEnv, hid);
    return hid;
  }
  function display(uid: string, hid: string) {
    return as(uid).doc(`households/${hid}/settings/display`);
  }
  const carry = (enabled: unknown): Record<string, unknown> => ({
    carry_over_enabled: enabled,
    server_updated_at: serverTimestamp(),
  });

  it('the owner creates the document with it, changes it and keeps the other switch', async () => {
    const hid = await freshHousehold();
    const owner = ROLE_UIDS.owner;
    await assertSucceeds(display(owner, hid).set(carry(true), { merge: true }));
    await assertSucceeds(display(owner, hid).set(carry(false), { merge: true }));
    await assertSucceeds(
      display(owner, hid).set(
        { subcategories_enabled: false, server_updated_at: serverTimestamp() },
        { merge: true },
      ),
    );
    await assertSucceeds(display(owner, hid).update(carry(true)));
  });

  it('an editor or a viewer cannot change it', async () => {
    const hid = await freshHousehold();
    await assertSucceeds(display(ROLE_UIDS.owner, hid).set(carry(false), { merge: true }));
    for (const uid of [ROLE_UIDS.editor, ROLE_UIDS.viewer]) {
      await assertFails(display(uid, hid).set(carry(true), { merge: true }));
      await assertFails(display(uid, hid).update(carry(true)));
    }
  });

  it('refuses a value that is not a bool, other keys and a missing server time', async () => {
    const hid = await freshHousehold();
    const owner = ROLE_UIDS.owner;
    for (const bad of ['true', 1, null]) {
      await assertFails(display(owner, hid).set(carry(bad), { merge: true }));
    }
    await assertFails(display(owner, hid).set({ ...carry(true), extra: 1 }, { merge: true }));
    await assertFails(display(owner, hid).set({ carry_over_enabled: true }, { merge: true }));
    await assertSucceeds(display(owner, hid).set(carry(false), { merge: true }));
    for (const bad of ['true', 1, null]) {
      await assertFails(display(owner, hid).update(carry(bad)));
    }
    await assertFails(display(owner, hid).update({ ...carry(true), extra: 1 }));
  });
});

describe('households/{hid}/settings/integrations (Story 14.1)', () => {
  let count = 0;
  async function freshHousehold(): Promise<string> {
    const hid = `integ-${++count}-${Date.now().toString(36)}`;
    await seedRoleHousehold(testEnv, hid);
    return hid;
  }
  function integrations(uid: string, hid: string) {
    return as(uid).doc(`households/${hid}/settings/integrations`);
  }
  const mcp = (enabled: unknown): Record<string, unknown> => ({
    mcp_enabled: enabled,
    server_updated_at: serverTimestamp(),
  });

  it('the owner creates the document and changes the switch', async () => {
    const hid = await freshHousehold();
    const owner = ROLE_UIDS.owner;
    await assertSucceeds(integrations(owner, hid).set(mcp(true), { merge: true }));
    await assertSucceeds(integrations(owner, hid).set(mcp(false), { merge: true }));
    await assertSucceeds(integrations(owner, hid).update(mcp(true)));
  });

  it('every active member reads it; an editor or a viewer cannot write it', async () => {
    const hid = await freshHousehold();
    await assertSucceeds(integrations(ROLE_UIDS.owner, hid).set(mcp(true), { merge: true }));
    for (const uid of [ROLE_UIDS.owner, ROLE_UIDS.editor, ROLE_UIDS.viewer]) {
      await assertSucceeds(integrations(uid, hid).get());
    }
    for (const uid of [ROLE_UIDS.editor, ROLE_UIDS.viewer]) {
      await assertFails(integrations(uid, hid).set(mcp(false), { merge: true }));
      await assertFails(integrations(uid, hid).update(mcp(false)));
    }
    await assertFails(signedOut().firestore().doc(`households/${hid}/settings/integrations`).get());
  });

  it('refuses a value that is not a bool, other keys, a missing server time and a delete', async () => {
    const hid = await freshHousehold();
    const owner = ROLE_UIDS.owner;
    for (const bad of ['true', 1, null]) {
      await assertFails(integrations(owner, hid).set(mcp(bad), { merge: true }));
    }
    await assertFails(integrations(owner, hid).set({ ...mcp(true), extra: 1 }, { merge: true }));
    await assertFails(integrations(owner, hid).set({ mcp_enabled: true }, { merge: true }));
    await assertSucceeds(integrations(owner, hid).set(mcp(true), { merge: true }));
    for (const bad of ['true', 1, null]) {
      await assertFails(integrations(owner, hid).update(mcp(bad)));
    }
    await assertFails(integrations(owner, hid).update({ ...mcp(true), extra: 1 }));
    await assertFails(integrations(owner, hid).delete());
  });
});

describe('mcp_tokens (Story 14.1, AD-26)', () => {
  const TOKEN = 'token-1';
  before(async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await admin.firestore().doc(`mcp_tokens/${TOKEN}`).set({
        uid: ALICE,
        hid: 'h1',
        token_hash: 'hash',
        revoked_at: null,
      });
    });
  });

  for (const [who, context] of CLIENTS) {
    it(`refuses every read and write (${who})`, async () => {
      const db = context().firestore();
      await assertFails(db.doc(`mcp_tokens/${TOKEN}`).get());
      await assertFails(db.collection('mcp_tokens').get());
      await assertFails(db.collection('mcp_tokens').where('uid', '==', ALICE).get());
      await assertFails(db.doc('mcp_tokens/token-new').set({ uid: ALICE }));
      await assertFails(db.doc(`mcp_tokens/${TOKEN}`).update({ revoked_at: 1 }));
      await assertFails(db.doc(`mcp_tokens/${TOKEN}`).delete());
    });
  }
});

// OAuth state of the claude.ai connection (Story 14.5, AD-26): server only.
describe('mcp_oauth_* (Story 14.5, AD-26)', () => {
  const COLLECTIONS = ['mcp_oauth_clients', 'mcp_oauth_requests', 'mcp_oauth_codes', 'mcp_oauth_grants'];
  before(async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      for (const name of COLLECTIONS) {
        await admin.firestore().doc(`${name}/doc-1`).set({ uid: ALICE, hid: 'h1', client_id: 'c1', revoked_at: null });
      }
    });
  });

  for (const [who, context] of CLIENTS) {
    for (const name of COLLECTIONS) {
      it(`refuses every read and write of ${name} (${who})`, async () => {
        const db = context().firestore();
        await assertFails(db.doc(`${name}/doc-1`).get());
        await assertFails(db.collection(name).get());
        await assertFails(db.collection(name).where('uid', '==', ALICE).get());
        await assertFails(db.doc(`${name}/doc-new`).set({ uid: ALICE }));
        await assertFails(db.doc(`${name}/doc-1`).update({ revoked_at: 1 }));
        await assertFails(db.doc(`${name}/doc-1`).delete());
      });
    }
  }
});

// Proposals of an AI in a private zone (Story 14.3, AD-26): only the holder
// reads them; no client creates or deletes one; the holder resolves a pending
// one with `status` and `resolved_at` alone.
describe('private/{membershipId}/proposals (Story 14.3, AD-26)', () => {
  let count = 0;
  const PROPOSAL = 'prop-1';

  async function freshZone(
    status = 'pending',
    expiresInMs = 60_000,
    action = 'create',
  ): Promise<{ hid: string; path: string }> {
    const hid = `proposals-${++count}-${Date.now().toString(36)}`;
    await seedRoleHousehold(testEnv, hid);
    const path = `households/${hid}/private/${membershipIdOf(ROLE_UIDS.owner)}/proposals`;
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await admin.firestore().doc(`${path}/${PROPOSAL}`).set({
        id: PROPOSAL,
        action,
        status,
        payload: { kind: 'expense', amount: 1000 },
        token_id: 't1',
        created_at: Timestamp.fromMillis(1),
        expires_at: Timestamp.fromMillis(Date.now() + expiresInMs),
        resolved_at: null,
      });
    });
    return { hid, path };
  }

  const resolve = (status: unknown): Record<string, unknown> => ({ status, resolved_at: serverTimestamp() });

  it('only the holder reads, even the owner of the household cannot read another zone', async () => {
    const { hid, path } = await freshZone();
    await assertSucceeds(as(ROLE_UIDS.owner).doc(`${path}/${PROPOSAL}`).get());
    await assertSucceeds(as(ROLE_UIDS.owner).collection(path).get());
    const other = `households/${hid}/private/${membershipIdOf(ROLE_UIDS.editor)}/proposals/${PROPOSAL}`;
    await assertFails(as(ROLE_UIDS.owner).doc(other).get());
    for (const uid of [ROLE_UIDS.editor, ROLE_UIDS.viewer, ROLE_UIDS.left, ROLE_UIDS.removed, ROLE_UIDS.outsider]) {
      await assertFails(as(uid).doc(`${path}/${PROPOSAL}`).get());
      await assertFails(as(uid).collection(path).get());
    }
  });

  it('no client creates or deletes one', async () => {
    const { path } = await freshZone();
    const data = { id: 'prop-new', action: 'create', status: 'pending', payload: {} };
    for (const uid of [ROLE_UIDS.owner, ROLE_UIDS.editor, ROLE_UIDS.viewer]) {
      await assertFails(as(uid).doc(`${path}/prop-new`).set(data));
      await assertFails(as(uid).doc(`${path}/${PROPOSAL}`).delete());
    }
  });

  it('the holder resolves a pending one as confirmed or dismissed, with the server time', async () => {
    for (const status of ['confirmed', 'dismissed']) {
      const { path } = await freshZone();
      await assertSucceeds(as(ROLE_UIDS.owner).doc(`${path}/${PROPOSAL}`).update(resolve(status)));
    }
  });

  it('a meal_plan proposal is resolved by the holder with status and resolved_at alone', async () => {
    const { path } = await freshZone('pending', 60_000, 'meal_plan');
    const doc = as(ROLE_UIDS.owner).doc(`${path}/${PROPOSAL}`);
    await assertFails(doc.update({ ...resolve('confirmed'), target_id: 'other-profile' }));
    await assertFails(doc.update({ ...resolve('confirmed'), payload: { mode: 'add', items: [] } }));
    await assertFails(as(ROLE_UIDS.editor).doc(`${path}/${PROPOSAL}`).update(resolve('confirmed')));
    await assertSucceeds(doc.update(resolve('dismissed')));
  });

  it('refuses any other change', async () => {
    const { path } = await freshZone();
    const doc = as(ROLE_UIDS.owner).doc(`${path}/${PROPOSAL}`);
    await assertFails(doc.update(resolve('expired')));
    await assertFails(doc.update(resolve('pending')));
    await assertFails(doc.update({ status: 'confirmed' }));
    await assertFails(doc.update({ status: 'confirmed', resolved_at: Timestamp.fromMillis(5) }));
    await assertFails(doc.update({ ...resolve('confirmed'), payload: { kind: 'expense', amount: 1 } }));
    await assertFails(doc.update({ ...resolve('confirmed'), expires_at: Timestamp.fromMillis(9) }));
    await assertFails(doc.update({ payload: { kind: 'expense', amount: 1 } }));
  });

  it('a resolved or expired one stays as it is', async () => {
    for (const status of ['confirmed', 'dismissed', 'expired']) {
      const { path } = await freshZone(status);
      await assertFails(as(ROLE_UIDS.owner).doc(`${path}/${PROPOSAL}`).update(resolve('dismissed')));
    }
  });

  it('a pending one past its expiry can no longer be resolved, before the job marks it expired', async () => {
    const { path } = await freshZone('pending', -60_000);
    for (const status of ['confirmed', 'dismissed']) {
      await assertFails(as(ROLE_UIDS.owner).doc(`${path}/${PROPOSAL}`).update(resolve(status)));
    }
  });

  it('another member cannot resolve it', async () => {
    const { path } = await freshZone();
    for (const uid of [ROLE_UIDS.editor, ROLE_UIDS.viewer, ROLE_UIDS.outsider]) {
      await assertFails(as(uid).doc(`${path}/${PROPOSAL}`).update(resolve('dismissed')));
    }
  });
});

// The period start day and the first day of the week (Story 4.1): the owner
// changes `settings/period`, one field at a time, as the app merges it.
describe('households/{hid}/settings/period (Story 4.1)', () => {
  let count = 0;
  async function freshHousehold(): Promise<string> {
    const hid = `period-${++count}-${Date.now().toString(36)}`;
    await seedRoleHousehold(testEnv, hid);
    return hid;
  }
  function period(uid: string, hid: string) {
    return as(uid).doc(`households/${hid}/settings/period`);
  }
  const week = (day: unknown): Record<string, unknown> => ({
    week_start_day: day,
    server_updated_at: serverTimestamp(),
  });
  const start = (day: unknown): Record<string, unknown> => ({
    start_day: day,
    server_updated_at: serverTimestamp(),
  });

  it('the owner sets week_start_day 1 to 7 and start_day, with merge as the app writes it', async () => {
    const hid = await freshHousehold();
    const owner = ROLE_UIDS.owner;
    for (const day of [1, 7, 3]) {
      await assertSucceeds(period(owner, hid).set(week(day), { merge: true }));
    }
    for (const day of [25, 1, 28]) {
      await assertSucceeds(period(owner, hid).set(start(day), { merge: true }));
    }
    await assertSucceeds(period(owner, hid).update(week(7)));
    await assertSucceeds(
      period(owner, hid).update({ start_day: 5, week_start_day: 1, server_updated_at: serverTimestamp() }),
    );
  });

  it('an editor, a locked editor, a viewer, a member who left or an outsider cannot change it', async () => {
    const hid = await freshHousehold();
    for (const actor of ['editor', 'locked_editor', 'viewer', 'left', 'removed', 'outsider'] as const) {
      const uid = ROLE_UIDS[actor];
      await assertFails(period(uid, hid).set(week(7), { merge: true }));
      await assertFails(period(uid, hid).set(start(25), { merge: true }));
      await assertFails(period(uid, hid).update(week(1)));
    }
    for (const actor of ['editor', 'viewer'] as const) {
      await assertSucceeds(period(ROLE_UIDS[actor], hid).get());
    }
    await assertFails(
      signedOut().firestore().doc(`households/${hid}/settings/period`).set(week(7), { merge: true }),
    );
  });

  it('refuses a week_start_day that is not an int from 1 to 7', async () => {
    const hid = await freshHousehold();
    const owner = ROLE_UIDS.owner;
    for (const bad of [0, 8, -1, 1.5, '1', null, true]) {
      await assertFails(period(owner, hid).set(week(bad), { merge: true }));
      await assertFails(period(owner, hid).update(week(bad)));
    }
    // A good value already stored does not let a bad one in later.
    await assertSucceeds(period(owner, hid).set(week(7), { merge: true }));
    await assertFails(period(owner, hid).set(week(8), { merge: true }));
  });

  it('refuses other keys, a missing or stale server time and a bad start_day', async () => {
    const hid = await freshHousehold();
    const owner = ROLE_UIDS.owner;
    await assertFails(period(owner, hid).set({ week_start_day: 7 }, { merge: true }));
    await assertFails(
      period(owner, hid).set({ week_start_day: 7, server_updated_at: Timestamp.fromMillis(5) }, { merge: true }),
    );
    await assertFails(period(owner, hid).set({ ...week(7), extra: 1 }, { merge: true }));
    await assertFails(period(owner, hid).set({ ...week(7), main_currency: 'USD' }, { merge: true }));
    await assertFails(period(owner, hid).set({ ...week(7), start_day: 29 }, { merge: true }));
    // A full set without merge removes `start_day`.
    await assertFails(period(owner, hid).set(week(7)));
  });

  it('nobody creates or deletes it', async () => {
    const hid = await freshHousehold();
    await assertFails(period(ROLE_UIDS.owner, hid).delete());
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await context.firestore().doc(`households/${hid}/settings/period`).delete();
    });
    await assertFails(
      period(ROLE_UIDS.owner, hid).set({ start_day: 1, week_start_day: 1, server_updated_at: serverTimestamp() }),
    );
  });
});

describe('households/{hid}/categories/{id} (Story 2.1)', () => {
  before(seedHouseholds);

  for (const uid of ACTIVE_MEMBERS) {
    it(`an active member (${uid}) can get and list the categories`, async () => {
      await assertSucceeds(as(uid).doc(`households/${LIVE}/categories/c1`).get());
      await assertSucceeds(as(uid).collection(`households/${LIVE}/categories`).get());
    });
  }

  it('a member who left, an outsider, a signed-out client and a deleted household read nothing', async () => {
    for (const uid of NOT_MEMBERS) {
      await assertFails(as(uid).doc(`households/${LIVE}/categories/c1`).get());
      await assertFails(as(uid).collection(`households/${LIVE}/categories`).get());
    }
    await assertFails(signedOut().firestore().collection(`households/${LIVE}/categories`).get());
    await assertFails(as(DELETED_OWNER).collection(`households/${DELETED}/categories`).get());
  });

  // Writes that follow the write protocol (Story 3.6) are tested in
  // ledger.test.ts; a write without it is refused for everyone.
  it('a category write without the write protocol is refused, even for the owner', async () => {
    for (const uid of [OWNER, EDITOR, OUTSIDER]) {
      const db = as(uid);
      await assertFails(
        db.doc(`households/${LIVE}/categories/c-new`).set({ id: 'c-new', name: 'Xăng', kind: 'expense' }),
      );
      await assertFails(db.doc(`households/${LIVE}/categories/c1`).update({ name: 'Ăn' }));
      await assertFails(db.doc(`households/${LIVE}/categories/c1`).delete());
    }
  });
});

// A membership that ended (Story 2.7): `removeMember` and `leaveHousehold`
// set `status` (and `ended_at`) on `members/{uid}` and on the membership;
// from then on the rules refuse every read and write of the household,
// while the user still finds their own member document through the
// collection group and the owner still reads it (the name of whoever made a
// transaction).
describe('a membership that ended (Story 2.7)', () => {
  const ENDED_HOUSEHOLD = 'hh-ended';
  const ENDED_OWNER = 'hh-ended-owner';
  const ENDED_MEMBER = 'hh-ended-member';

  async function setStatus(status: string): Promise<void> {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      const db = admin.firestore();
      const ended = status === 'active' ? {} : { ended_at: Timestamp.fromMillis(3) };
      await db.doc(`households/${ENDED_HOUSEHOLD}/members/${ENDED_MEMBER}`).set({
        ...memberData(ENDED_MEMBER, 'editor', status),
        display_name: 'Lan',
        ...ended,
      });
      await db
        .doc(`households/${ENDED_HOUSEHOLD}/memberships/m-${ENDED_MEMBER}`)
        .set({ id: `m-${ENDED_MEMBER}`, uid: ENDED_MEMBER, status, ...ended });
    });
  }

  before(async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      const db = admin.firestore();
      await db.doc(`households/${ENDED_HOUSEHOLD}`).set({
        id: ENDED_HOUSEHOLD,
        name: 'Nhà Minh',
        owner_uid: ENDED_OWNER,
        deleted_at: null,
      });
      await db
        .doc(`households/${ENDED_HOUSEHOLD}/members/${ENDED_OWNER}`)
        .set(memberData(ENDED_OWNER, 'owner'));
      await db
        .doc(`households/${ENDED_HOUSEHOLD}/memberships/m-${ENDED_OWNER}`)
        .set({ id: `m-${ENDED_OWNER}`, uid: ENDED_OWNER, status: 'active' });
      await db.doc(`households/${ENDED_HOUSEHOLD}/settings/period`).set({ start_day: 1 });
      await db
        .doc(`households/${ENDED_HOUSEHOLD}/categories/c1`)
        .set({ id: 'c1', name: 'Ăn uống', kind: 'expense', deleted_at: null });
      await db
        .doc(`households/${ENDED_HOUSEHOLD}/private/m-${ENDED_MEMBER}`)
        .set({ default_receiving_fund_id: 'f1' });
    });
  });

  function member() {
    return as(ENDED_MEMBER);
  }

  it('while active, the member reads the household', async () => {
    await setStatus('active');
    const db = member();
    await assertSucceeds(db.doc(`households/${ENDED_HOUSEHOLD}`).get());
    await assertSucceeds(db.collection(`households/${ENDED_HOUSEHOLD}/members`).get());
    await assertSucceeds(db.doc(`households/${ENDED_HOUSEHOLD}/settings/period`).get());
    await assertSucceeds(db.collection(`households/${ENDED_HOUSEHOLD}/categories`).get());
    await assertSucceeds(db.doc(`households/${ENDED_HOUSEHOLD}/memberships/m-${ENDED_MEMBER}`).get());
  });

  for (const status of ['removed', 'left'] as const) {
    describe(`once ${status}`, () => {
      before(() => setStatus(status));

      it('the member is refused every read and write of the household', async () => {
        const db = member();
        await assertFails(db.doc(`households/${ENDED_HOUSEHOLD}`).get());
        await assertFails(db.collection(`households/${ENDED_HOUSEHOLD}/members`).get());
        await assertFails(db.doc(`households/${ENDED_HOUSEHOLD}/settings/period`).get());
        await assertFails(db.collection(`households/${ENDED_HOUSEHOLD}/categories`).get());
        await assertFails(db.doc(`households/${ENDED_HOUSEHOLD}/memberships/m-${ENDED_MEMBER}`).get());
        await assertFails(
          db
            .doc(`households/${ENDED_HOUSEHOLD}/members/${ENDED_MEMBER}`)
            .update({ display_name: 'Lan mới', server_updated_at: serverTimestamp() }),
        );
        await assertFails(db.doc(`households/${ENDED_HOUSEHOLD}/private/m-${ENDED_MEMBER}`).get());
      });

      it('the member still reads their own member document through the collection group', async () => {
        const mine = await assertSucceeds(
          member().collectionGroup('members').where('uid', '==', ENDED_MEMBER).get(),
        );
        const statuses = mine.docs.map((doc) => doc.get('status') as string);
        assert.deepEqual(statuses, [status]);
      });

      it('the owner still gets their member document (the name of a creator)', async () => {
        const snapshot = await assertSucceeds(
          as(ENDED_OWNER).doc(`households/${ENDED_HOUSEHOLD}/members/${ENDED_MEMBER}`).get(),
        );
        assert.equal(snapshot.get('display_name'), 'Lan');
        assert.equal(snapshot.get('status'), status);
      });
    });
  }
});

// Invites (Story 2.3). A code of 28 Crockford base32 characters.
const INVITE_CODE = 'ABCDEFGHJKMNPQRSTVWXYZ012345';

/** The invite every role-table household has (seedRoleInvite). */
const ROLE_INVITE_ID = 'role-invite';

/** The data the owner's app writes to create invite [id], by [uid]. */
function newInviteData(id: string, uid: string, overrides: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    id,
    code: INVITE_CODE,
    role: 'editor',
    created_by: uid,
    created_at: serverTimestamp(),
    server_updated_at: serverTimestamp(),
    ...overrides,
  };
}

/** The data the owner's app writes to revoke an invite. */
function revokeData(): Record<string, unknown> {
  return { revoked_at: serverTimestamp(), server_updated_at: serverTimestamp() };
}

/** An invite as the server holds it once created, plus [extra]. */
function storedInvite(id: string, extra: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    id,
    code: INVITE_CODE,
    role: 'editor',
    created_by: OWNER,
    created_at: Timestamp.fromMillis(10),
    server_updated_at: Timestamp.fromMillis(10),
    ...extra,
  };
}

/** Seeds the pending invite [ROLE_INVITE_ID] of a role-table household. */
async function seedRoleInvite(admin: AdminDb, hid: string): Promise<void> {
  await admin.doc(`households/${hid}/invites/${ROLE_INVITE_ID}`).set({
    ...storedInvite(ROLE_INVITE_ID),
    created_by: ROLE_UIDS.owner,
  });
}

describe('households/{hid}/invites/{id} (Story 2.3)', () => {
  before(seedHouseholds);

  function invite(uid: string, id: string) {
    return as(uid).doc(`households/${LIVE}/invites/${id}`);
  }

  async function seedInvite(id: string, extra: Record<string, unknown> = {}): Promise<void> {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      await admin.firestore().doc(`households/${LIVE}/invites/${id}`).set(storedInvite(id, extra));
    });
  }

  it('the owner creates an invite of each role, reads it, lists them and revokes it', async () => {
    for (const role of ['editor', 'viewer']) {
      const id = `inv-ok-${role}`;
      await assertSucceeds(invite(OWNER, id).set(newInviteData(id, OWNER, { role })));
      const stored = await assertSucceeds(invite(OWNER, id).get());
      assert.equal(stored.get('role'), role);
      assert.equal(stored.get('code'), INVITE_CODE);
      await assertSucceeds(as(OWNER).collection(`households/${LIVE}/invites`).get());
      await assertSucceeds(invite(OWNER, id).update(revokeData()));
      assert.notEqual((await assertSucceeds(invite(OWNER, id).get())).get('revoked_at'), null);
    }
  });

  it('refuses an invite whose shape is wrong', async () => {
    const without = (key: string) => (data: Record<string, unknown>) => {
      const copy = { ...data };
      delete copy[key];
      return copy;
    };
    const wrong: [string, (data: Record<string, unknown>) => Record<string, unknown>][] = [
      ['role owner', (d) => ({ ...d, role: 'owner' })],
      ['unknown role', (d) => ({ ...d, role: 'admin' })],
      ['role not a string', (d) => ({ ...d, role: 1 })],
      ['code of 27', (d) => ({ ...d, code: INVITE_CODE.slice(1) })],
      ['code of 29', (d) => ({ ...d, code: `${INVITE_CODE}A` })],
      ['code with I', (d) => ({ ...d, code: `I${INVITE_CODE.slice(1)}` })],
      ['code with O', (d) => ({ ...d, code: `O${INVITE_CODE.slice(1)}` })],
      ['code with L', (d) => ({ ...d, code: `L${INVITE_CODE.slice(1)}` })],
      ['code with U', (d) => ({ ...d, code: `U${INVITE_CODE.slice(1)}` })],
      ['code in lower case', (d) => ({ ...d, code: INVITE_CODE.toLowerCase() })],
      ['code with dashes', (d) => ({ ...d, code: `ABCD-${INVITE_CODE.slice(5)}` })],
      ['code not a string', (d) => ({ ...d, code: 42 })],
      ['created_by another user', (d) => ({ ...d, created_by: EDITOR })],
      ['used_at on create', (d) => ({ ...d, used_at: serverTimestamp() })],
      ['used_by on create', (d) => ({ ...d, used_by: EDITOR })],
      ['revoked_at on create', (d) => ({ ...d, revoked_at: serverTimestamp() })],
      ['extra field', (d) => ({ ...d, expires_at: serverTimestamp() })],
      ['created_at a client time', (d) => ({ ...d, created_at: Timestamp.fromMillis(5) })],
      ['server_updated_at a client time', (d) => ({ ...d, server_updated_at: Timestamp.fromMillis(5) })],
      ['id not the document ID', (d) => ({ ...d, id: 'inv-other' })],
      ['no id', without('id')],
      ['no code', without('code')],
      ['no role', without('role')],
      ['no created_by', without('created_by')],
      ['no created_at', without('created_at')],
      ['no server_updated_at', without('server_updated_at')],
    ];
    for (const [i, [name, change]] of wrong.entries()) {
      const id = `inv-bad-${i}`;
      await assert.doesNotReject(
        assertFails(invite(OWNER, id).set(change(newInviteData(id, OWNER)))),
        `expected refused: ${name}`,
      );
    }
  });

  it('refuses revoking twice, revoking a used invite, and any other change', async () => {
    await seedInvite('inv-revoked', { revoked_at: Timestamp.fromMillis(20) });
    await seedInvite('inv-used', { used_at: Timestamp.fromMillis(20), used_by: EDITOR });
    await seedInvite('inv-live');
    await assertFails(invite(OWNER, 'inv-revoked').update(revokeData()));
    await assertFails(invite(OWNER, 'inv-used').update(revokeData()));
    const live = invite(OWNER, 'inv-live');
    const changes: Record<string, unknown>[] = [
      { role: 'viewer', server_updated_at: serverTimestamp() },
      { code: `B${INVITE_CODE.slice(1)}`, server_updated_at: serverTimestamp() },
      { created_by: EDITOR, server_updated_at: serverTimestamp() },
      { created_at: serverTimestamp(), server_updated_at: serverTimestamp() },
      { used_at: serverTimestamp(), server_updated_at: serverTimestamp() },
      { ...revokeData(), used_by: OWNER },
      { revoked_at: Timestamp.fromMillis(30), server_updated_at: serverTimestamp() },
      { revoked_at: null, server_updated_at: serverTimestamp() },
      { revoked_at: serverTimestamp() },
      { revoked_at: serverTimestamp(), server_updated_at: Timestamp.fromMillis(30) },
    ];
    for (const change of changes) await assertFails(live.update(change));
    // A full set without merge would remove the other fields.
    await assertFails(live.set(revokeData()));
    await assertFails(live.delete());
    await assertFails(invite(OWNER, 'inv-revoked').delete());
    // The live invite is still as it was, and can still be revoked once.
    await assertSucceeds(live.update(revokeData()));
    await assertFails(live.update(revokeData()));
  });

  it('nobody but the owner reads, creates or revokes an invite', async () => {
    await seedInvite('inv-others');
    for (const uid of [EDITOR, VIEWER, LEFT, OUTSIDER]) {
      await assertFails(invite(uid, 'inv-others').get());
      await assertFails(as(uid).collection(`households/${LIVE}/invites`).get());
      await assertFails(invite(uid, `inv-by-${uid}`).set(newInviteData(`inv-by-${uid}`, uid)));
      await assertFails(invite(uid, 'inv-others').update(revokeData()));
      await assertFails(invite(uid, 'inv-others').delete());
    }
    const db = signedOut().firestore();
    await assertFails(db.doc(`households/${LIVE}/invites/inv-others`).get());
    await assertFails(db.doc(`households/${LIVE}/invites/inv-anon`).set(newInviteData('inv-anon', OWNER)));
  });

  it('the active owner of a deleted household cannot create or read invites', async () => {
    const db = as(DELETED_OWNER);
    await assertFails(db.doc(`households/${DELETED}/invites/inv-deleted`).set(newInviteData('inv-deleted', DELETED_OWNER)));
    await assertFails(db.collection(`households/${DELETED}/invites`).get());
  });
});

// The FR-5 table on the household paths that exist so far (Story 2.2),
// each checked for every actor of roles.ts in one call. A user's own member
// document (which `left`, `removed` and `deleted_owner` still read) and the
// collection-group query on `members` cannot be expressed with the role sets;
// the Story 2.1 tests above keep covering them.
describe('role table (Story 2.2)', () => {
  const seedDisplaySettings = async (admin: AdminDb, hid: string): Promise<void> => {
    await admin
      .doc(`households/${hid}/settings/display`)
      .set({ subcategories_enabled: false, server_updated_at: Timestamp.fromMillis(1) });
  };

  const settingsUpdate =
    (setting: 'period' | 'currency') =>
    ({ db, hid }: RoleAttempt) =>
      db
        .doc(`households/${hid}/settings/${setting}`)
        .update(
          setting === 'period'
            ? { start_day: 2, server_updated_at: serverTimestamp() }
            : { main_currency: 'USD', server_updated_at: serverTimestamp() },
        );

  const cases: [
    string,
    readonly RoleActor[],
    (attempt: RoleAttempt) => Promise<unknown>,
    ((admin: AdminDb, hid: string) => Promise<void>)?,
  ][] = [
    // Reads.
    ['get-household', READERS, ({ db, hid }) => db.doc(`households/${hid}`).get()],
    ['get-member', READERS, ({ db, hid }) => db.doc(`households/${hid}/members/${OTHER_MEMBER_UID}`).get()],
    ['list-members', READERS, ({ db, hid }) => db.collection(`households/${hid}/members`).get()],
    [
      'get-own-membership',
      READERS,
      ({ db, hid, uid }) => db.doc(`households/${hid}/memberships/${membershipIdOf(uid)}`).get(),
    ],
    [
      'list-own-memberships',
      READERS,
      ({ db, hid, uid }) => db.collection(`households/${hid}/memberships`).where('uid', '==', uid).get(),
    ],
    ['get-settings', READERS, ({ db, hid }) => db.doc(`households/${hid}/settings/period`).get()],
    ['list-settings', READERS, ({ db, hid }) => db.collection(`households/${hid}/settings`).get()],
    ['get-category', READERS, ({ db, hid }) => db.doc(`households/${hid}/categories/${ROLE_CATEGORY_ID}`).get()],
    ['list-categories', READERS, ({ db, hid }) => db.collection(`households/${hid}/categories`).get()],
    // Writes only Commands make.
    ['update-household', NOBODY, ({ db, hid }) => db.doc(`households/${hid}`).update({ name: 'Nhà khác' })],
    ['delete-household', NOBODY, ({ db, hid }) => db.doc(`households/${hid}`).delete()],
    [
      'update-own-membership',
      NOBODY,
      ({ db, hid, uid }) =>
        db.doc(`households/${hid}/memberships/${membershipIdOf(uid)}`).update({ status: 'active' }),
    ],
    [
      'create-membership',
      NOBODY,
      ({ db, hid, uid }) =>
        db.doc(`households/${hid}/memberships/m-new-${uid}`).set({ id: `m-new-${uid}`, uid, status: 'active' }),
    ],
    // Category writes without the write protocol; with it, see the ledger
    // role table in ledger.test.ts (Story 3.6).
    [
      'create-category-without-protocol',
      NOBODY,
      ({ db, hid }) =>
        db.doc(`households/${hid}/categories/c-new`).set({ id: 'c-new', name: 'Xăng', kind: 'expense' }),
    ],
    [
      'update-category-without-protocol',
      NOBODY,
      ({ db, hid }) => db.doc(`households/${hid}/categories/${ROLE_CATEGORY_ID}`).update({ name: 'Ăn' }),
    ],
    [
      'delete-category',
      NOBODY,
      ({ db, hid }) => db.doc(`households/${hid}/categories/${ROLE_CATEGORY_ID}`).delete(),
    ],
    [
      'create-member',
      NOBODY,
      ({ db, hid }) =>
        db.doc(`households/${hid}/members/role-new`).set({
          uid: 'role-new',
          role: 'viewer',
          status: 'active',
          membership_id: 'm-role-new',
          server_updated_at: serverTimestamp(),
        }),
    ],
    ['delete-member', NOBODY, ({ db, hid }) => db.doc(`households/${hid}/members/${OTHER_MEMBER_UID}`).delete()],
    // A member's own public fields.
    [
      'update-own-display-name',
      READERS,
      ({ db, hid, uid }) =>
        db
          .doc(`households/${hid}/members/${uid}`)
          .update({ display_name: 'Lan', server_updated_at: serverTimestamp() }),
    ],
    [
      'update-own-role',
      NOBODY,
      // A real change: the owner steps down, everyone else steps up.
      ({ db, hid, uid, actor }) =>
        db
          .doc(`households/${hid}/members/${uid}`)
          .update({ role: actor === 'owner' ? 'viewer' : 'owner', server_updated_at: serverTimestamp() }),
    ],
    // The fields only Commands write, on one's own member document (what a
    // locked editor would try). `write_locked` is flipped so the update is a
    // real change for every actor: an unchanged value would not be a change.
    [
      'update-own-server-fields',
      NOBODY,
      ({ db, hid, uid, actor }) =>
        db.doc(`households/${hid}/members/${uid}`).update({
          write_locked: actor !== 'locked_editor',
          status: 'active',
          server_updated_at: serverTimestamp(),
        }),
    ],
    [
      'update-other-display-name',
      NOBODY,
      ({ db, hid }) =>
        db
          .doc(`households/${hid}/members/${OTHER_MEMBER_UID}`)
          .update({ display_name: 'Lan', server_updated_at: serverTimestamp() }),
    ],
    [
      'update-other-role',
      NOBODY,
      ({ db, hid }) =>
        db
          .doc(`households/${hid}/members/${OTHER_MEMBER_UID}`)
          .update({ role: 'viewer', server_updated_at: serverTimestamp() }),
    ],
    // Household settings: those who manage accounts and categories.
    ['update-settings-period', ACCOUNT_MANAGERS, settingsUpdate('period')],
    ['update-settings-currency', ACCOUNT_MANAGERS, settingsUpdate('currency')],
    // `settings/display` (Story 3.6): the owner creates it on the first change.
    [
      'create-settings-display',
      ACCOUNT_MANAGERS,
      ({ db, hid }) =>
        db
          .doc(`households/${hid}/settings/display`)
          .set({ subcategories_enabled: false, server_updated_at: serverTimestamp() }, { merge: true }),
    ],
    [
      'update-settings-display',
      ACCOUNT_MANAGERS,
      ({ db, hid }) =>
        db
          .doc(`households/${hid}/settings/display`)
          .set({ subcategories_enabled: true, server_updated_at: serverTimestamp() }, { merge: true }),
      seedDisplaySettings,
    ],
    [
      'delete-settings-display',
      NOBODY,
      ({ db, hid }) => db.doc(`households/${hid}/settings/display`).delete(),
      seedDisplaySettings,
    ],
    // Invites (Story 2.3): those who manage members; nobody deletes one.
    [
      'get-invite',
      OWNER_ONLY,
      ({ db, hid }) => db.doc(`households/${hid}/invites/${ROLE_INVITE_ID}`).get(),
      seedRoleInvite,
    ],
    ['list-invites', OWNER_ONLY, ({ db, hid }) => db.collection(`households/${hid}/invites`).get(), seedRoleInvite],
    [
      'create-invite',
      OWNER_ONLY,
      ({ db, hid, uid }) =>
        db.doc(`households/${hid}/invites/role-invite-new`).set(newInviteData('role-invite-new', uid)),
      seedRoleInvite,
    ],
    [
      'revoke-invite',
      OWNER_ONLY,
      ({ db, hid }) => db.doc(`households/${hid}/invites/${ROLE_INVITE_ID}`).update(revokeData()),
      seedRoleInvite,
    ],
    [
      'delete-invite',
      NOBODY,
      ({ db, hid }) => db.doc(`households/${hid}/invites/${ROLE_INVITE_ID}`).delete(),
      seedRoleInvite,
    ],
  ];

  for (const [prefix, allowed, attempt, seed] of cases) {
    it(`${prefix}: allowed for ${allowed.length === 0 ? 'nobody' : allowed.join(', ')}`, async () => {
      await expectRoleAccess(testEnv, { prefix: `role-${prefix}`, allowed, attempt, seed });
    });
  }

  it('owner_uid naming the viewer gives the viewer no right to write settings', async () => {
    const seed = async (admin: AdminDb, hid: string) => {
      await admin.doc(`households/${hid}`).update({ owner_uid: ROLE_UIDS.viewer });
    };
    await expectRoleAccess(testEnv, {
      prefix: 'role-forged-owner-period',
      allowed: ACCOUNT_MANAGERS,
      attempt: settingsUpdate('period'),
      seed,
    });
    await expectRoleAccess(testEnv, {
      prefix: 'role-forged-owner-currency',
      allowed: ACCOUNT_MANAGERS,
      attempt: settingsUpdate('currency'),
      seed,
    });
  });

  it('the role sets hold the current fixture values', () => {
    assert.deepEqual([...READERS], ['owner', 'editor', 'locked_editor', 'viewer']);
    assert.deepEqual([...RECORDERS], ['owner', 'editor']);
    assert.deepEqual([...OWNER_ONLY], ['owner']);
    assert.deepEqual([...ACCOUNT_MANAGERS], ['owner']);
    assert.deepEqual([...NOBODY], []);
  });

  it('the helper names every actor whose outcome is wrong', async () => {
    await assert.rejects(
      expectRoleAccess(testEnv, {
        prefix: 'role-helper-too-strict',
        allowed: NOBODY,
        attempt: ({ db, hid }) => db.doc(`households/${hid}`).get(),
      }),
      (error: Error) => {
        for (const actor of READERS) {
          assert.match(error.message, new RegExp(`^${actor}: expected denied, got allowed$`, 'm'));
        }
        for (const actor of ['left', 'removed', 'outsider', 'deleted_owner', 'signed_out']) {
          assert.doesNotMatch(error.message, new RegExp(`^${actor}:`, 'm'));
        }
        return true;
      },
    );
    await assert.rejects(
      expectRoleAccess(testEnv, {
        prefix: 'role-helper-too-loose',
        allowed: READERS,
        attempt: ({ db, hid }) => db.doc(`households/${hid}`).update({ name: 'Nhà khác' }),
      }),
      /^viewer: expected allowed, got denied$/m,
    );
  });
});

// Plan entitlement sources and the household plan summary (Story 18.1, AD-33).
describe('entitlements and server/plan (Story 18.1, AD-33)', () => {
  const MINE = 'ent-alice';
  const THEIRS = 'ent-bob';

  before(async () => {
    await testEnv.withSecurityRulesDisabled(async (admin) => {
      const db = admin.firestore();
      await db.doc(`entitlements/${MINE}`).set({ owner_uid: ALICE, source: 'grant', tier: 'premium' });
      await db.doc(`entitlements/${THEIRS}`).set({ owner_uid: BOB, source: 'promo', tier: 'premium' });
    });
  });

  it('the owner reads their own entitlement and lists with their own filter', async () => {
    const db = alice().firestore();
    await assertSucceeds(db.doc(`entitlements/${MINE}`).get());
    await assertSucceeds(db.collection('entitlements').where('owner_uid', '==', ALICE).get());
  });

  it('nobody reads another owner entitlement or lists without the own filter', async () => {
    const db = alice().firestore();
    await assertFails(db.doc(`entitlements/${THEIRS}`).get());
    await assertFails(db.collection('entitlements').get());
    await assertFails(db.collection('entitlements').where('owner_uid', '==', BOB).get());
    await assertFails(signedOut().firestore().doc(`entitlements/${MINE}`).get());
  });

  it('no client writes an entitlement, its owner included', async () => {
    const db = alice().firestore();
    await assertFails(db.doc('entitlements/ent-new').set({ owner_uid: ALICE, tier: 'premium' }));
    await assertFails(db.doc(`entitlements/${MINE}`).update({ applied_hid: 'h1' }));
    await assertFails(db.doc(`entitlements/${MINE}`).update({ tier: 'ai_ultra_plus' }));
    await assertFails(db.doc(`entitlements/${MINE}`).delete());
  });

  it('every active member reads server/plan, nobody else', async () => {
    await expectRoleAccess(testEnv, {
      prefix: 'plan-read',
      allowed: READERS,
      attempt: ({ db, hid }) => db.doc(`households/${hid}/server/plan`).get(),
      seed: async (admin, hid) => {
        await admin.doc(`households/${hid}/server/plan`).set({ tier: 'premium', sources: [] });
      },
    });
  });

  it('nobody writes server/plan', async () => {
    await expectRoleAccess(testEnv, {
      prefix: 'plan-write',
      allowed: NOBODY,
      attempt: ({ db, hid }) => db.doc(`households/${hid}/server/plan`).set({ tier: 'premium' }),
    });
    await expectRoleAccess(testEnv, {
      prefix: 'plan-delete',
      allowed: NOBODY,
      attempt: ({ db, hid }) => db.doc(`households/${hid}/server/plan`).delete(),
      seed: async (admin, hid) => {
        await admin.doc(`households/${hid}/server/plan`).set({ tier: 'free', sources: [] });
      },
    });
  });
});
