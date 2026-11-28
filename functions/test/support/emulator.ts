// Points firebase-admin at the Firestore Emulator of project demo-ourmoney
// (never a real project) and checks that it is running. The Emulator is
// started outside the tests, for example:
//   npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix functions test"
export const PROJECT_ID = 'demo-ourmoney';

const host = process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8080';
process.env.FIRESTORE_EMULATOR_HOST = host;
process.env.GCLOUD_PROJECT = PROJECT_ID;

/** Fails with a clear message when the Firestore Emulator does not answer. */
export async function requireFirestoreEmulator(): Promise<void> {
  try {
    await fetch(`http://${host}/`);
  } catch {
    throw new Error(
      `The Firestore Emulator does not answer at ${host}. Start it first: ` +
        `npx firebase-tools@15.37.0 emulators:exec --project ${PROJECT_ID} "npm --prefix functions test"`,
    );
  }
}
