// Pure helpers of the promo codes (Story 18.6, AD-33): making, normalizing
// and hashing a code, checking the requests, the redeem deadline and the
// rate limits. No I/O and no clock of their own. A raw code is never stored
// or logged: only its HMAC-SHA256 is (`promo_codes/{code_hmac}`).
import { createHmac, randomBytes } from 'node:crypto';

import { addDays, daysBetween } from '../admin/stats.ts';
import { exactObject, invalidUserRequest, reasonOf } from '../admin/users.ts';
import { UUID_V7 } from '../commands/request_checks.ts';

export const PROMO_BATCHES_COLLECTION = 'promo_batches';
export const PROMO_CODES_COLLECTION = 'promo_codes';
export const PROMO_REDEMPTIONS_COLLECTION = 'promo_redemptions';
export const PROMO_ATTEMPTS_COLLECTION = 'promo_attempts';

/** Crockford base32: no `I`, `L`, `O` or `U`. */
export const CODE_ALPHABET = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

/** Characters after the prefix: 12 of 5 bits each, 60 bits. */
export const CODE_BODY_LENGTH = 12;

/** The most codes one batch holds. */
export const MAX_BATCH_CODES = 10_000;

/** The most redemptions one code allows. */
export const MAX_CODE_USES = 1000;

/** The Premium durations of a batch, in months. */
export const BATCH_DURATIONS = { month_1: 1, month_3: 3, month_12: 12 } as const;

/** One batch duration. */
export type BatchDuration = keyof typeof BATCH_DURATIONS;

/** Redeem limits: attempts per hour per uid, and per day per device hash. */
export const MAX_ATTEMPTS_PER_HOUR = 5;
export const MAX_ATTEMPTS_PER_DAY_PER_DEVICE = 10;

const HOUR_MS = 3_600_000;
const DAY_MS = 86_400_000;
const VIETNAM_OFFSET_MS = 7 * HOUR_MS;

const PREFIX = /^[A-Z]{2,8}$/;
const WELL_FORMED = /^[A-Z]{2,8}[0-9A-HJKMNP-TV-Z]{12}$/;
const DAY_FORMAT = /^\d{4}-\d{2}-\d{2}$/;

/** Random bytes source, injectable for tests. */
export type RandomBytes = (size: number) => Uint8Array;

/** A new code `PREFIX-XXXX-XXXX-XXXX`; each character is a random byte `& 31`. */
export function generateCode(prefix: string, random: RandomBytes = randomBytes): string {
  const bytes = random(CODE_BODY_LENGTH);
  let body = '';
  for (let i = 0; i < CODE_BODY_LENGTH; i += 1) {
    body += CODE_ALPHABET.charAt((bytes[i] ?? 0) & 31);
  }
  return `${prefix}-${body.slice(0, 4)}-${body.slice(4, 8)}-${body.slice(8, 12)}`;
}

/** Uppercase, without spaces and dashes. */
export function normalizeCode(input: string): string {
  return input.toUpperCase().replace(/[\s-]/g, '');
}

/** Whether [normalized] has the shape of a code (prefix, then 12 base32 characters). */
export function isWellFormedCode(normalized: string): boolean {
  return WELL_FORMED.test(normalized);
}

/** The HMAC-SHA256 (hex, 64 characters) of a normalized code; the ID of its document. */
export function hmacCode(pepper: string, normalized: string): string {
  return createHmac('sha256', pepper).update(normalized).digest('hex');
}

/** The hash of a device ID, computed on the server: HMAC of `device:` + ID. */
export function deviceHashOf(pepper: string, deviceId: string): string {
  return createHmac('sha256', pepper).update(`device:${deviceId}`).digest('hex');
}

/** Whether [value] is a real calendar day `YYYY-MM-DD`. */
export function isRealDay(value: unknown): value is string {
  return typeof value === 'string' && DAY_FORMAT.test(value) && addDays(value, 0) === value;
}

/** The first instant after the Vietnam day [day]: the code can be redeemed before it. */
export function redeemByDeadline(day: string): Date {
  const [year, month, date] = day.split('-').map(Number);
  return new Date(Date.UTC(year ?? 1970, (month ?? 1) - 1, date ?? 1) + DAY_MS - VIETNAM_OFFSET_MS);
}

/** Whether a code with the last redeem day [day] can no longer be redeemed at [now]. */
export function isRedeemExpired(day: string, now: Date): boolean {
  return now.getTime() >= redeemByDeadline(day).getTime();
}

/** Whether the Vietnam day [day] is before the Vietnam day of [now]. */
export function isPastDay(day: string, now: Date): boolean {
  const today = new Date(now.getTime() + VIETNAM_OFFSET_MS).toISOString().slice(0, 10);
  return daysBetween(today, day) < 0;
}

/** A checked `adminCreatePromoBatch` request. */
export interface CreateBatchRequest {
  readonly prefix: string;
  readonly count: number;
  readonly duration: BatchDuration;
  readonly redeemBy: string;
  readonly maxUses: number;
  readonly reason: string;
}

function intInRange(value: unknown, min: number, max: number): number {
  if (typeof value !== 'number' || !Number.isInteger(value) || value < min || value > max) {
    throw invalidUserRequest();
  }
  return value;
}

/**
 * Checks `{prefix, count, duration, redeem_by, max_uses, reason}`. A day in
 * the past needs a clock, so it is the handler's check.
 */
export function parseCreateBatchRequest(data: unknown): CreateBatchRequest {
  const fields = exactObject(data, ['prefix', 'count', 'duration', 'redeem_by', 'max_uses', 'reason']);
  const { prefix, duration, redeem_by: redeemBy } = fields;
  if (typeof prefix !== 'string' || !PREFIX.test(prefix)) throw invalidUserRequest();
  if (typeof duration !== 'string' || !Object.hasOwn(BATCH_DURATIONS, duration)) throw invalidUserRequest();
  if (!isRealDay(redeemBy)) throw invalidUserRequest();
  return {
    prefix,
    count: intInRange(fields.count, 1, MAX_BATCH_CODES),
    duration: duration as BatchDuration,
    redeemBy,
    maxUses: intInRange(fields.max_uses, 1, MAX_CODE_USES),
    reason: reasonOf(fields.reason),
  };
}

/** A checked `redeemCode` request. */
export interface RedeemRequest {
  readonly code: string;
  readonly deviceId: string;
  readonly householdId: string | null;
}

/** Checks `{code, device_id, household_id}`. */
export function parseRedeemRequest(data: unknown): RedeemRequest {
  const fields = exactObject(data, ['code', 'device_id', 'household_id']);
  const { code, device_id: deviceId, household_id: householdId } = fields;
  if (typeof code !== 'string' || code.length > 64) throw invalidUserRequest();
  if (typeof deviceId !== 'string' || !UUID_V7.test(deviceId)) throw invalidUserRequest();
  if (householdId !== null && (typeof householdId !== 'string' || !UUID_V7.test(householdId))) {
    throw invalidUserRequest();
  }
  return { code, deviceId, householdId };
}

/** A checked `adminListPromoBatches` request: one batch or none. */
export function parseListBatchesRequest(data: unknown): { readonly batchId: string | null } {
  const { batch_id: batchId } = exactObject(data, ['batch_id']);
  if (batchId === null) return { batchId: null };
  if (typeof batchId !== 'string' || !UUID_V7.test(batchId)) throw invalidUserRequest();
  return { batchId };
}

/** A checked `adminSetPromoDisabled` request: exactly one of batch and code. */
export interface SetPromoDisabledRequest {
  readonly batchId: string | null;
  readonly code: string | null;
  readonly reason: string;
}

/** Checks `{batch_id, code, reason}` with exactly one of `batch_id` and `code` set. */
export function parseSetPromoDisabledRequest(data: unknown): SetPromoDisabledRequest {
  const fields = exactObject(data, ['batch_id', 'code', 'reason']);
  const { batch_id: batchId, code } = fields;
  if ((batchId === null) === (code === null)) throw invalidUserRequest();
  if (batchId !== null && (typeof batchId !== 'string' || !UUID_V7.test(batchId))) throw invalidUserRequest();
  if (code !== null && (typeof code !== 'string' || code.length > 64)) throw invalidUserRequest();
  return {
    batchId,
    code,
    reason: reasonOf(fields.reason),
  };
}

/** Earlier attempts that count toward the limits. */
export interface AttemptTimes {
  /** Times of this uid's attempts in the last hour. */
  readonly uidTimes: readonly Date[];
  /** Times of this device's attempts in the last day. */
  readonly deviceTimes: readonly Date[];
}

/** Whether a new attempt at [now] is over a limit: 5 an hour per uid, 10 a day per device. */
export function rateLimitDecision(attempts: AttemptTimes, now: Date): boolean {
  const inWindow = (times: readonly Date[], windowMs: number): number =>
    times.filter((time) => now.getTime() - time.getTime() < windowMs).length;
  return (
    inWindow(attempts.uidTimes, HOUR_MS) >= MAX_ATTEMPTS_PER_HOUR ||
    inWindow(attempts.deviceTimes, DAY_MS) >= MAX_ATTEMPTS_PER_DAY_PER_DEVICE
  );
}
