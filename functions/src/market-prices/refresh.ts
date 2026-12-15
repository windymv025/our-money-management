// One run of `refreshMarketPrices` (Story 16.3, FR-68, AD-31): fetch every
// source, check what it says and write `market_prices/latest`.
//
// - A source that fails (HTTP error, timeout, other format) keeps its last
//   good prices with their old `fetched_at`, and `consecutive_failures` goes
//   up; the other sources are not touched.
// - A price that is not positive, or whose `sell` is below its `buy`, is
//   dropped.
// - A price that moved more than 15% (gold) or 5% (exchange rate) from the
//   one already in the snapshot is held back in `market_prices/pending` and
//   taken only when the next run reports the same price.
// - The run never reads household data and writes no `audit_log` row.
import { Timestamp, type Firestore } from 'firebase-admin/firestore';

import { commandLog, type SourceLogResult } from '../command/logger.ts';
import { toDecimalString } from './decimal.ts';
import { SOURCES, type PriceSource, type Quote } from './sources.ts';

export const MARKET_PRICES_COLLECTION = 'market_prices';
export const LATEST_DOC = 'latest';
export const PENDING_DOC = 'pending';

/** Version of the shape of `market_prices/latest`. */
export const SCHEMA_VERSION = 1;

/** Largest move of a gold price accepted in one run. */
export const GOLD_MAX_JUMP = 0.15;

/** Largest move of an exchange rate accepted in one run. */
export const FX_MAX_JUMP = 0.05;

/** Seconds before a source that does not answer is given up. */
export const FETCH_TIMEOUT_MS = 10_000;

/** How long a held price waits for its second report: the night gap (22:00 to 07:00) and a margin. */
export const PENDING_MAX_AGE_MS = 12 * 60 * 60 * 1000;

/** A source that failed this many runs in a row makes the run log an ERROR (the Cloud Monitoring alert). */
export const ALERT_FAILURES = 6;

/** The same User-Agent for every source; it carries nothing about a user. */
export const USER_AGENT = 'OurMoneyPriceBot/1.0';

/** Name used in the log. */
export const REFRESH_MARKET_PRICES = 'refreshMarketPrices';

type Fetch = typeof fetch;
type Entry = Record<string, unknown>;

/** What one run did. */
export interface RefreshRun {
  /** True when `config/app.market_prices_enabled` is false: nothing was read or written. */
  readonly disabled: boolean;
  readonly sources: readonly SourceLogResult[];
}

/** Fetches the text of [source]; throws on an HTTP error or when it takes too long. */
async function fetchText(source: PriceSource, fetchFn: Fetch): Promise<string> {
  const response = await fetchFn(source.url, {
    method: source.method,
    headers: {
      'User-Agent': USER_AGENT,
      ...(source.body === undefined ? {} : { 'Content-Type': 'application/x-www-form-urlencoded' }),
    },
    ...(source.body === undefined ? {} : { body: source.body }),
    signal: AbortSignal.timeout(FETCH_TIMEOUT_MS),
  });
  if (!response.ok) throw new HttpError(response.status);
  return response.text();
}

class NoUsablePriceError extends Error {
  constructor() {
    super('no usable price');
    this.name = 'NoUsablePriceError';
  }
}

class HttpError extends Error {
  readonly status: number;

  constructor(status: number) {
    super(`HTTP ${status}`);
    this.name = 'HttpError';
    this.status = status;
  }
}

/** The name of an error for the log: its class, never its message (AD-15). */
function errorType(error: unknown): string {
  return error instanceof Error ? error.name : 'unknown';
}

function entryOf(value: unknown): Entry {
  return typeof value === 'object' && value !== null ? (value as Entry) : {};
}

function numberOf(value: unknown): number | null {
  const parsed = typeof value === 'string' ? Number(value) : NaN;
  return Number.isFinite(parsed) && parsed > 0 ? parsed : null;
}

/** Whether [quote] is a usable price. */
export function isValid(quote: Quote): boolean {
  if (quote.kind === 'fx') return quote.vndPerUnit > 0;
  return quote.buy > 0 && quote.sell > 0 && quote.sell >= quote.buy;
}

/** The price compared with the one already known, as the text that is stored. */
function stored(quote: Quote): Entry {
  return quote.kind === 'fx'
    ? { vnd_per_unit: toDecimalString(quote.vndPerUnit) }
    : { buy: toDecimalString(quote.buy), sell: toDecimalString(quote.sell) };
}

/** A held price still waiting for its second report, or `undefined` when it is too old. */
function freshPending(entry: Entry | undefined, now: Date): Entry | undefined {
  const heldAt = entry?.['held_at'];
  return heldAt instanceof Timestamp && now.getTime() - heldAt.toMillis() <= PENDING_MAX_AGE_MS ? entry : undefined;
}

function sameStored(a: Entry, b: Entry): boolean {
  return a['vnd_per_unit'] === b['vnd_per_unit'] && a['buy'] === b['buy'] && a['sell'] === b['sell'];
}

/** The number a price is judged by: the buy-in price of gold, the rate of an exchange rate. */
function judged(quote: Quote): number {
  return quote.kind === 'fx' ? quote.vndPerUnit : quote.buy;
}

function judgedOf(kind: Quote['kind'], entry: Entry): number | null {
  return numberOf(kind === 'fx' ? entry['vnd_per_unit'] : entry['buy']);
}

/** Runs the refresh once. [allowUnverified] is false on `prod`: only sources whose terms are checked run. */
export async function runRefresh(args: {
  db: Firestore;
  fetchFn: Fetch;
  now: Date;
  allowUnverified: boolean;
  sources?: readonly PriceSource[];
}): Promise<RefreshRun> {
  const { db, fetchFn, now, allowUnverified, sources = SOURCES } = args;
  const started = Date.now();

  const config = await db.doc('config/app').get();
  if (config.get('market_prices_enabled') === false) return { disabled: true, sources: [] };

  const latestRef = db.doc(`${MARKET_PRICES_COLLECTION}/${LATEST_DOC}`);
  const pendingRef = db.doc(`${MARKET_PRICES_COLLECTION}/${PENDING_DOC}`);
  const [latestSnap, pendingSnap] = await Promise.all([latestRef.get(), pendingRef.get()]);
  const gold: Record<string, Entry> = {};
  const fx: Record<string, Entry> = {};
  const sourceStates: Record<string, Entry> = {};
  for (const [key, value] of Object.entries(entryOf(latestSnap.get('gold')))) gold[key] = entryOf(value);
  for (const [key, value] of Object.entries(entryOf(latestSnap.get('fx')))) fx[key] = entryOf(value);
  for (const [key, value] of Object.entries(entryOf(latestSnap.get('sources')))) sourceStates[key] = entryOf(value);
  const pendingGold: Record<string, Entry> = {};
  const pendingFx: Record<string, Entry> = {};
  for (const [key, value] of Object.entries(entryOf(pendingSnap.get('gold')))) pendingGold[key] = entryOf(value);
  for (const [key, value] of Object.entries(entryOf(pendingSnap.get('fx')))) pendingFx[key] = entryOf(value);

  const fetchedAt = Timestamp.fromDate(now);
  const filled = new Set<string>();
  const results: SourceLogResult[] = [];
  let accepted = 0;
  let changedPending = false;

  const ordered = [...sources].sort((a, b) => a.kind.localeCompare(b.kind) || a.priority - b.priority);
  for (const source of ordered) {
    if (!source.termsVerified && !allowUnverified) {
      results.push({ id: source.id, status: 'disabled', prices: 0 });
      continue;
    }
    const sourceStart = Date.now();
    let quotes: readonly Quote[];
    try {
      quotes = source.parse(await fetchText(source, fetchFn));
      // A file that parses but holds no usable price is a failure, not a quiet success.
      if (!quotes.some(isValid)) throw new NoUsablePriceError();
    } catch (error) {
      const previous = sourceStates[source.id] ?? {};
      const failures = (typeof previous['consecutive_failures'] === 'number' ? previous['consecutive_failures'] : 0) + 1;
      sourceStates[source.id] = { ...previous, status: 'error', consecutive_failures: failures };
      results.push({
        id: source.id,
        status: 'error',
        prices: 0,
        error_type: errorType(error),
        ...(error instanceof HttpError ? { http_status: error.status } : {}),
        duration_ms: Date.now() - sourceStart,
      });
      continue;
    }

    let taken = 0;
    for (const quote of quotes) {
      const slot = `${quote.kind}:${quote.key}`;
      if (filled.has(slot) || !isValid(quote)) continue;
      filled.add(slot);
      const table = quote.kind === 'fx' ? fx : gold;
      const pending = quote.kind === 'fx' ? pendingFx : pendingGold;
      const value = stored(quote);
      const known = table[quote.key];
      const knownValue = known === undefined ? null : judgedOf(quote.kind, known);
      const limit = quote.kind === 'fx' ? FX_MAX_JUMP : GOLD_MAX_JUMP;
      const jumped = knownValue !== null && Math.abs(judged(quote) - knownValue) / knownValue > limit;
      const confirmed = freshPending(pending[quote.key], now);
      if (jumped && (confirmed === undefined || !sameStored(confirmed, value))) {
        pending[quote.key] = { ...value, held_at: fetchedAt };
        changedPending = true;
        continue;
      }
      if (pending[quote.key] !== undefined) {
        delete pending[quote.key];
        changedPending = true;
      }
      // The source repeats a price it has not updated since: keep the old stamp so the snapshot can go stale.
      const knownTime = known?.['source_time'];
      if (
        known !== undefined &&
        quote.sourceTime !== null &&
        knownTime instanceof Timestamp &&
        sameStored(known, value) &&
        quote.sourceTime.getTime() <= knownTime.toMillis()
      ) {
        continue;
      }
      const sourceTime = Timestamp.fromDate(quote.sourceTime ?? now);
      table[quote.key] =
        quote.kind === 'fx'
          ? { ...value, source: source.id, source_time: sourceTime, fetched_at: fetchedAt }
          : {
              label_vi: quote.labelVi,
              label_en: quote.labelEn,
              unit: 'chi',
              ...value,
              source: source.id,
              source_time: sourceTime,
              fetched_at: fetchedAt,
            };
      taken += 1;
    }
    accepted += taken;
    sourceStates[source.id] = { status: 'ok', last_success_at: fetchedAt, consecutive_failures: 0 };
    results.push({ id: source.id, status: 'ok', prices: taken, duration_ms: Date.now() - sourceStart });
  }

  if (results.some((result) => result.status !== 'disabled')) {
    const batch = db.batch();
    batch.set(latestRef, {
      schema_version: SCHEMA_VERSION,
      updated_at: accepted > 0 ? fetchedAt : ((latestSnap.get('updated_at') as Timestamp | undefined) ?? fetchedAt),
      gold,
      fx,
      sources: sourceStates,
    });
    if (changedPending) batch.set(pendingRef, { gold: pendingGold, fx: pendingFx });
    await batch.commit();
  }

  const failing = Object.entries(sourceStates)
    .filter(([, state]) => Number(state['consecutive_failures'] ?? 0) >= ALERT_FAILURES)
    .map(([id]) => id);

  commandLog.write({
    severity: failing.length > 0 ? 'ERROR' : results.some((result) => result.status === 'error') ? 'WARNING' : 'INFO',
    message: 'market_prices_refreshed',
    command: REFRESH_MARKET_PRICES,
    accepted_count: accepted,
    source_results: results,
    ...(failing.length > 0 ? { failing_sources: failing } : {}),
    duration_ms: Date.now() - started,
  });
  return { disabled: false, sources: results };
}
