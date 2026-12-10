// Tests of the `setAnnouncementTopic` Command (Story 12.9) on the Firestore
// Emulator, called through firebase-functions-test, with a fake FCM topic
// client: nothing reaches Firebase Cloud Messaging.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, type DocumentData } from 'firebase-admin/firestore';
import type { CallableRequest } from 'firebase-functions/https';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { AUDIT_LOG_COLLECTION } from '../src/command/audit_log.ts';
import { commandLog } from '../src/command/logger.ts';
import {
  announcementTopic,
  parseAnnouncementTopicRequest,
  setAnnouncementTopic,
  useTopicMessaging,
  type TopicMessaging,
} from '../src/commands/set_announcement_topic.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const call = testEnv.wrap(setAnnouncementTopic);

const TOKEN = 'secret-web-push-token';

function request(data: unknown, uid?: string): CallableRequest {
  const auth = uid === undefined ? undefined : { uid, token: { uid }, rawToken: 'test-token' };
  return { data, auth, rawRequest: {}, acceptsStreaming: false } as unknown as CallableRequest;
}

const newUid = (): string => `ann-${uuidv7()}`;

function payload(deviceId: string, overrides: Record<string, unknown> = {}): Record<string, unknown> {
  return { device_id: deviceId, enabled: true, language: 'vi', ...overrides };
}

interface Call {
  readonly action: 'subscribe' | 'unsubscribe';
  readonly token: string;
  readonly topic: string;
}

describe('setAnnouncementTopic (Story 12.9)', () => {
  const calls: Call[] = [];
  let failWith: { code: string } | undefined;
  const fake: TopicMessaging = {
    subscribe: (token, topic) => record('subscribe', token, topic),
    unsubscribe: (token, topic) => record('unsubscribe', token, topic),
  };
  function record(action: Call['action'], token: string, topic: string): Promise<void> {
    if (failWith !== undefined) return Promise.reject(Object.assign(new Error('fcm'), failWith));
    calls.push({ action, token, topic });
    return Promise.resolve();
  }
  const created: string[] = [];
  const db = () => getFirestore();

  async function seedDevice(uid: string, data: DocumentData = { push_token: TOKEN }): Promise<string> {
    const deviceId = uuidv7();
    await db().doc(`users/${uid}/devices/${deviceId}`).set({
      reminder_enabled: false,
      reminder_hour: 20,
      reminder_minute: 0,
      ...data,
    });
    created.push(`users/${uid}/devices/${deviceId}`);
    return deviceId;
  }

  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
  });

  beforeEach(() => {
    calls.length = 0;
    failWith = undefined;
    useTopicMessaging(fake);
    mock.method(commandLog, 'write', () => {});
  });

  afterEach(async () => {
    mock.restoreAll();
    useTopicMessaging(undefined);
    await Promise.all(created.splice(0).map((path) => db().doc(path).delete()));
  });

  after(() => {
    testEnv.cleanup();
  });

  it('joins the topic of the language and leaves the other one', async () => {
    const uid = newUid();
    const deviceId = await seedDevice(uid);

    const response = await call(request(payload(deviceId, { language: 'en' }), uid));

    assert.deepEqual(response, { applied: true });
    assert.deepEqual(calls, [
      { action: 'unsubscribe', token: TOKEN, topic: 'announcements_vi' },
      { action: 'subscribe', token: TOKEN, topic: 'announcements_en' },
    ]);
    const stored = (await db().doc(`users/${uid}/devices/${deviceId}`).get()).data();
    assert.equal(stored?.announcement_topic, 'announcements_en');
    assert.ok(stored?.server_updated_at !== undefined);
  });

  it('a change of language switches the topic, and calling again repeats the same work', async () => {
    const uid = newUid();
    const deviceId = await seedDevice(uid);
    await call(request(payload(deviceId, { language: 'vi' }), uid));
    calls.length = 0;
    await call(request(payload(deviceId, { language: 'en' }), uid));
    assert.deepEqual(
      calls.filter((item) => item.action === 'subscribe'),
      [{ action: 'subscribe', token: TOKEN, topic: 'announcements_en' }],
    );
    calls.length = 0;
    await call(request(payload(deviceId, { language: 'en' }), uid));
    assert.deepEqual(
      calls.filter((item) => item.action === 'subscribe'),
      [{ action: 'subscribe', token: TOKEN, topic: 'announcements_en' }],
    );
  });

  it('leaves both topics when it is turned off', async () => {
    const uid = newUid();
    const deviceId = await seedDevice(uid, { push_token: TOKEN, announcement_topic: 'announcements_vi' });

    const response = await call(request(payload(deviceId, { enabled: false }), uid));

    assert.deepEqual(response, { applied: true });
    assert.deepEqual(calls.map((item) => `${item.action}:${item.topic}`).sort(), [
      'unsubscribe:announcements_en',
      'unsubscribe:announcements_vi',
    ]);
    const stored = (await db().doc(`users/${uid}/devices/${deviceId}`).get()).data();
    assert.equal(stored?.announcement_topic, undefined);
  });

  it('reads the token only from the caller\'s own device document', async () => {
    const owner = newUid();
    const ownerDevice = await seedDevice(owner, { push_token: 'owners-token' });
    const caller = newUid();
    const callerDevice = await seedDevice(caller, { push_token: 'callers-token' });

    // The caller names the owner's device ID: their own document does not have it.
    const stolen = await call(request(payload(ownerDevice), caller));
    assert.deepEqual(stolen, { applied: false });
    assert.equal(calls.length, 0);

    await call(request(payload(callerDevice), caller));
    assert.ok(calls.every((item) => item.token === 'callers-token'));
  });

  it('does nothing for a device with no document or no token', async () => {
    const uid = newUid();
    const noToken = await seedDevice(uid, {});
    assert.deepEqual(await call(request(payload(noToken), uid)), { applied: false });
    assert.deepEqual(await call(request(payload(uuidv7()), uid)), { applied: false });
    assert.deepEqual(calls, []);
  });

  it('refuses a caller who is not signed in', async () => {
    await assert.rejects(call(request(payload(uuidv7()))), { code: 'unauthenticated' });
  });

  it('refuses a request that carries a token or any other field', async () => {
    const uid = newUid();
    const deviceId = await seedDevice(uid);
    for (const bad of [
      payload(deviceId, { token: TOKEN }),
      payload(deviceId, { language: 'fr' }),
      payload(deviceId, { enabled: 'yes' }),
      payload('not-a-uuid'),
      { device_id: deviceId, enabled: true },
      null,
      'text',
    ]) {
      await assert.rejects(call(request(bad, uid)), { code: 'invalid-argument' });
    }
    assert.deepEqual(calls, []);
    assert.throws(() => parseAnnouncementTopicRequest([]), { code: 'invalid-argument' });
  });

  it('removes a token FCM no longer knows', async () => {
    const uid = newUid();
    const deviceId = await seedDevice(uid);
    failWith = { code: 'messaging/registration-token-not-registered' };

    await call(request(payload(deviceId), uid));

    const stored = (await db().doc(`users/${uid}/devices/${deviceId}`).get()).data();
    assert.equal(stored?.push_token, undefined);
    assert.equal(stored?.announcement_topic, undefined);
  });

  it('answers a failure of FCM with an error and keeps the token', async () => {
    const uid = newUid();
    const deviceId = await seedDevice(uid);
    failWith = { code: 'messaging/internal-error' };

    await assert.rejects(call(request(payload(deviceId), uid)), { code: 'internal' });

    const stored = (await db().doc(`users/${uid}/devices/${deviceId}`).get()).data();
    assert.equal(stored?.push_token, TOKEN);
  });

  it('writes one audit row with the device ID and no token, and logs without the token', async () => {
    const uid = newUid();
    const deviceId = await seedDevice(uid);
    const logs: unknown[] = [];
    mock.restoreAll();
    mock.method(commandLog, 'write', (entry: unknown) => logs.push(entry));

    await call(request(payload(deviceId), uid));

    const rows = await db().collection(AUDIT_LOG_COLLECTION).where('uid', '==', uid).get();
    assert.equal(rows.size, 1);
    const row = rows.docs[0]!;
    created.push(row.ref.path);
    assert.equal(row.get('command'), 'setAnnouncementTopic');
    assert.equal(row.get('result'), 'succeeded');
    assert.deepEqual(row.get('target_ids'), [deviceId]);
    assert.ok(!JSON.stringify(row.data()).includes(TOKEN));
    assert.ok(!JSON.stringify(logs).includes(TOKEN));
  });

  it('names the topics announcements_vi and announcements_en', () => {
    assert.equal(announcementTopic('vi'), 'announcements_vi');
    assert.equal(announcementTopic('en'), 'announcements_en');
  });
});
