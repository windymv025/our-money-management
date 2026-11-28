// Tests of firestore.rules on the Firestore Emulator (AD-6): default deny,
// and the paths only the server writes: `config/app`, `consents` (each user
// reads only their own) and `audit_log`.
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
  'users/alice',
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
