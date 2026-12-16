// Pure helpers of the user admin Commands (Story 18.5, AD-34): checking a
// request, turning a grant duration into an expiry and matching an email
// prefix. No I/O, no clock of their own.
import { HttpsError } from 'firebase-functions/https';

import { ADMIN_REASON_MAX_LENGTH } from '../command/audit_log.ts';
import {
  hasExactKeys,
  isMemberUid,
  isOneOf,
  isPlainObject,
  runeLength,
  UUID_V7,
} from '../commands/request_checks.ts';

/** The shortest email query `adminSearchUsers` accepts. */
export const MIN_SEARCH_LENGTH = 3;

/** The most users `adminSearchUsers` returns. */
export const MAX_SEARCH_RESULTS = 20;

/** The durations `adminGrantPlan` accepts. */
export const GRANT_DURATIONS = ['month_1', 'month_3', 'month_12', 'lifetime'] as const;

/** One grant duration. */
export type GrantDuration = (typeof GRANT_DURATIONS)[number];

/** The most audit rows `adminGetUser` returns. */
export const MAX_AUDIT_ROWS = 20;

/** An `invalid-argument` error with a fixed message (request data never goes back). */
export function invalidUserRequest(): HttpsError {
  return new HttpsError('invalid-argument', 'Invalid admin request.');
}

/** Whether [reason] is a usable reason: 1 to 200 characters, not only spaces. */
export function isValidReason(reason: unknown): reason is string {
  return typeof reason === 'string' && reason.trim().length > 0 && runeLength(reason) <= ADMIN_REASON_MAX_LENGTH;
}

/** Checks that [data] is an object with exactly [keys]; throws `invalid-argument` otherwise. */
export function exactObject(data: unknown, keys: readonly string[]): Record<string, unknown> {
  if (!isPlainObject(data) || !hasExactKeys(data, keys)) throw invalidUserRequest();
  return data;
}

/** The reason of a request, trimmed; throws `invalid-argument` when it is not usable. */
export function reasonOf(value: unknown): string {
  if (!isValidReason(value)) throw invalidUserRequest();
  return value.trim();
}

/** A uid of a request; throws `invalid-argument` when it cannot name a user. */
export function uidOf(value: unknown): string {
  if (!isMemberUid(value)) throw invalidUserRequest();
  return value;
}

/** A checked `adminSearchUsers` request: the lowercase, trimmed query. */
export function parseSearchRequest(data: unknown): { readonly query: string } {
  const { query } = exactObject(data, ['query']);
  if (typeof query !== 'string') throw invalidUserRequest();
  const normalized = query.trim().toLowerCase();
  if (normalized.length < MIN_SEARCH_LENGTH || normalized.length > 254) throw invalidUserRequest();
  return { query: normalized };
}

/** A checked `adminGetUser` request. */
export function parseGetUserRequest(data: unknown): { readonly uid: string } {
  return { uid: uidOf(exactObject(data, ['uid']).uid) };
}

/** A checked `adminGrantPlan` request. */
export interface GrantPlanRequest {
  readonly uid: string;
  readonly duration: GrantDuration;
  readonly reason: string;
}

/** Checks an `adminGrantPlan` request: `{uid, tier: 'premium', duration, reason}`. */
export function parseGrantPlanRequest(data: unknown): GrantPlanRequest {
  const fields = exactObject(data, ['uid', 'tier', 'duration', 'reason']);
  if (fields.tier !== 'premium' || !isOneOf(GRANT_DURATIONS, fields.duration)) throw invalidUserRequest();
  return { uid: uidOf(fields.uid), duration: fields.duration, reason: reasonOf(fields.reason) };
}

/** Checks an `adminRevokeEntitlement` request. */
export function parseRevokeRequest(data: unknown): { readonly entitlementId: string; readonly reason: string } {
  const fields = exactObject(data, ['entitlement_id', 'reason']);
  const id = fields.entitlement_id;
  if (typeof id !== 'string' || !UUID_V7.test(id)) throw invalidUserRequest();
  return { entitlementId: id, reason: reasonOf(fields.reason) };
}

/** Checks a request that sets a flag on a user: `{uid, flag, reason}`. */
export function parseFlagRequest(
  data: unknown,
  flag: 'disabled' | 'blocked',
): { readonly uid: string; readonly value: boolean; readonly reason: string } {
  const fields = exactObject(data, ['uid', flag, 'reason']);
  const value = fields[flag];
  if (typeof value !== 'boolean') throw invalidUserRequest();
  return { uid: uidOf(fields.uid), value, reason: reasonOf(fields.reason) };
}

/** [date] plus [months] calendar months in UTC, the day clamped to the month's length. */
export function addMonths(date: Date, months: number): Date {
  const result = new Date(date.getTime());
  const day = result.getUTCDate();
  result.setUTCDate(1);
  result.setUTCMonth(result.getUTCMonth() + months);
  const last = new Date(Date.UTC(result.getUTCFullYear(), result.getUTCMonth() + 1, 0)).getUTCDate();
  result.setUTCDate(Math.min(day, last));
  return result;
}

/** The `expires_at` of a grant that starts at [now]; `null` for lifetime. */
export function grantExpiry(duration: GrantDuration, now: Date): Date | null {
  switch (duration) {
    case 'month_1':
      return addMonths(now, 1);
    case 'month_3':
      return addMonths(now, 3);
    case 'month_12':
      return addMonths(now, 12);
    case 'lifetime':
      return null;
  }
}

/** Whether [email] (any case) is [query] or starts with it; [query] is lowercase. */
export function emailMatches(email: string | undefined, query: string): boolean {
  return email !== undefined && email.toLowerCase().startsWith(query);
}

/** The first 8 characters of a household ID: enough to tell two apart, no name. */
export function shortId(id: string): string {
  return id.slice(0, 8);
}
