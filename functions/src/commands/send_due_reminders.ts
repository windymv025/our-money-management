// `sendDueReminders` (Story 12.3, FR-56, AD-5, AD-17): the scheduled Command
// that sends the daily bookkeeping reminder to the browsers that asked for it
// (Web Push through Firebase Cloud Messaging). The Android app schedules its
// own reminder on the device and is not part of this.
//
// Frequency: every 5 minutes (REMINDER_SCHEDULE). A reminder is due from its
// set time (in the time zone of the device) for REMINDER_GRACE_MINUTES, so a
// run that is late or missed still sends it, and one that is later than that
// does not wake the user at a strange hour. A device gets at most one a day:
// `reminder_last_sent_on` (the local date, written here only) says so.
//
// It reads `users/{uid}/devices/{deviceId}` where `reminder_enabled` is true
// (a collection group query on that one field, with its index exemption in
// firestore.indexes.json), and sends only to a device that has a `push_token`
// and a `time_zone`, whose user has no `deleted_at` tombstone and is still
// an active owner or Recorder (a viewer records nothing). The text follows
// the language in `users/{uid}.locale`; it has no amount, note or name
// (AD-15). A token the push service no longer knows is removed.
//
// A run that sent, or failed to send, something writes one structured log
// entry and one `audit_log` row (counts and device IDs only, never a token);
// a run with nothing due writes neither.
import { getApps, initializeApp } from 'firebase-admin/app';
import {
  FieldValue,
  getFirestore,
  type DocumentData,
  type Firestore,
  type QueryDocumentSnapshot,
} from 'firebase-admin/firestore';
import { getMessaging, type Message } from 'firebase-admin/messaging';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { v7 as uuidv7 } from 'uuid';

import { AUDIT_LOG_COLLECTION, auditLogDocument } from '../command/audit_log.ts';
import { COMMAND_REGION } from '../command/define_command.ts';
import { commandLog } from '../command/logger.ts';
import { omitsJob } from '../command/scheduled_jobs.ts';

/** How often the function runs (App Engine cron syntax). */
export const REMINDER_SCHEDULE = 'every 5 minutes';

/** How long after its set time a reminder is still sent. */
export const REMINDER_GRACE_MINUTES = 30;

/** Name used in the audit row and the log. */
export const SEND_DUE_REMINDERS = 'sendDueReminders';

/** Subject of the audit row: no user is the caller of a scheduled run. */
const AUDIT_ACTOR = 'system';

/** At most this many device IDs go into one audit row. */
const MAX_AUDIT_TARGETS = 50;

/** FCM error codes that mean the token will never work again. */
const DEAD_TOKEN_CODES = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
]);

type Language = 'vi' | 'en';

/** The words of the reminder: the same as the Android notification. */
const TEXT: Readonly<Record<Language, { readonly title: string; readonly body: string }>> = {
  vi: { title: 'Đến giờ ghi sổ', body: 'Dành ít phút ghi lại các giao dịch hôm nay nhé.' },
  en: { title: 'Time to record', body: "Take a moment to record today's transactions." },
};

/** What is sent to one browser. */
export interface ReminderMessage {
  readonly token: string;
  readonly title: string;
  readonly body: string;
}

/** Sends one Web Push; throws the FCM error (with its `code`) on failure. */
export type SendReminder = (message: ReminderMessage) => Promise<void>;

/** What one run did. */
export interface ReminderRun {
  readonly considered: number;
  readonly sent: number;
  readonly failed: number;
  readonly removedTokens: number;
  readonly sentDeviceIds: readonly string[];
}

/** The date (`YYYY-MM-DD`) and minute of the day in [timeZone] at [now]; `null` for an unknown zone. */
export function localTime(now: Date, timeZone: string): { date: string; minutes: number } | null {
  try {
    const parts = new Intl.DateTimeFormat('en-CA', {
      timeZone,
      hourCycle: 'h23',
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
      hour: '2-digit',
      minute: '2-digit',
    }).formatToParts(now);
    const part = (type: string): string => parts.find((item) => item.type === type)?.value ?? '';
    const hour = Number(part('hour'));
    const minute = Number(part('minute'));
    if (!Number.isInteger(hour) || !Number.isInteger(minute)) return null;
    return { date: `${part('year')}-${part('month')}-${part('day')}`, minutes: hour * 60 + minute };
  } catch {
    return null;
  }
}

/**
 * Whether the reminder of a device is due at [now]: the set time has come
 * (at most REMINDER_GRACE_MINUTES ago) and it was not sent today (local date).
 */
export function isDue(data: DocumentData, now: Date): boolean {
  const { reminder_hour: hour, reminder_minute: minute, time_zone: zone, reminder_last_sent_on: last } = data;
  if (typeof hour !== 'number' || typeof minute !== 'number' || typeof zone !== 'string') return false;
  const local = localTime(now, zone);
  if (local === null) return false;
  const late = local.minutes - (hour * 60 + minute);
  return late >= 0 && late < REMINDER_GRACE_MINUTES && last !== local.date;
}

/** What the run needs to know about a user, read once per run. */
interface Recipient {
  readonly mayRecord: boolean;
  readonly language: Language;
}

/**
 * Whether the user may get the reminder (no `deleted_at` tombstone, an active
 * owner or Recorder somewhere) and in which language.
 */
async function recipientOf(db: Firestore, uid: string): Promise<Recipient> {
  const user = await db.collection('users').doc(uid).get();
  const language: Language = user.get('locale') === 'en' ? 'en' : 'vi';
  if (user.exists && user.get('deleted_at') != null) return { mayRecord: false, language };
  const members = await db.collectionGroup('members').where('uid', '==', uid).get();
  const mayRecord = members.docs.some((doc) => {
    const role: unknown = doc.get('role');
    return doc.get('status') === 'active' && (role === 'owner' || role === 'editor');
  });
  return { mayRecord, language };
}

function errorCode(error: unknown): string {
  const code = (error as { code?: unknown } | null)?.code;
  return typeof code === 'string' ? code : 'unknown';
}

/**
 * Sends the reminders due at [now] through [send]. Never throws for one
 * device: a failure counts and the run goes on.
 */
export async function runDueReminders(args: {
  db: Firestore;
  send: SendReminder;
  now: Date;
}): Promise<ReminderRun> {
  const { db, send, now } = args;
  const snapshot = await db.collectionGroup('devices').where('reminder_enabled', '==', true).get();
  const recipients = new Map<string, Recipient>();
  let considered = 0;
  let failed = 0;
  let removedTokens = 0;
  const sentDeviceIds: string[] = [];

  for (const doc of snapshot.docs) {
    const data = doc.data();
    const token: unknown = data.push_token;
    if (typeof token !== 'string' || token.length === 0 || !isDue(data, now)) continue;
    considered += 1;
    const uid = doc.ref.parent.parent?.id;
    if (uid === undefined) continue;
    try {
      let recipient = recipients.get(uid);
      if (recipient === undefined) {
        recipient = await recipientOf(db, uid);
        recipients.set(uid, recipient);
      }
      if (!recipient.mayRecord) continue;
      const words = TEXT[recipient.language];
      try {
        await send({ token, title: words.title, body: words.body });
      } catch (error) {
        if (DEAD_TOKEN_CODES.has(errorCode(error))) {
          await doc.ref.update({ push_token: FieldValue.delete() });
          removedTokens += 1;
        } else {
          failed += 1;
        }
        continue;
      }
      sentDeviceIds.push(doc.id);
    } catch {
      failed += 1;
      continue;
    }
    // The push went out. A day mark that cannot be written costs at most a
    // second push in the grace window, never a lost one.
    try {
      await markSent(doc, now);
    } catch {
      // Counted as sent above.
    }
  }
  return { considered, sent: sentDeviceIds.length, failed, removedTokens, sentDeviceIds };
}

async function markSent(doc: QueryDocumentSnapshot, now: Date): Promise<void> {
  const zone: unknown = doc.get('time_zone');
  const local = typeof zone === 'string' ? localTime(now, zone) : null;
  if (local !== null) await doc.ref.update({ reminder_last_sent_on: local.date });
}

/** The log entry and the audit row of a run that did something. */
async function recordRun(db: Firestore, run: ReminderRun, startedAt: number): Promise<void> {
  const failedRun = run.failed > 0;
  commandLog.write({
    severity: failedRun ? 'WARNING' : 'INFO',
    message: failedRun ? 'command_failed' : 'command_succeeded',
    command: SEND_DUE_REMINDERS,
    sent_count: run.sent,
    failed_count: run.failed,
    duration_ms: Date.now() - startedAt,
  });
  try {
    await db
      .collection(AUDIT_LOG_COLLECTION)
      .doc(uuidv7())
      .set(
        auditLogDocument({
          command: SEND_DUE_REMINDERS,
          uid: AUDIT_ACTOR,
          targetIds: run.sentDeviceIds.slice(0, MAX_AUDIT_TARGETS),
          result: failedRun && run.sent === 0 ? 'failed' : 'succeeded',
          failureCode: 'send_failed',
        }),
      );
  } catch {
    commandLog.write({ severity: 'ERROR', message: 'audit_log_failed', command: SEND_DUE_REMINDERS });
  }
}

/** Runs one pass: sends what is due and records the run when it did something. */
export async function sendDueRemindersOnce(args: {
  db: Firestore;
  send: SendReminder;
  now?: Date;
}): Promise<ReminderRun> {
  const startedAt = Date.now();
  const run = await runDueReminders({ db: args.db, send: args.send, now: args.now ?? new Date() });
  if (run.sent > 0 || run.failed > 0 || run.removedTokens > 0) await recordRun(args.db, run, startedAt);
  return run;
}

/** The FCM request for [message]: data only, so the push worker shows it. */
export function buildFcmMessage({ token, title, body }: ReminderMessage): Message {
  return {
    token,
    data: { title, body },
    webpush: { headers: { TTL: '3600', Urgency: 'normal' } },
  };
}

/** Web Push through FCM. */
const sendThroughFcm: SendReminder = async (message) => {
  await getMessaging().send(buildFcmMessage(message));
};

/** The scheduled function; export it from `src/index.ts` to deploy it. */
export const sendDueReminders = onSchedule(
  {
    schedule: REMINDER_SCHEDULE,
    omit: omitsJob('sendDueReminders', process.env['GCLOUD_PROJECT']),
    timeZone: 'Asia/Ho_Chi_Minh',
    region: COMMAND_REGION,
    timeoutSeconds: 120,
    maxInstances: 1,
  },
  async () => {
    const app = getApps().find((candidate) => candidate.name === '[DEFAULT]') ?? initializeApp();
    await sendDueRemindersOnce({ db: getFirestore(app), send: sendThroughFcm });
  },
);
