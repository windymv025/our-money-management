// A Command must still reach Firestore when another Admin app already exists
// but the default one does not. On Cloud Functions, firebase-functions creates
// its own named app to check App Check tokens before the Command runs.
// Runs in its own process (node --test), so no other test made the default app.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';

import { deleteApp, getApps, initializeApp, type App } from 'firebase-admin/app';
import type { CallableRequest } from 'firebase-functions/https';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { recordConsent } from '../src/commands/record_consent.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callRecordConsent = testEnv.wrap(recordConsent);

describe('Commands with only a named Admin app', () => {
  let namedApp: App;

  before(async () => {
    await requireFirestoreEmulator();
    namedApp = initializeApp({ projectId: PROJECT_ID }, 'named-app-from-another-sdk');
  });

  after(async () => {
    testEnv.cleanup();
    await Promise.all(getApps().map((app) => deleteApp(app)));
  });

  it('creates the default app and writes', async () => {
    assert.deepEqual(
      getApps().map((app) => app.name),
      [namedApp.name],
    );
    const uid = `user-${uuidv7()}`;
    const data = {
      policy_version: 1,
      locale: 'vi',
      platform: 'web',
      app_version: '0.1.0+1',
      choices: { core: true, analytics: false, error_reports: false },
    };
    const request = { data, auth: { uid, token: { uid }, rawToken: 'test-token' }, rawRequest: {}, acceptsStreaming: false };

    await callRecordConsent(request as unknown as CallableRequest);

    assert.ok(getApps().some((app) => app.name === '[DEFAULT]'));
  });
});
