// Tests of the usage marker rules of firestore.rules (Story 18.4, AD-34) on
// the Firestore Emulator: `users/{uid}.last_active_on` and the monthly
// `users/{uid}/activity/{YYYY-MM}` documents. Only the user writes them, with
// a day within one day of the server time, days 1 to 31 and three platforms;
// nobody reads them from a client.
import { after, before, describe, it } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';

import { arrayUnion, setLogLevel, Timestamp } from 'firebase/firestore';

import { firestoreEmulator, PROJECT_ID, rulesFile } from './emulator.ts';

setLogLevel('error');

let testEnv: RulesTestEnvironment;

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

/** `YYYY-MM-DD` of the day [offset] days from today in UTC. */
function day(offset: number): string {
  return new Date(Date.now() + offset * 86_400_000).toISOString().slice(0, 10);
}

function month(offset = 0): string {
  return day(offset * 30).slice(0, 7);
}

const as = (uid: string) => testEnv.authenticatedContext(uid).firestore();

describe('users/{uid}.last_active_on (Story 18.4)', () => {
  it('the user writes today, yesterday and tomorrow (Vietnam is ahead of UTC)', async () => {
    const db = as('active-1');
    await assertSucceeds(db.doc('users/active-1').set({ last_active_on: day(0) }, { merge: true }));
    await assertSucceeds(db.doc('users/active-1').set({ last_active_on: day(-1) }, { merge: true }));
    await assertSucceeds(db.doc('users/active-1').set({ last_active_on: day(1) }, { merge: true }));
  });

  it('keeps the settings fields working next to it', async () => {
    const db = as('active-2');
    await assertSucceeds(db.doc('users/active-2').set({ locale: 'vi', last_active_on: day(0) }, { merge: true }));
    await assertSucceeds(db.doc('users/active-2').set({ theme_mode: 'dark' }, { merge: true }));
  });

  it('refuses a day more than one day from the server time', async () => {
    const db = as('active-3');
    await assertFails(db.doc('users/active-3').set({ last_active_on: day(-3) }, { merge: true }));
    await assertFails(db.doc('users/active-3').set({ last_active_on: day(3) }, { merge: true }));
    await assertFails(db.doc('users/active-3').set({ last_active_on: '2020-01-01' }));
  });

  it('refuses a value that is not a day', async () => {
    const db = as('active-4');
    for (const value of [
      '2026-13-01',
      '2026-00-10',
      '2026-12-32',
      '2026-12-1',
      `${day(0)}T00:00:00Z`,
      '',
      20261216,
      null,
      Timestamp.now(),
    ]) {
      await assertFails(db.doc('users/active-4').set({ last_active_on: value }, { merge: true }));
    }
  });

  it('another user cannot write it', async () => {
    await assertFails(as('intruder').doc('users/active-5').set({ last_active_on: day(0) }, { merge: true }));
  });

  it('signed out cannot write it', async () => {
    await assertFails(
      testEnv.unauthenticatedContext().firestore().doc('users/active-6').set({ last_active_on: day(0) }),
    );
  });

  it('still refuses a field that is not a setting', async () => {
    await assertFails(as('active-7').doc('users/active-7').set({ last_active_on: day(0), email: 'x' }, { merge: true }));
  });
});

describe('users/{uid}/activity/{YYYY-MM} (Story 18.4)', () => {
  it('the user adds days, recorded days and platforms with arrayUnion', async () => {
    const doc = as('act-1').doc(`users/act-1/activity/${month()}`);
    await assertSucceeds(doc.set({ days: arrayUnion(16), platforms: arrayUnion('web') }, { merge: true }));
    await assertSucceeds(doc.set({ recorded_days: arrayUnion(16), days: arrayUnion(1, 31) }, { merge: true }));
    await assertSucceeds(doc.set({ platforms: arrayUnion('android', 'ios') }, { merge: true }));
  });

  it('refuses a day outside 1-31, in days or recorded_days', async () => {
    const doc = as('act-2').doc(`users/act-2/activity/${month()}`);
    for (const value of [0, 32, -1, 100]) {
      await assertFails(doc.set({ days: arrayUnion(value) }, { merge: true }));
      await assertFails(doc.set({ recorded_days: arrayUnion(value) }, { merge: true }));
    }
    await assertFails(doc.set({ days: arrayUnion('16') }, { merge: true }));
    await assertFails(doc.set({ days: 16 }, { merge: true }));
  });

  it('refuses a platform that is not android, web or ios', async () => {
    const doc = as('act-3').doc(`users/act-3/activity/${month()}`);
    await assertFails(doc.set({ platforms: arrayUnion('windows') }, { merge: true }));
    await assertFails(doc.set({ platforms: 'web' }, { merge: true }));
  });

  it('refuses any other field', async () => {
    const doc = as('act-4').doc(`users/act-4/activity/${month()}`);
    await assertFails(doc.set({ days: arrayUnion(1), amount: 5 }, { merge: true }));
    await assertFails(doc.set({ note: 'x' }));
  });

  it('refuses a document id that is not a month', async () => {
    const db = as('act-5');
    await assertFails(db.doc('users/act-5/activity/2026-13').set({ days: arrayUnion(1) }));
    await assertFails(db.doc('users/act-5/activity/today').set({ days: arrayUnion(1) }));
    await assertFails(db.doc('users/act-5/activity/2026-12-16').set({ days: arrayUnion(1) }));
  });

  it('another user and a signed-out client cannot write it', async () => {
    await assertFails(as('intruder').doc(`users/act-6/activity/${month()}`).set({ days: arrayUnion(1) }));
    await assertFails(
      testEnv.unauthenticatedContext().firestore().doc(`users/act-6/activity/${month()}`).set({ days: arrayUnion(1) }),
    );
  });

  it('nobody reads, lists or deletes it from a client, the owner and an admin claim included', async () => {
    const path = `users/act-7/activity/${month()}`;
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await context.firestore().doc(path).set({ days: [1], platforms: ['web'] });
    });
    for (const db of [
      as('act-7'),
      testEnv.authenticatedContext('admin-user', { admin: true }).firestore(),
      testEnv.unauthenticatedContext().firestore(),
    ]) {
      await assertFails(db.doc(path).get());
      await assertFails(db.collection('users/act-7/activity').get());
      await assertFails(db.collectionGroup('activity').get());
    }
    await assertFails(as('act-7').doc(path).delete());
  });

  it('is refused once the account carries the deleted_at tombstone', async () => {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await context.firestore().doc('users/act-8').set({ deleted_at: Timestamp.now() });
    });
    await assertFails(as('act-8').doc(`users/act-8/activity/${month()}`).set({ days: arrayUnion(1) }));
    await assertFails(as('act-8').doc('users/act-8').set({ last_active_on: day(0) }, { merge: true }));
  });
});
