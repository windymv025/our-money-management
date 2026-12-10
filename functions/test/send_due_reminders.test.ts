// Tests of `sendDueReminders` (Story 12.3) on the Firestore Emulator: the
// scheduled run is called through `sendDueRemindersOnce` with a fake push
// sender, so nothing reaches Firebase Cloud Messaging.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { after, before, beforeEach, afterEach, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp, type DocumentData, type Firestore } from 'firebase-admin/firestore';
import { v7 as uuidv7 } from 'uuid';

import { AUDIT_LOG_COLLECTION } from '../src/command/audit_log.ts';
import { commandLog } from '../src/command/logger.ts';
import {
  isDue,
  localTime,
  REMINDER_GRACE_MINUTES,
  sendDueRemindersOnce,
  type ReminderMessage,
} from '../src/commands/send_due_reminders.ts';

const ZONE = 'Asia/Ho_Chi_Minh';
// 13:00 UTC is 20:00 in Ho Chi Minh City (UTC+7).
const AT_2000 = new Date('2026-12-09T13:00:00Z');
const minutesLater = (minutes: number): Date => new Date(AT_2000.getTime() + minutes * 60_000);

let db: Firestore;
const created: string[] = [];

/** A device document; an override of `undefined` leaves the field out. */
function device(overrides: DocumentData = {}): DocumentData {
  const data: DocumentData = {
    reminder_enabled: true,
    reminder_hour: 20,
    reminder_minute: 0,
    push_token: 'token-secret',
    time_zone: ZONE,
    ...overrides,
  };
  return Object.fromEntries(Object.entries(data).filter(([, value]) => value !== undefined));
}

/** A user who may record (an active editor somewhere) with a device. */
async function seed(options: {
  uid: string;
  deviceId?: string;
  data?: DocumentData;
  locale?: string;
  role?: string;
  status?: string;
  user?: DocumentData;
}): Promise<string> {
  const { uid, data = device(), locale = 'vi', role = 'editor', status = 'active', user = {} } = options;
  const deviceId = options.deviceId ?? uuidv7();
  await db.doc(`users/${uid}`).set({ locale, ...user });
  await db.doc(`users/${uid}/devices/${deviceId}`).set(data);
  await db.doc(`households/h-${uid}/members/${uid}`).set({ uid, role, status });
  created.push(`users/${uid}/devices/${deviceId}`, `users/${uid}`, `households/h-${uid}/members/${uid}`);
  return deviceId;
}

function newUid(): string {
  return `rem-${uuidv7()}`;
}

describe('sendDueReminders (Story 12.3)', () => {
  const sent: ReminderMessage[] = [];
  const send = (message: ReminderMessage): Promise<void> => {
    sent.push(message);
    return Promise.resolve();
  };

  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
    db = getFirestore();
  });

  beforeEach(() => {
    sent.length = 0;
    mock.method(commandLog, 'write', () => {});
  });

  afterEach(async () => {
    mock.restoreAll();
    await Promise.all(created.splice(0).map((path) => db.doc(path).delete()));
  });

  after(async () => {
    const rows = await db.collection(AUDIT_LOG_COLLECTION).where('command', '==', 'sendDueReminders').get();
    await Promise.all(rows.docs.map((row) => row.ref.delete()));
  });

  it('sends the reminder at its time, in the language of the user, with no amount or name', async () => {
    const uid = newUid();
    const id = await seed({ uid, locale: 'en' });
    const other = newUid();
    const otherId = await seed({ uid: other, locale: 'vi' });
    const run = await sendDueRemindersOnce({ db, send, now: AT_2000 });
    assert.ok(run.sentDeviceIds.includes(id));
    assert.ok(run.sentDeviceIds.includes(otherId));
    const english = sent.find((message) => message.title === 'Time to record');
    const vietnamese = sent.find((message) => message.title === 'Đến giờ ghi sổ');
    assert.ok(english !== undefined && vietnamese !== undefined);
    for (const message of sent) assert.equal(message.token, 'token-secret');
    assert.doesNotMatch(JSON.stringify(sent), /\d{3}/);
  });

  it('sends once a day: the local date is kept and a later run skips it', async () => {
    const uid = newUid();
    const id = await seed({ uid });
    const first = await sendDueRemindersOnce({ db, send, now: AT_2000 });
    assert.ok(first.sentDeviceIds.includes(id));
    const stored = (await db.doc(`users/${uid}/devices/${id}`).get()).data();
    assert.equal(stored?.reminder_last_sent_on, '2026-12-09');
    const again = await sendDueRemindersOnce({ db, send, now: minutesLater(5) });
    assert.ok(!again.sentDeviceIds.includes(id));
    const nextDay = await sendDueRemindersOnce({ db, send, now: minutesLater(24 * 60) });
    assert.ok(nextDay.sentDeviceIds.includes(id));
  });

  it('does not send before the time, or later than the grace period', async () => {
    const uid = newUid();
    const id = await seed({ uid });
    const early = await sendDueRemindersOnce({ db, send, now: minutesLater(-1) });
    assert.ok(!early.sentDeviceIds.includes(id));
    const late = await sendDueRemindersOnce({ db, send, now: minutesLater(REMINDER_GRACE_MINUTES) });
    assert.ok(!late.sentDeviceIds.includes(id));
    const inGrace = await sendDueRemindersOnce({ db, send, now: minutesLater(REMINDER_GRACE_MINUTES - 1) });
    assert.ok(inGrace.sentDeviceIds.includes(id));
  });

  it('skips a device that is off, has no token or no time zone, or an unknown zone', async () => {
    const ids = [
      await seed({ uid: newUid(), data: device({ reminder_enabled: false }) }),
      await seed({ uid: newUid(), data: device({ push_token: undefined }) }),
      await seed({ uid: newUid(), data: device({ time_zone: undefined }) }),
      await seed({ uid: newUid(), data: device({ time_zone: 'Not/AZone' }) }),
    ];
    const run = await sendDueRemindersOnce({ db, send, now: AT_2000 });
    for (const id of ids) assert.ok(!run.sentDeviceIds.includes(id));
  });

  it('skips a deleted account, a viewer, an ended member and a user with no household', async () => {
    const deleted = await seed({ uid: newUid(), user: { deleted_at: Timestamp.fromMillis(5) } });
    const viewer = await seed({ uid: newUid(), role: 'viewer' });
    const left = await seed({ uid: newUid(), status: 'left' });
    const lonelyUid = newUid();
    const lonely = uuidv7();
    await db.doc(`users/${lonelyUid}/devices/${lonely}`).set(device());
    created.push(`users/${lonelyUid}/devices/${lonely}`);
    const run = await sendDueRemindersOnce({ db, send, now: AT_2000 });
    for (const id of [deleted, viewer, left, lonely]) assert.ok(!run.sentDeviceIds.includes(id));
  });

  it('removes a token the push service no longer knows, and counts other failures', async () => {
    const goneUid = newUid();
    const gone = await seed({ uid: goneUid, data: device({ push_token: 'dead-token' }) });
    const brokenUid = newUid();
    const broken = await seed({ uid: brokenUid, data: device({ push_token: 'broken-token' }) });
    const run = await sendDueRemindersOnce({
      db,
      now: AT_2000,
      send: ({ token }) => {
        if (token === 'dead-token') {
          return Promise.reject(Object.assign(new Error('x'), { code: 'messaging/registration-token-not-registered' }));
        }
        if (token === 'broken-token') {
          return Promise.reject(Object.assign(new Error('x'), { code: 'messaging/internal-error' }));
        }
        return Promise.resolve();
      },
    });
    assert.ok(run.removedTokens >= 1);
    assert.ok(run.failed >= 1);
    const goneData = (await db.doc(`users/${goneUid}/devices/${gone}`).get()).data();
    assert.equal(goneData?.push_token, undefined);
    assert.equal(goneData?.reminder_enabled, true);
    const brokenData = (await db.doc(`users/${brokenUid}/devices/${broken}`).get()).data();
    assert.equal(brokenData?.push_token, 'broken-token');
    assert.equal(brokenData?.reminder_last_sent_on, undefined);
  });

  it('writes one filtered audit row and one structured log entry, without the token', async () => {
    const write = mock.method(commandLog, 'write', () => {});
    const uid = newUid();
    const id = await seed({ uid });
    await db
      .collection(AUDIT_LOG_COLLECTION)
      .where('command', '==', 'sendDueReminders')
      .get()
      .then((rows) => Promise.all(rows.docs.map((row) => row.ref.delete())));
    await sendDueRemindersOnce({ db, send, now: AT_2000 });
    const rows = await db.collection(AUDIT_LOG_COLLECTION).where('command', '==', 'sendDueReminders').get();
    assert.equal(rows.size, 1);
    const row = rows.docs[0]!.data();
    assert.equal(row.uid, 'system');
    assert.equal(row.result, 'succeeded');
    assert.ok((row.target_ids as string[]).includes(id));
    assert.doesNotMatch(JSON.stringify(row), /token-secret/);
    const entries = write.mock.calls.map((call) => call.arguments[0]);
    assert.equal(entries.length, 1);
    assert.equal(entries[0]?.message, 'command_succeeded');
    assert.equal(entries[0]?.command, 'sendDueReminders');
    assert.doesNotMatch(JSON.stringify(entries), /token-secret/);
  });

  it('writes no audit row and no log entry when nothing is due', async () => {
    const write = mock.method(commandLog, 'write', () => {});
    const before = await db.collection(AUDIT_LOG_COLLECTION).where('command', '==', 'sendDueReminders').get();
    const run = await sendDueRemindersOnce({ db, send, now: minutesLater(-300) });
    assert.equal(run.sent, 0);
    const after = await db.collection(AUDIT_LOG_COLLECTION).where('command', '==', 'sendDueReminders').get();
    assert.equal(after.size, before.size);
    assert.equal(write.mock.callCount(), 0);
  });
});

describe('reminder time helpers', () => {
  it('reads the local date and minute in a time zone', () => {
    assert.deepEqual(localTime(AT_2000, ZONE), { date: '2026-12-09', minutes: 20 * 60 });
    assert.deepEqual(localTime(AT_2000, 'America/New_York'), { date: '2026-12-09', minutes: 8 * 60 });
    assert.deepEqual(localTime(new Date('2026-12-09T20:30:00Z'), ZONE), { date: '2026-12-10', minutes: 3 * 60 + 30 });
    assert.equal(localTime(AT_2000, 'Not/AZone'), null);
  });

  it('is due from the set time for the grace period, once a local day', () => {
    assert.equal(isDue(device(), AT_2000), true);
    assert.equal(isDue(device(), minutesLater(-1)), false);
    assert.equal(isDue(device({ reminder_last_sent_on: '2026-12-09' }), AT_2000), false);
    assert.equal(isDue(device({ reminder_last_sent_on: '2026-12-08' }), AT_2000), true);
    assert.equal(isDue(device({ reminder_hour: '20' }), AT_2000), false);
    assert.equal(isDue(device({ time_zone: undefined }), AT_2000), false);
  });
});
