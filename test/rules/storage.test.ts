// Tests of storage.rules on the Storage Emulator (AD-6, AD-19, Story 11.4):
// the receipt photos of the shared book and of a private zone, for every kind
// of user, and everything else refused. The rules read the member document
// and the household on the Firestore Emulator (at most 2 reads per rule).
import { after, before, describe, it } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestContext,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';

import { firestoreEmulator, PROJECT_ID, rulesFile, storageEmulator } from './emulator.ts';
import { membershipIdOf, ROLE_UIDS, seedRoleHousehold } from './roles.ts';

let testEnv: RulesTestEnvironment;

/** Makes the household IDs of this run unique on a reused Emulator. */
const RUN_ID = Date.now().toString(36);

const HID = `storage-${RUN_ID}`;
const DELETED_HID = `storage-deleted-${RUN_ID}`;

const OWNER = ROLE_UIDS.owner;
const EDITOR = ROLE_UIDS.editor;
const LOCKED = ROLE_UIDS.locked_editor;
const VIEWER = ROLE_UIDS.viewer;

const SHARED = `households/${HID}/attachments/a1.jpg`;
const zoneFile = (uid: string, name = 'a2.jpg'): string =>
  `households/${HID}/private/${membershipIdOf(uid)}/attachments/${name}`;

/** Ten bytes that look like nothing; Storage rules never look inside. */
const BYTES = new Uint8Array([255, 216, 255, 224, 0, 16, 74, 70, 73, 70]);
const JPEG = { contentType: 'image/jpeg' };

function contextOf(uid: string | null): RulesTestContext {
  return uid === null ? testEnv.unauthenticatedContext() : testEnv.authenticatedContext(uid);
}

/** A read of [path] as [uid] (`null`: signed out). */
function read(uid: string | null, path: string): Promise<unknown> {
  return contextOf(uid).storage().ref(path).getMetadata();
}

/** A write of [path] as [uid] with [metadata]. */
function write(
  uid: string | null,
  path: string,
  data: Uint8Array = BYTES,
  metadata: Record<string, string> = JPEG,
): Promise<unknown> {
  return contextOf(uid).storage().ref(path).put(data, metadata).then();
}

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: rulesFile('firestore.rules'), ...firestoreEmulator() },
    storage: { rules: rulesFile('storage.rules'), ...storageEmulator() },
  });
  await seedRoleHousehold(testEnv, HID);
  await seedRoleHousehold(testEnv, DELETED_HID, { deleted: true });
  // Seed with the rules off, so the reads below hit existing objects.
  await testEnv.withSecurityRulesDisabled(async (admin) => {
    const storage = admin.storage();
    await storage.ref(SHARED).putString('seeded');
    await storage.ref(zoneFile(EDITOR)).putString('seeded');
    await storage.ref(`households/${DELETED_HID}/attachments/a1.jpg`).putString('seeded');
    await storage.ref('users/alice/avatar.png').putString('seeded');
    await storage.ref('anything.txt').putString('seeded');
  });
});

after(async () => {
  await testEnv.cleanup();
});

describe('shared receipt photos', () => {
  it('every active member reads; signed out, an outsider and a member who left do not', async () => {
    for (const uid of [OWNER, EDITOR, LOCKED, VIEWER]) await assertSucceeds(read(uid, SHARED));
    for (const uid of [null, ROLE_UIDS.outsider, ROLE_UIDS.left, ROLE_UIDS.removed, 'stranger']) {
      await assertFails(read(uid, SHARED));
    }
  });

  it('refuses a member of a deleted household', async () => {
    await assertFails(read(ROLE_UIDS.deleted_owner, `households/${DELETED_HID}/attachments/a1.jpg`));
    await assertFails(write(ROLE_UIDS.deleted_owner, `households/${DELETED_HID}/attachments/a2.jpg`));
  });

  it('the owner and an unlocked editor write and delete; a viewer, a locked editor and an outsider do not', async () => {
    await assertSucceeds(write(OWNER, `households/${HID}/attachments/w-owner.jpg`));
    await assertSucceeds(write(EDITOR, `households/${HID}/attachments/w-editor.jpg`));
    await assertSucceeds(write(EDITOR, `households/${HID}/attachments/w-editor.jpg`));
    for (const uid of [VIEWER, LOCKED, ROLE_UIDS.outsider, ROLE_UIDS.left, null]) {
      await assertFails(write(uid, `households/${HID}/attachments/w-${uid ?? 'out'}.jpg`));
      await assertFails(contextOf(uid).storage().ref(SHARED).delete());
    }
    await assertSucceeds(contextOf(EDITOR).storage().ref(`households/${HID}/attachments/w-editor.jpg`).delete());
    await assertSucceeds(contextOf(OWNER).storage().ref(`households/${HID}/attachments/w-owner.jpg`).delete());
  });

  it('refuses a file over 10 MB and a file that is not an image', async () => {
    await assertFails(write(OWNER, `households/${HID}/attachments/big.jpg`, new Uint8Array(10 * 1024 * 1024 + 1)));
    await assertSucceeds(write(OWNER, `households/${HID}/attachments/limit.jpg`, new Uint8Array(10 * 1024 * 1024)));
    await assertFails(write(OWNER, `households/${HID}/attachments/doc.jpg`, BYTES, { contentType: 'text/plain' }));
    await assertFails(write(OWNER, `households/${HID}/attachments/none.jpg`, BYTES, {}));
  });
});

describe('private receipt photos', () => {
  it('only the holder of the membership reads, the owner included', async () => {
    await assertSucceeds(read(EDITOR, zoneFile(EDITOR)));
    for (const uid of [OWNER, VIEWER, ROLE_UIDS.outsider, null]) await assertFails(read(uid, zoneFile(EDITOR)));
  });

  it('only the holder writes and deletes, and only with a role that records', async () => {
    await assertSucceeds(write(EDITOR, zoneFile(EDITOR, 'w1.jpg')));
    await assertSucceeds(write(OWNER, zoneFile(OWNER, 'w1.jpg')));
    await assertFails(write(OWNER, zoneFile(EDITOR, 'w2.jpg')));
    await assertFails(write(EDITOR, zoneFile(OWNER, 'w2.jpg')));
    await assertFails(write(VIEWER, zoneFile(VIEWER, 'w1.jpg')));
    await assertFails(write(LOCKED, zoneFile(LOCKED, 'w1.jpg')));
    await assertFails(write(null, zoneFile(EDITOR, 'w3.jpg')));
    await assertFails(contextOf(OWNER).storage().ref(zoneFile(EDITOR)).delete());
    await assertSucceeds(contextOf(EDITOR).storage().ref(zoneFile(EDITOR, 'w1.jpg')).delete());
  });

  it('refuses a file over 10 MB and a file that is not an image', async () => {
    await assertFails(write(EDITOR, zoneFile(EDITOR, 'big.jpg'), new Uint8Array(10 * 1024 * 1024 + 1)));
    await assertFails(write(EDITOR, zoneFile(EDITOR, 'doc.jpg'), BYTES, { contentType: 'application/pdf' }));
  });
});

describe('every other Storage path', () => {
  const OBJECTS = [
    'users/alice/avatar.png',
    'anything.txt',
    `households/${HID}/other/a1.jpg`,
    `households/${HID}/private/${membershipIdOf(EDITOR)}/other/a1.jpg`,
  ];
  for (const uid of [null, OWNER, EDITOR]) {
    for (const path of OBJECTS) {
      it(`refuses every read and write of ${path} (${uid ?? 'signed out'})`, async () => {
        const ref = contextOf(uid).storage().ref(path);
        await assertFails(ref.getMetadata());
        await assertFails(ref.put(BYTES, JPEG).then());
        await assertFails(ref.delete());
      });
    }
  }
});
