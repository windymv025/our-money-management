// Rules tests of the promo collections (Story 18.6, AD-33): only the server
// (Admin SDK) reads and writes them, also not for a token with the `admin`
// claim. `promo_attempts` is new in this story.
import { after, before, describe, it } from 'node:test';

import {
  assertFails,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';

import { setLogLevel } from 'firebase/firestore';

import { firestoreEmulator, PROJECT_ID, rulesFile } from './emulator.ts';

setLogLevel('error');

let testEnv: RulesTestEnvironment;

const COLLECTIONS = ['promo_batches', 'promo_codes', 'promo_redemptions', 'promo_attempts'] as const;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: rulesFile('firestore.rules'), ...firestoreEmulator() },
  });
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await db.doc('config/app').set({ min_write_schema: 1 }, { merge: true });
    for (const name of COLLECTIONS) await db.doc(`${name}/seed`).set({ uid: 'plain-user', value: 1 });
  });
});

after(async () => {
  await testEnv.cleanup();
});

describe('Promo collections (Story 18.6)', () => {
  const actors = [
    ['owner of the data', (env: RulesTestEnvironment) => env.authenticatedContext('plain-user')],
    ['admin claim', (env: RulesTestEnvironment) => env.authenticatedContext('admin-user', { admin: true })],
    ['signed out', (env: RulesTestEnvironment) => env.unauthenticatedContext()],
  ] as const;
  for (const [actor, contextOf] of actors) {
    for (const name of COLLECTIONS) {
      it(`${actor}: every access to ${name} is denied`, async () => {
        const db = contextOf(testEnv).firestore();
        await assertFails(db.doc(`${name}/seed`).get());
        await assertFails(db.collection(name).where('uid', '==', 'plain-user').get());
        await assertFails(db.doc(`${name}/new`).set({ value: 2 }));
        await assertFails(db.doc(`${name}/seed`).update({ value: 2 }));
        await assertFails(db.doc(`${name}/seed`).delete());
      });
    }
  }
});
