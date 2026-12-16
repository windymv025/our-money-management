// Fraud flag rules (Story 18.7, FR-71, AD-34): pure functions that decide, from
// counts and times the caller already read, whether a flag is due. No I/O and
// no clock of their own: [now] is passed in. A flag never revokes, locks or
// blocks anything; the admin decides (S60). Thresholds are [ASSUMPTION].
import { UUID_V7 } from '../commands/request_checks.ts';
import { exactObject, invalidUserRequest, reasonOf } from './users.ts';

/** The kinds of fraud flag. */
export const FRAUD_KINDS = [
  'shared_device',
  'redeem_burst',
  'app_check_failures',
  'refund_after_use',
  'plan_mismatch',
] as const;

/** One kind of fraud flag. */
export type FraudKind = (typeof FRAUD_KINDS)[number];

/** Accounts redeeming from one device that raise `shared_device`. */
export const SHARED_DEVICE_ACCOUNTS = 3;

/** The window of `shared_device`, in days. */
export const SHARED_DEVICE_DAYS = 30;

/** Redeems by one uid that raise `redeem_burst`. */
export const REDEEM_BURST_COUNT = 5;

/** The window of `redeem_burst`, in minutes. */
export const REDEEM_BURST_MINUTES = 10;

/** App Check failures that raise `app_check_failures`. */
export const APP_CHECK_FAILURES = 3;

/** The window of `app_check_failures`, in hours. */
export const APP_CHECK_HOURS = 24;

/** The statuses a flag is resolved to. */
export const RESOLVE_STATUSES = ['dismissed', 'resolved'] as const;

/** A status an admin resolves a flag to. */
export type ResolveStatus = (typeof RESOLVE_STATUSES)[number];

/** What a rule decides: a flag to create. `evidence` holds counts and IDs only. */
export interface FraudFlagDraft {
  readonly kind: FraudKind;
  readonly uid: string;
  readonly evidence: Readonly<Record<string, number | string>>;
}

const MINUTE_MS = 60_000;
const HOUR_MS = 3_600_000;
const DAY_MS = 86_400_000;

function within(times: readonly Date[], windowMs: number, now: Date): number {
  return times.filter((time) => now.getTime() - time.getTime() <= windowMs).length;
}

/**
 * `shared_device`: [redemptions] are the redeems from [deviceHash] (the one
 * just made included); [SHARED_DEVICE_ACCOUNTS] distinct accounts within
 * [SHARED_DEVICE_DAYS] days (the boundary day counts) raise it for [uid].
 */
export function sharedDeviceFlag(
  uid: string,
  deviceHash: string,
  redemptions: readonly { readonly uid: string; readonly at: Date }[],
  now: Date,
): FraudFlagDraft | undefined {
  const accounts = new Set(
    redemptions.filter((r) => now.getTime() - r.at.getTime() <= SHARED_DEVICE_DAYS * DAY_MS).map((r) => r.uid),
  );
  if (accounts.size < SHARED_DEVICE_ACCOUNTS) return undefined;
  return {
    kind: 'shared_device',
    uid,
    evidence: { account_count: accounts.size, window_days: SHARED_DEVICE_DAYS, device_hash: deviceHash },
  };
}

/** `redeem_burst`: [times] are the redeem attempts of [uid], the current one included. */
export function redeemBurstFlag(uid: string, times: readonly Date[], now: Date): FraudFlagDraft | undefined {
  const count = within(times, REDEEM_BURST_MINUTES * MINUTE_MS, now);
  if (count < REDEEM_BURST_COUNT) return undefined;
  return { kind: 'redeem_burst', uid, evidence: { count, window_minutes: REDEEM_BURST_MINUTES } };
}

/** `app_check_failures`: [times] are the App Check failures of [uid], the current one included. */
export function appCheckFailuresFlag(uid: string, times: readonly Date[], now: Date): FraudFlagDraft | undefined {
  const count = within(times, APP_CHECK_HOURS * HOUR_MS, now);
  if (count < APP_CHECK_FAILURES) return undefined;
  return { kind: 'app_check_failures', uid, evidence: { count, window_hours: APP_CHECK_HOURS } };
}

/** `plan_mismatch`: a Command got the Plan [declared] by the client, not the server's [actual]. */
export function planMismatchFlag(uid: string, declared: string, actual: string): FraudFlagDraft | undefined {
  if (declared === actual) return undefined;
  return { kind: 'plan_mismatch', uid, evidence: { declared_tier: declared, server_tier: actual } };
}

/** The [drafts] that have no open flag of the same kind (for the same uid) in [openKinds]. */
export function newFlags(drafts: readonly (FraudFlagDraft | undefined)[], openKinds: ReadonlySet<string>): FraudFlagDraft[] {
  const seen = new Set(openKinds);
  const result: FraudFlagDraft[] = [];
  for (const draft of drafts) {
    if (draft === undefined || seen.has(draft.kind)) continue;
    seen.add(draft.kind);
    result.push(draft);
  }
  return result;
}

/** A checked `adminResolveFraudFlag` request. */
export interface ResolveFlagRequest {
  readonly id: string;
  readonly status: ResolveStatus;
  readonly note: string;
}

/** Checks an `adminResolveFraudFlag` request: `{id, status, note}`. */
export function parseResolveRequest(data: unknown): ResolveFlagRequest {
  const fields = exactObject(data, ['id', 'status', 'note']);
  const { id, status } = fields;
  if (typeof id !== 'string' || !UUID_V7.test(id)) throw invalidUserRequest();
  if (status !== 'dismissed' && status !== 'resolved') throw invalidUserRequest();
  return { id, status, note: reasonOf(fields.note) };
}

/** Checks that an `adminListFraudFlags` request carries no data. */
export function parseListRequest(data: unknown): null {
  if (data === null || data === undefined) return null;
  exactObject(data, []);
  return null;
}
