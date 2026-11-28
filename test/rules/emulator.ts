// Shared setup of the rules tests: project demo-ourmoney (never a real
// project) on an Emulator that is already running, for example:
//   npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "npm --prefix test/rules test"
// The hosts come from the usual environment variables, with the ports of
// firebase.json as defaults.
import { readFileSync } from 'node:fs';

import type { HostAndPort } from '@firebase/rules-unit-testing';

export const PROJECT_ID = 'demo-ourmoney';

/** Text of a rules file at the project root, for example `firestore.rules`. */
export function rulesFile(name: string): string {
  return readFileSync(new URL(`../../${name}`, import.meta.url), 'utf8');
}

function hostAndPort(variable: string, fallback: string): HostAndPort {
  const value = process.env[variable] ?? fallback;
  const separator = value.lastIndexOf(':');
  return { host: value.slice(0, separator), port: Number(value.slice(separator + 1)) };
}

export const firestoreEmulator = (): HostAndPort =>
  hostAndPort('FIRESTORE_EMULATOR_HOST', '127.0.0.1:8080');

export const storageEmulator = (): HostAndPort =>
  hostAndPort('FIREBASE_STORAGE_EMULATOR_HOST', '127.0.0.1:9199');
