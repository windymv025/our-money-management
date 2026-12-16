// The math of the admin stats (Story 18.4, spine AD-34): pure functions over
// plain data, with no clock and no I/O. Days are `YYYY-MM-DD` in Vietnam time
// (UTC+7, no daylight saving); the job `aggregateAdminStats` feeds them.

/** Vietnam is UTC+7 all year. */
const VIETNAM_OFFSET_MS = 7 * 60 * 60 * 1000;
const DAY_MS = 24 * 60 * 60 * 1000;

/** How many days the frequency buckets and the per-user counts look back. */
export const ACTIVITY_WINDOW_DAYS = 30;

/** The platforms a usage marker carries. */
export const PLATFORMS = ['android', 'web', 'ios'] as const;
export type Platform = (typeof PLATFORMS)[number];

/** The four buckets of a day count: 1, 2-7, 8-20 and 21 or more. Zero is in none. */
export const BUCKET_KEYS = ['d1', 'd2_7', 'd8_20', 'd21_plus'] as const;
export type BucketKey = (typeof BUCKET_KEYS)[number];
export type Buckets = Record<BucketKey, number>;

function pad(value: number): string {
  return value < 10 ? `0${value}` : `${value}`;
}

/** The Vietnam calendar day of [instant], `YYYY-MM-DD`. */
export function vietnamDay(instant: Date): string {
  const shifted = new Date(instant.getTime() + VIETNAM_OFFSET_MS);
  return `${shifted.getUTCFullYear()}-${pad(shifted.getUTCMonth() + 1)}-${pad(shifted.getUTCDate())}`;
}

/** Midnight UTC of the calendar day [day], as a number. */
function dayNumber(day: string): number {
  const [year, month, date] = day.split('-').map(Number);
  return Date.UTC(year ?? 1970, (month ?? 1) - 1, date ?? 1);
}

/** The day [delta] days after [day] (before when negative). */
export function addDays(day: string, delta: number): string {
  const moved = new Date(dayNumber(day) + delta * DAY_MS);
  return `${moved.getUTCFullYear()}-${pad(moved.getUTCMonth() + 1)}-${pad(moved.getUTCDate())}`;
}

/** Whole days from [from] to [to]; negative when [to] is earlier. */
export function daysBetween(from: string, to: string): number {
  return Math.round((dayNumber(to) - dayNumber(from)) / DAY_MS);
}

/** The month `YYYY-MM` of [day]. */
export function monthOf(day: string): string {
  return day.slice(0, 7);
}

/** The months a window of [length] days ending on [day] touches, oldest first. */
export function monthsOfWindow(day: string, length: number = ACTIVITY_WINDOW_DAYS): string[] {
  const first = monthOf(addDays(day, -(length - 1)));
  const last = monthOf(day);
  return first === last ? [last] : [first, last];
}

/** The bucket of [count] days, or `null` for zero (or less). */
export function bucketOf(count: number): BucketKey | null {
  if (count <= 0) return null;
  if (count === 1) return 'd1';
  if (count <= 7) return 'd2_7';
  if (count <= 20) return 'd8_20';
  return 'd21_plus';
}

export function emptyBuckets(): Buckets {
  return { d1: 0, d2_7: 0, d8_20: 0, d21_plus: 0 };
}

/** `dau / mau`, rounded to four places; 0 when nobody is active. */
export function stickiness(dau: number, mau: number): number {
  if (mau <= 0) return 0;
  return Math.round((dau / mau) * 10000) / 10000;
}

/** One monthly `activity/{YYYY-MM}` document, as read. */
export interface ActivityMonth {
  readonly days: readonly number[];
  readonly recordedDays: readonly number[];
  readonly platforms: readonly string[];
}

/** One user with the activity documents of the months the window touches. */
export interface UserActivity {
  readonly uid: string;
  readonly lastActiveOn: string | null;
  /** By month, `YYYY-MM`. */
  readonly months: Readonly<Record<string, ActivityMonth | undefined>>;
}

/** What the window says about one user. */
export interface UserWindowStats {
  readonly uid: string;
  readonly activeDays: number;
  readonly recordedDays: number;
  readonly platforms: readonly Platform[];
  readonly lastActiveOn: string | null;
  /** Whether the user recorded something on the day the window ends. */
  readonly recordedOnDay: boolean;
}

function isDayOfMonth(value: unknown): value is number {
  return typeof value === 'number' && Number.isInteger(value) && value >= 1 && value <= 31;
}

/** The days of [window] (full `YYYY-MM-DD`) that [numbers] of [month] name. */
function daysInWindow(month: string, numbers: readonly unknown[], window: ReadonlySet<string>): Set<string> {
  const found = new Set<string>();
  for (const number of numbers) {
    if (!isDayOfMonth(number)) continue;
    const day = `${month}-${pad(number)}`;
    if (window.has(day)) found.add(day);
  }
  return found;
}

/** The days of the window of [length] days ending on [day], as a set. */
export function windowDaysOf(day: string, length: number = ACTIVITY_WINDOW_DAYS): Set<string> {
  const days = new Set<string>();
  for (let offset = 0; offset < length; offset++) days.add(addDays(day, -offset));
  return days;
}

/** The counts of one [user] over the window of [windowLength] days ending on [day]. */
export function userWindowStats(
  user: UserActivity,
  day: string,
  windowLength: number = ACTIVITY_WINDOW_DAYS,
): UserWindowStats {
  const window = windowDaysOf(day, windowLength);
  const active = new Set<string>();
  const recorded = new Set<string>();
  const platforms = new Set<Platform>();
  for (const [month, activity] of Object.entries(user.months)) {
    if (activity === undefined) continue;
    const activeHere = daysInWindow(month, activity.days, window);
    for (const found of activeHere) active.add(found);
    for (const found of daysInWindow(month, activity.recordedDays, window)) recorded.add(found);
    if (activeHere.size > 0) {
      for (const platform of activity.platforms) {
        if ((PLATFORMS as readonly string[]).includes(platform)) platforms.add(platform as Platform);
      }
    }
  }
  return {
    uid: user.uid,
    activeDays: active.size,
    recordedDays: recorded.size,
    platforms: PLATFORMS.filter((platform) => platforms.has(platform)),
    lastActiveOn: user.lastActiveOn,
    recordedOnDay: recorded.has(day),
  };
}

/** The distributions of one night. */
export interface ActivitySummary {
  readonly recordersDau: number;
  readonly frequencyBuckets: Buckets;
  readonly recordingBuckets: Buckets;
  readonly platforms: Record<Platform, number>;
  /** The users who were active in the window, with their counts. */
  readonly activeUsers: readonly UserWindowStats[];
}

/**
 * The distributions over [users] for the window ending on [day]: a user with
 * no active day in the window is left out of everything, so an inactive user
 * is in no bucket.
 */
export function summarizeActivity(
  users: readonly UserActivity[],
  day: string,
  windowLength: number = ACTIVITY_WINDOW_DAYS,
): ActivitySummary {
  const frequencyBuckets = emptyBuckets();
  const recordingBuckets = emptyBuckets();
  const platforms: Record<Platform, number> = { android: 0, web: 0, ios: 0 };
  const activeUsers: UserWindowStats[] = [];
  let recordersDau = 0;
  for (const user of users) {
    const stats = userWindowStats(user, day, windowLength);
    if (stats.activeDays === 0 && stats.recordedDays === 0) continue;
    activeUsers.push(stats);
    const frequency = bucketOf(stats.activeDays);
    if (frequency !== null) frequencyBuckets[frequency]++;
    const recording = bucketOf(stats.recordedDays);
    if (recording !== null) recordingBuckets[recording]++;
    if (stats.recordedOnDay) recordersDau++;
    for (const platform of stats.platforms) platforms[platform]++;
  }
  return { recordersDau, frequencyBuckets, recordingBuckets, platforms, activeUsers };
}

/** One entitlement source, as the stats read it. */
export interface SourceRow {
  readonly source: string;
  readonly applied: boolean;
  readonly startsAt: Date | null;
  readonly expiresAt: Date | null;
  readonly revokedAt: Date | null;
}

export type PremiumBySource = Record<'store' | 'grant' | 'promo', number>;

/**
 * How many sources in force at [now] each kind has: not revoked, started, not
 * expired and applied to a household (a source nobody applied gives no Plan).
 */
export function premiumBySource(rows: readonly SourceRow[], now: Date): PremiumBySource {
  const counts: PremiumBySource = { store: 0, grant: 0, promo: 0 };
  for (const row of rows) {
    if (!row.applied || row.revokedAt !== null) continue;
    if (row.startsAt !== null && row.startsAt.getTime() > now.getTime()) continue;
    if (row.expiresAt !== null && row.expiresAt.getTime() <= now.getTime()) continue;
    if (row.source === 'store' || row.source === 'grant' || row.source === 'promo') counts[row.source]++;
  }
  return counts;
}

/** The first month (`YYYY-MM`) whose `activity` document is kept: [months] before [day]'s month. */
export function oldestKeptMonth(day: string, months: number): string {
  const year = Number(day.slice(0, 4));
  const month = Number(day.slice(5, 7)) - 1 - months;
  const shifted = new Date(Date.UTC(year, month, 1));
  return `${shifted.getUTCFullYear()}-${pad(shifted.getUTCMonth() + 1)}`;
}
