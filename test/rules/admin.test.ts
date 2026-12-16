// Tests of the admin console rules of firestore.rules (Story 18.3, AD-34) on
// the Firestore Emulator: every admin collection is closed to clients, also
// to a token with the `admin: true` claim, and the claim gives no access to
// the ledger of a household the admin does not belong to.
import { after, before, describe, it } from 'node:test';

import {
  assertFails,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';

import { setLogLevel } from 'firebase/firestore';

import { firestoreEmulator, PROJECT_ID, rulesFile } from './emulator.ts';
import { seedRoleHousehold } from './roles.ts';

setLogLevel('error');

let testEnv: RulesTestEnvironment;

const COLLECTIONS = [
  'admin_stats_daily',
  'admin_user_meta',
  'fraud_flags',
  'promo_batches',
  'promo_codes',
  'promo_redemptions',
  'promo_attempts',
  'revenuecat_events',
  'audit_log',
  'entitlement_admin_notes',
] as const;

const ACTORS: readonly (readonly [string, (env: RulesTestEnvironment) => ReturnType<RulesTestEnvironment['authenticatedContext']>])[] = [
  ['signed-in user', (env) => env.authenticatedContext('plain-user')],
  ['admin: true claim', (env) => env.authenticatedContext('admin-user', { admin: true })],
];

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: rulesFile('firestore.rules'), ...firestoreEmulator() },
  });
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await db.doc('config/app').set({ min_write_schema: 1 }, { merge: true });
    for (const name of COLLECTIONS) {
      await db.doc(`${name}/seed`).set({ uid: 'plain-user', owner_uid: 'plain-user', value: 1 });
    }
  });
});

after(async () => {
  await testEnv.cleanup();
});

describe('Admin collections (Story 18.3)', () => {
  for (const [actor, contextOf] of ACTORS) {
    for (const name of COLLECTIONS) {
      it(`${actor}: get, list, create, update and delete of ${name} are denied`, async () => {
        const db = contextOf(testEnv).firestore();
        await assertFails(db.doc(`${name}/seed`).get());
        await assertFails(db.collection(name).get());
        await assertFails(db.doc(`${name}/new`).set({ value: 2 }));
        await assertFails(db.doc(`${name}/seed`).update({ value: 2 }));
        await assertFails(db.doc(`${name}/seed`).delete());
      });
    }
  }

  it('signed out: every admin collection is denied', async () => {
    const db = testEnv.unauthenticatedContext().firestore();
    for (const name of COLLECTIONS) {
      await assertFails(db.doc(`${name}/seed`).get());
      await assertFails(db.doc(`${name}/new`).set({ value: 2 }));
    }
  });

  it('an admin claim does not read a transaction of a household they are not in', async () => {
    const hid = 'admin-other-household';
    await seedRoleHousehold(testEnv, hid);
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await context.firestore().doc(`households/${hid}/transactions/tx-1`).set({ id: 'tx-1', amount: 1 });
    });
    const db = testEnv.authenticatedContext('admin-user', { admin: true }).firestore();
    await assertFails(db.doc(`households/${hid}/transactions/tx-1`).get());
    await assertFails(db.collection(`households/${hid}/transactions`).get());
    await assertFails(db.doc(`households/${hid}`).get());
  });
});
