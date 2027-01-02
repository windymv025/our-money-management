// `expireProposals` (Story 14.3, FR-60, AD-26): the scheduled job that sets
// `expired` on the AI proposals nobody confirmed or dismissed within their
// seven days. It reads the `proposals` collection group for `pending` rows
// past `expires_at` (a composite index in firestore.indexes.json) and
// writes only `status` and `resolved_at`. A run that expired something
// writes one structured log entry with the count; no amounts, notes or names.
//
// The same hourly run then continues the `moveAccountToPrivate` moves that
// were cut short.
import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp, type Firestore } from 'firebase-admin/firestore';
import { onSchedule } from 'firebase-functions/v2/scheduler';

import { COMMAND_REGION } from '../command/define_command.ts';
import { commandLog } from '../command/logger.ts';
import { omitsJob } from '../command/scheduled_jobs.ts';
import { resumeAccountMoves } from './move_account_to_private.ts';

/** How often the job runs (App Engine cron syntax). */
export const EXPIRE_PROPOSALS_SCHEDULE = 'every 60 minutes';

/** Name used in the log. */
export const EXPIRE_PROPOSALS = 'expireProposals';

/** Proposals read per round, and expired in parallel. */
const ROUND_SIZE = 200;
const PARALLEL = 20;

/**
 * Sets `expired` on every pending proposal due at [now]; returns how many.
 * Each one is checked again inside its own transaction, so a proposal the
 * member resolved after the query is left as they set it.
 */
export async function expireDueProposals(db: Firestore, now: Date = new Date()): Promise<number> {
  const at = Timestamp.fromDate(now);
  let expired = 0;
  for (;;) {
    const due = await db
      .collectionGroup('proposals')
      .where('status', '==', 'pending')
      .where('expires_at', '<=', at)
      .limit(ROUND_SIZE)
      .get();
    if (due.empty) return expired;
    for (let from = 0; from < due.docs.length; from += PARALLEL) {
      const done = await Promise.all(
        due.docs.slice(from, from + PARALLEL).map((doc) =>
          db.runTransaction(async (transaction) => {
            const current = await transaction.get(doc.ref);
            if (!current.exists || current.get('status') !== 'pending') return 0;
            transaction.update(doc.ref, { status: 'expired', resolved_at: at });
            return 1;
          }),
        ),
      );
      expired += done.reduce<number>((sum, count) => sum + count, 0);
    }
  }
}

/** The scheduled function; exported from `src/index.ts`. */
export const expireProposals = onSchedule(
  {
    schedule: EXPIRE_PROPOSALS_SCHEDULE,
    omit: omitsJob(process.env['GCLOUD_PROJECT']),
    timeZone: 'Asia/Ho_Chi_Minh',
    region: COMMAND_REGION,
    timeoutSeconds: 540,
    maxInstances: 1,
  },
  async () => {
    const app = getApps().find((candidate) => candidate.name === '[DEFAULT]') ?? initializeApp();
    const started = Date.now();
    const count = await expireDueProposals(getFirestore(app));
    if (count > 0) {
      commandLog.write({
        severity: 'INFO',
        message: 'command_succeeded',
        command: EXPIRE_PROPOSALS,
        expired_count: count,
        duration_ms: Date.now() - started,
      });
    }
    await resumeAccountMoves(getFirestore(app));
  },
);
