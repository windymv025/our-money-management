// `expireEntitlements` (Story 18.1, AD-33): the hourly job that recomputes
// `households/{hid}/server/plan` for households with a source that expired.
// It never deletes a source and never changes one. The app already treats an
// expired source as over (it runs `effectivePlan` over the summary), so the
// job only keeps the stored summary, and the server's own reads of it, right.
//
// A source counts when its `expires_at` or `starts_at` fell in the last [LOOKBACK_DAYS] days
// up to now and it is applied to a household; each such household is
// recomputed in its own transaction and written only when the summary would
// change, so a run is idempotent and a second run writes nothing. A run that
// changed something writes one structured log entry with the count; no
// names, no amounts.
import { getApps, initializeApp } from 'firebase-admin/app';
import {
  FieldValue,
  getFirestore,
  Timestamp,
  type Firestore,
  type Transaction,
} from 'firebase-admin/firestore';
import { onSchedule } from 'firebase-functions/v2/scheduler';

import { COMMAND_REGION, type CommandWrites } from '../command/define_command.ts';
import { commandLog } from '../command/logger.ts';
import { omitsJob } from '../command/scheduled_jobs.ts';
import {
  ENTITLEMENTS_COLLECTION,
  planDocumentData,
  planDocumentRef,
  planFromReads,
  readPlanReads,
} from '../plan/recompute_household_plan.ts';

/** How often the job runs (App Engine cron syntax). */
export const EXPIRE_ENTITLEMENTS_SCHEDULE = 'every 60 minutes';

/** Name used in the log. */
export const EXPIRE_ENTITLEMENTS = 'expireEntitlements';

/**
 * How far back an expiry is looked for, so a run missed for a while is caught
 * up by the next one. Older expiries were recomputed long ago.
 */
export const LOOKBACK_DAYS = 7;

const DAY_MILLIS = 24 * 60 * 60 * 1000;

/** [CommandWrites] over a plain transaction, for jobs that have no Command. */
export function jobWrites(transaction: Transaction): CommandWrites {
  const stamped = (data: Record<string, unknown>) => ({ ...data, server_updated_at: FieldValue.serverTimestamp() });
  return {
    get: (ref) => transaction.get(ref),
    query: (query) => transaction.get(query),
    create: (ref, data) => {
      transaction.create(ref, stamped(data));
    },
    set: (ref, data, options) => {
      if (options === undefined) transaction.set(ref, stamped(data));
      else transaction.set(ref, stamped(data), options);
    },
    update: (ref, data) => {
      transaction.update(ref, stamped(data));
    },
    delete: (ref) => {
      transaction.delete(ref);
    },
  };
}

/** The stored summary reduced to plain values, to compare with a new one. */
function comparable(data: Record<string, unknown> | undefined): string {
  const millis = (value: unknown): number | null => (value instanceof Timestamp ? value.toMillis() : null);
  const sources = Array.isArray(data?.sources) ? (data.sources as Record<string, unknown>[]) : [];
  return JSON.stringify({
    tier: data?.tier ?? null,
    source: data?.source ?? null,
    expires_at: millis(data?.expires_at),
    sources: sources.map((one) => ({
      tier: one.tier ?? null,
      source: one.source ?? null,
      expires_at: millis(one.expires_at),
      owner_uid: one.owner_uid ?? null,
    })),
  });
}

/**
 * Recomputes the summary of every household with a source that expired in the
 * last [LOOKBACK_DAYS] days before [now]; returns how many summaries changed.
 */
export async function expireEntitlementPlans(db: Firestore, now: Date = new Date()): Promise<number> {
  const from = Timestamp.fromMillis(now.getTime() - LOOKBACK_DAYS * DAY_MILLIS);
  const at = Timestamp.fromDate(now);
  // Sources that ended, and sources that started, in the window.
  const [expired, started] = await Promise.all([
    db.collection(ENTITLEMENTS_COLLECTION).where('expires_at', '>', from).where('expires_at', '<=', at).get(),
    db.collection(ENTITLEMENTS_COLLECTION).where('starts_at', '>', from).where('starts_at', '<=', at).get(),
  ]);
  const households = new Set<string>();
  for (const doc of [...expired.docs, ...started.docs]) {
    const applied: unknown = doc.get('applied_hid');
    if (typeof applied === 'string' && applied.length > 0) households.add(applied);
  }

  let changed = 0;
  let failed = 0;
  for (const hid of households) {
    try {
      changed += await recomputeOne(db, hid, now);
    } catch {
      // One household's failure must not stop the others.
      failed++;
    }
  }
  if (failed > 0) {
    commandLog.write({
      severity: 'ERROR',
      message: 'command_failed',
      command: EXPIRE_ENTITLEMENTS,
      failed_count: failed,
    });
  }
  return changed;
}

/** Recomputes the summary of [hid] in its own transaction; 1 when it changed. */
async function recomputeOne(db: Firestore, hid: string, now: Date): Promise<number> {
  {
    return db.runTransaction(async (transaction) => {
      const writes = jobWrites(transaction);
      const household = await transaction.get(db.collection('households').doc(hid));
      const deletedAt: unknown = household.get('deleted_at');
      if (!household.exists || (deletedAt !== undefined && deletedAt !== null)) return 0;
      const reads = await readPlanReads(db, writes, hid);
      const stored = await transaction.get(planDocumentRef(db, hid));
      const data = planDocumentData(planFromReads(reads, now));
      if (comparable(stored.data()) === comparable(data)) return 0;
      writes.set(planDocumentRef(db, hid), data);
      return 1;
    });
  }
}

/** The scheduled function; exported from `src/index.ts`. */
export const expireEntitlements = onSchedule(
  {
    schedule: EXPIRE_ENTITLEMENTS_SCHEDULE,
    omit: omitsJob('expireEntitlements', process.env['GCLOUD_PROJECT']),
    timeZone: 'Asia/Ho_Chi_Minh',
    region: COMMAND_REGION,
    timeoutSeconds: 120,
    maxInstances: 1,
  },
  async () => {
    const app = getApps().find((candidate) => candidate.name === '[DEFAULT]') ?? initializeApp();
    const started = Date.now();
    const count = await expireEntitlementPlans(getFirestore(app));
    if (count > 0) {
      commandLog.write({
        severity: 'INFO',
        message: 'command_succeeded',
        command: EXPIRE_ENTITLEMENTS,
        recomputed_count: count,
        duration_ms: Date.now() - started,
      });
    }
  },
);
