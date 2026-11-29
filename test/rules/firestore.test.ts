// Tests of firestore.rules on the Firestore Emulator (AD-6): default deny,
// the paths only the server writes: `config/app`, `consents` (each user
// reads only their own) and `audit_log`, and each user's own settings
// document `users/{uid}`.
// "Admin SDK" cases run with the rules disabled, as the Commands do.
import { after, before, describe, it } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestContext,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';

import { setLogLevel } from 'firebase/firestore';

import { firestoreEmulator, PROJECT_ID, rulesFile } from './emulator.ts';

// Refused writes are the point of these tests; keep the SDK from logging each one.
setLogLevel('error');

let testEnv: RulesTestEnvironment;

const ALICE = 'alice';
const BOB = 'bob';
const ALICE_CONSENT = 'consent-alice-core';
const BOB_CONSENT = 'consent-bob-core';
const AUDIT_ROW = 'audit-row-1';

/** Paths that no rule opens, at several depths. */
const UNMATCHED_DOCUMENTS = [
  // Below users/{uid}: its rule does not reach sub-collections.
  'users/alice/devices/d1',
  'households/h1',
  'households/h1/members/alice',
  'households/h1/transactions/t1',
  'households/h1/private/m1/accounts/a1',
  'config/other',
  'some_collection/some_doc',
  // Below the server-only documents: their rules do not reach sub-collections.
  'config/app/sub/x',
  'consents/c1/sub/x',
  'audit_log/a1/sub/x',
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
    for (const text_scale_percent of [100, 150, 200, null]) {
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
      { text_scale_percent: 99 },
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
});
