// `aggregateAdminStats` (Story 18.4, spine AD-34): the nightly job (01:00
// Vietnam time) that writes `admin_stats_daily/{d}` for yesterday `d`, the
// per-user `admin_user_meta/{uid}` for people with activity, and deletes the
// `activity` documents older than 13 months (PRD Q-ADM-3).
//
// It reads only `users` (the `last_active_on` day and the `deleted_at`
// tombstone), the `activity` months of active users, `households` (a count),
// `entitlements` and the Auth creation times (for signups). It reads no ledger
// data, no household name and no private zone. Every output is a plain
// document written with `set`, so running it again for the same day with the
// same data gives the same numbers (only `server_updated_at` moves).
//
// The same run first continues the `moveAccountToPrivate` moves that were
// cut short: it shares this job because each job is billed.
//
// The math is pure, in `src/admin/stats.ts`. Logs hold counts only.
import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import {
  FieldValue,
  getFirestore,
  Timestamp,
  type DocumentReference,
  type Firestore,
  type Query,
} from 'firebase-admin/firestore';
import { onSchedule } from 'firebase-functions/v2/scheduler';

import {
  ACTIVITY_WINDOW_DAYS,
  addDays,
  monthsOfWindow,
  oldestKeptMonth,
  premiumBySource,
  stickiness,
  summarizeActivity,
  vietnamDay,
  type ActivityMonth,
  type PremiumBySource,
  type SourceRow,
  type UserActivity,
} from '../admin/stats.ts';
import { COMMAND_REGION } from '../command/define_command.ts';
import { commandLog } from '../command/logger.ts';
import { omitsJob } from '../command/scheduled_jobs.ts';
import { ENTITLEMENTS_COLLECTION } from '../plan/recompute_household_plan.ts';
import { resumeAccountMoves } from './move_account_to_private.ts';

/** Cron of the job, in Vietnam time. */
export const AGGREGATE_ADMIN_STATS_SCHEDULE = '0 1 * * *';

/** Name used in the log. */
export const AGGREGATE_ADMIN_STATS = 'aggregateAdminStats';

export const ADMIN_STATS_COLLECTION = 'admin_stats_daily';
export const ADMIN_USER_META_COLLECTION = 'admin_user_meta';
export const ACTIVITY_COLLECTION = 'activity';

/** How many months of `activity` documents are kept. */
export const ACTIVITY_RETENTION_MONTHS = 13;

const BATCH_SIZE = 400;

/** Counts the users created on a Vietnam day. */
export type SignupCounter = (day: string) => Promise<number>;

/** What the job writes in `admin_stats_daily/{day}` (without `server_updated_at`). */
export interface AdminStatsDay {
  readonly day: string;
  readonly users_total: number;
  readonly households_total: number;
  readonly signups: number;
  readonly dau: number;
  readonly wau: number;
  readonly mau: number;
  readonly stickiness: number;
  readonly recorders_dau: number;
  readonly frequency_buckets: Record<string, number>;
  readonly recording_buckets: Record<string, number>;
  readonly platforms: Record<string, number>;
  readonly premium_by_source: PremiumBySource;
}

/** Counts the Auth users created on [day] (Vietnam time) by walking the user list. */
export async function countAuthSignups(day: string): Promise<number> {
  const app = getApps().find((candidate) => candidate.name === '[DEFAULT]') ?? initializeApp();
  const auth = getAuth(app);
  let count = 0;
  let pageToken: string | undefined;
  do {
    const page = await auth.listUsers(1000, pageToken);
    for (const user of page.users) {
      const created = new Date(user.metadata.creationTime);
      if (!Number.isNaN(created.getTime()) && vietnamDay(created) === day) count++;
    }
    pageToken = page.pageToken;
  } while (pageToken !== undefined);
  return count;
}

async function countOf(query: Query): Promise<number> {
  return (await query.count().get()).data().count;
}

function dateOf(value: unknown): Date | null {
  return value instanceof Timestamp ? value.toDate() : null;
}

function numbers(value: unknown): number[] {
  return Array.isArray(value) ? value.filter((one): one is number => typeof one === 'number') : [];
}

function strings(value: unknown): string[] {
  return Array.isArray(value) ? value.filter((one): one is string => typeof one === 'string') : [];
}

/** The `activity` months of [uid] the window touches. */
async function readActivity(
  db: Firestore,
  uid: string,
  lastActiveOn: string | null,
  months: readonly string[],
): Promise<UserActivity> {
  const refs = months.map((month) => db.collection('users').doc(uid).collection(ACTIVITY_COLLECTION).doc(month));
  const snapshots = await db.getAll(...refs);
  const byMonth: Record<string, ActivityMonth> = {};
  for (const [index, snapshot] of snapshots.entries()) {
    const month = months[index];
    if (month === undefined || !snapshot.exists) continue;
    byMonth[month] = {
      days: numbers(snapshot.get('days')),
      recordedDays: numbers(snapshot.get('recorded_days')),
      platforms: strings(snapshot.get('platforms')),
    };
  }
  return { uid, lastActiveOn, months: byMonth };
}

/** Deletes [refs] in batches. */
async function deleteAll(db: Firestore, refs: readonly DocumentReference[]): Promise<void> {
  for (let start = 0; start < refs.length; start += BATCH_SIZE) {
    const batch = db.batch();
    for (const ref of refs.slice(start, start + BATCH_SIZE)) batch.delete(ref);
    await batch.commit();
  }
}

/** Deletes the `activity` documents of months before [oldest]; returns how many. */
export async function deleteOldActivity(db: Firestore, oldest: string): Promise<number> {
  const snapshot = await db.collectionGroup(ACTIVITY_COLLECTION).select().get();
  const old = snapshot.docs.filter(
    (doc) => doc.ref.parent.parent?.parent.id === 'users' && doc.id < oldest && /^\d{4}-\d{2}$/.test(doc.id),
  );
  await deleteAll(
    db,
    old.map((doc) => doc.ref),
  );
  return old.length;
}

/**
 * Computes and writes the stats of the day before [now] (Vietnam time).
 * Returns what it wrote.
 */
export async function aggregateAdminStatsFor(
  db: Firestore,
  now: Date = new Date(),
  signups: SignupCounter = countAuthSignups,
): Promise<AdminStatsDay> {
  const day = addDays(vietnamDay(now), -1);
  const users = db.collection('users');
  const households = db.collection('households');

  const [usersAll, usersDeleted, householdsAll, householdsDeleted, dau, wau, mau, signupCount] = await Promise.all([
    countOf(users),
    countOf(users.where('deleted_at', '!=', null)),
    countOf(households),
    countOf(households.where('deleted_at', '!=', null)),
    countOf(users.where('last_active_on', '==', day)),
    countOf(users.where('last_active_on', '>=', addDays(day, -6))),
    countOf(users.where('last_active_on', '>=', addDays(day, -(ACTIVITY_WINDOW_DAYS - 1)))),
    signups(day),
  ]);

  // The people active in the window, with the months of their activity.
  const months = monthsOfWindow(day);
  const active = await users
    .where('last_active_on', '>=', addDays(day, -(ACTIVITY_WINDOW_DAYS - 1)))
    .select('last_active_on')
    .get();
  const activity: UserActivity[] = [];
  for (const doc of active.docs) {
    const last: unknown = doc.get('last_active_on');
    activity.push(await readActivity(db, doc.id, typeof last === 'string' ? last : null, months));
  }
  const summary = summarizeActivity(activity, day);

  const entitlements = await db.collection(ENTITLEMENTS_COLLECTION).get();
  const rows: SourceRow[] = entitlements.docs.map((doc) => {
    const applied: unknown = doc.get('applied_hid');
    return {
      source: String(doc.get('source') ?? ''),
      applied: typeof applied === 'string' && applied.length > 0,
      startsAt: dateOf(doc.get('starts_at')),
      expiresAt: dateOf(doc.get('expires_at')),
      revokedAt: dateOf(doc.get('revoked_at')),
    };
  });

  const result: AdminStatsDay = {
    day,
    users_total: usersAll - usersDeleted,
    households_total: householdsAll - householdsDeleted,
    signups: signupCount,
    dau,
    wau,
    mau,
    stickiness: stickiness(dau, mau),
    recorders_dau: summary.recordersDau,
    frequency_buckets: { ...summary.frequencyBuckets },
    recording_buckets: { ...summary.recordingBuckets },
    platforms: { ...summary.platforms },
    premium_by_source: premiumBySource(rows, now),
  };

  await db
    .collection(ADMIN_STATS_COLLECTION)
    .doc(day)
    .set({ ...result, server_updated_at: FieldValue.serverTimestamp() });

  for (let start = 0; start < summary.activeUsers.length; start += BATCH_SIZE) {
    const batch = db.batch();
    for (const user of summary.activeUsers.slice(start, start + BATCH_SIZE)) {
      // Merged: `redeem_blocked` (adminSetRedeemBlocked) lives on the same document.
      batch.set(
        db.collection(ADMIN_USER_META_COLLECTION).doc(user.uid),
        {
          active_days_30: user.activeDays,
          recorded_days_30: user.recordedDays,
          platforms: [...user.platforms],
          last_active_on: user.lastActiveOn,
          server_updated_at: FieldValue.serverTimestamp(),
        },
        { merge: true },
      );
    }
    await batch.commit();
  }

  await deleteOldActivity(db, oldestKeptMonth(day, ACTIVITY_RETENTION_MONTHS));
  return result;
}

/** The scheduled function; exported from `src/index.ts`. */
export const aggregateAdminStats = onSchedule(
  {
    schedule: AGGREGATE_ADMIN_STATS_SCHEDULE,
    omit: omitsJob('aggregateAdminStats', process.env['GCLOUD_PROJECT']),
    timeZone: 'Asia/Ho_Chi_Minh',
    region: COMMAND_REGION,
    timeoutSeconds: 540,
    maxInstances: 1,
  },
  async () => {
    const app = getApps().find((candidate) => candidate.name === '[DEFAULT]') ?? initializeApp();
    const started = Date.now();
    try {
      await resumeAccountMoves(getFirestore(app));
      const result = await aggregateAdminStatsFor(getFirestore(app));
      commandLog.write({
        severity: 'INFO',
        message: 'command_succeeded',
        command: AGGREGATE_ADMIN_STATS,
        users_total: result.users_total,
        duration_ms: Date.now() - started,
      });
    } catch (error) {
      commandLog.write({
        severity: 'ERROR',
        message: 'command_failed',
        command: AGGREGATE_ADMIN_STATS,
        error_type: error instanceof Error ? error.name : 'unknown',
      });
      throw error;
    }
  },
);
