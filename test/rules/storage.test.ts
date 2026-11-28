// Tests of storage.rules on the Storage Emulator (AD-6, AD-19): every object
// is refused to every client until the receipt photo story opens its paths.
import { after, before, describe, it } from 'node:test';

import {
  assertFails,
  initializeTestEnvironment,
  type RulesTestContext,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';

import { PROJECT_ID, rulesFile, storageEmulator } from './emulator.ts';

let testEnv: RulesTestEnvironment;

const OBJECTS = [
  'households/h1/attachments/a1.jpg',
  'households/h1/private/m1/attachments/a2.jpg',
  'users/alice/avatar.png',
  'anything.txt',
];

const CLIENTS = [
  ['signed out', (): RulesTestContext => testEnv.unauthenticatedContext()],
  ['signed in', (): RulesTestContext => testEnv.authenticatedContext('alice')],
] as const;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    storage: { rules: rulesFile('storage.rules'), ...storageEmulator() },
  });
  // Seed with the rules off, so the reads below hit existing objects.
  await testEnv.withSecurityRulesDisabled(async (admin) => {
    for (const path of OBJECTS) await admin.storage().ref(path).putString('seeded');
  });
});

after(async () => {
  await testEnv.cleanup();
});

describe('any Storage path', () => {
  for (const [who, context] of CLIENTS) {
    for (const path of OBJECTS) {
      it(`refuses every read and write of ${path} (${who})`, async () => {
        const storage = context().storage();
        const ref = storage.ref(path);
        await assertFails(ref.getDownloadURL());
        await assertFails(ref.getMetadata());
        await assertFails(ref.put(new Uint8Array([1, 2, 3])).then());
        await assertFails(storage.ref(`${path}.new`).putString('new').then());
        await assertFails(ref.updateMetadata({ contentType: 'text/plain' }));
        await assertFails(ref.delete());
        await assertFails((ref.parent ?? storage.ref()).listAll());
      });
    }
  }
});
