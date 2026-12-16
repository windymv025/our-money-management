// `adminGetStats` (Story 18.4, AD-34): the admin console's one read of the
// nightly stats. It returns the `admin_stats_daily` documents from `from` to
// `to` (`YYYY-MM-DD`), at most [MAX_STATS_DAYS] of them: a longer range is cut
// to the last [MAX_STATS_DAYS] days. It reads nothing else, needs no recent
// sign-in (it changes nothing) and writes only its audit row.
import { FieldPath, type DocumentData } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/https';

import { addDays, daysBetween } from '../admin/stats.ts';
import { defineCommand } from '../command/define_command.ts';
import { ADMIN_STATS_COLLECTION } from './aggregate_admin_stats.ts';
import { hasExactKeys, isPlainObject } from './request_checks.ts';

/** The longest range one call returns. */
export const MAX_STATS_DAYS = 90;

const DAY_FORMAT = /^\d{4}-\d{2}-\d{2}$/;

/** A checked `adminGetStats` request. */
export interface AdminGetStatsRequest {
  readonly from: string;
  readonly to: string;
}

/** What `adminGetStats` returns: [days] oldest first, without server fields. */
export interface AdminGetStatsResponse {
  readonly from: string;
  readonly to: string;
  readonly days: readonly DocumentData[];
}

function invalid(): HttpsError {
  return new HttpsError('invalid-argument', 'Invalid stats request.');
}

function isRealDay(value: unknown): value is string {
  if (typeof value !== 'string' || !DAY_FORMAT.test(value)) return false;
  return addDays(value, 0) === value;
}

/**
 * Checks an `adminGetStats` request: exactly `{from, to}`, both real days with
 * `from` not after `to`. A range of more than [MAX_STATS_DAYS] days is cut to
 * the last [MAX_STATS_DAYS] days (`from` moves forward).
 */
export function parseAdminGetStatsRequest(data: unknown): AdminGetStatsRequest {
  if (!isPlainObject(data) || !hasExactKeys(data, ['from', 'to'])) throw invalid();
  const { from, to } = data;
  if (!isRealDay(from) || !isRealDay(to) || from > to) throw invalid();
  const length = daysBetween(from, to) + 1;
  return { from: length > MAX_STATS_DAYS ? addDays(to, -(MAX_STATS_DAYS - 1)) : from, to };
}

export const adminGetStats = defineCommand<AdminGetStatsRequest, AdminGetStatsResponse>({
  name: 'adminGetStats',
  requireAdmin: true,
  parse: parseAdminGetStatsRequest,
  async handler({ data, db, writes, setAdminAudit }) {
    setAdminAudit({ target: ADMIN_STATS_COLLECTION, reason: `${data.from}..${data.to}` });
    const snapshot = await writes.query(
      db
        .collection(ADMIN_STATS_COLLECTION)
        .where(FieldPath.documentId(), '>=', data.from)
        .where(FieldPath.documentId(), '<=', data.to)
        .orderBy(FieldPath.documentId()),
    );
    const days = snapshot.docs.map((doc) => {
      const fields: DocumentData = { ...doc.data(), day: doc.id };
      delete fields.server_updated_at;
      return fields;
    });
    return { from: data.from, to: data.to, days };
  },
});
