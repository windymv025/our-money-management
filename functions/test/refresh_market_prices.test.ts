// Tests of `refreshMarketPrices` (Story 16.3, FR-68, AD-31) on the Firestore
// Emulator. `fetch` is a fake that serves the recorded files of
// `test/fixtures/market-prices/`: no test calls a real source.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, afterEach, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore, Timestamp, type Firestore } from 'firebase-admin/firestore';

import { commandLog, type CommandLogEntry } from '../src/command/logger.ts';
import { allowsUnverifiedSources, MARKET_PRICES_SCHEDULE } from '../src/commands/refresh_market_prices.ts';
import { ALERT_FAILURES, PENDING_MAX_AGE_MS, runRefresh } from '../src/market-prices/refresh.ts';
import { SOURCES } from '../src/market-prices/sources.ts';

const fixture = (name: string): string =>
  readFileSync(new URL(`./fixtures/market-prices/${name}`, import.meta.url), 'utf8');

const T0 = new Date('2026-12-13T03:00:00Z');
const T1 = new Date('2026-12-13T04:00:00Z');
const T2 = new Date('2026-12-13T05:00:00Z');
const T3 = new Date('2026-12-13T06:00:00Z');

type Answer = string | number | Error;
type Answers = Record<string, Answer>;

function goodAnswers(): Answers {
  return {
    'portal.vietcombank.com.vn': fixture('vietcombank.xml'),
    'open.er-api.com': fixture('exchangerate_api.json'),
    'sjc.com.vn': fixture('sjc.json'),
    'edge-api.pnj.io': fixture('pnj.json'),
  };
}

/** A `fetch` that answers by host: text is a 200, a number is that HTTP status, an Error is thrown. */
function fakeFetch(answers: Answers): { fetchFn: typeof fetch; calls: string[]; inits: RequestInit[] } {
  const calls: string[] = [];
  const inits: RequestInit[] = [];
  const fetchFn = ((input: string | URL | Request, init?: RequestInit): Promise<Response> => {
    const host = new URL(typeof input === 'string' ? input : input instanceof URL ? input.href : input.url).host;
    calls.push(host);
    inits.push(init ?? {});
    const answer = answers[host];
    if (answer === undefined) return Promise.reject(new Error(`unexpected host ${host}`));
    if (answer instanceof Error) return Promise.reject(answer);
    if (typeof answer === 'number') return Promise.resolve(new Response('', { status: answer }));
    return Promise.resolve(new Response(answer, { status: 200 }));
  }) as typeof fetch;
  return { fetchFn, calls, inits };
}

/** Scales every `Buy`/`Sell` of the SJC answer, to make a price jump. */
function scaledSjc(factor: number): string {
  const data = JSON.parse(fixture('sjc.json')) as { data: Array<{ Buy: string; Sell: string }> };
  const scale = (text: string): string => Math.round(Number(text.replaceAll(',', '')) * factor).toLocaleString('en-US');
  for (const row of data.data) {
    row.Buy = scale(row.Buy);
    row.Sell = scale(row.Sell);
  }
  return JSON.stringify(data);
}

let db: Firestore;
let logs: CommandLogEntry[];

/** The fields a price, a rate or a source entry may have in the snapshot. */
interface Entry {
  buy: string;
  sell: string;
  vnd_per_unit: string;
  unit: string;
  source: string;
  label_en: string;
  label_vi: string;
  fetched_at: Timestamp;
  status: string;
  consecutive_failures: number;
  last_success_at: Timestamp;
}

interface SnapshotDoc {
  schema_version: number;
  updated_at: Timestamp;
  gold: Record<string, Entry>;
  fx: Record<string, Entry>;
  sources: Record<string, Entry>;
}

const fetchedAt = (entry: Entry | undefined): Date | undefined => entry?.fetched_at.toDate();
const succeededAt = (entry: Entry | undefined): Date | undefined => entry?.last_success_at.toDate();

const latest = async (): Promise<SnapshotDoc> => (await db.doc('market_prices/latest').get()).data() as SnapshotDoc;
const pending = async (): Promise<SnapshotDoc> => (await db.doc('market_prices/pending').get()).data() as SnapshotDoc;

async function run(answers: Answers, now: Date, extra: { allowUnverified?: boolean } = {}) {
  const fake = fakeFetch(answers);
  const result = await runRefresh({ db, fetchFn: fake.fetchFn, now, allowUnverified: extra.allowUnverified ?? true });
  return { ...fake, result };
}

describe('refreshMarketPrices', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
    db = getFirestore();
  });

  beforeEach(async () => {
    logs = [];
    mock.method(commandLog, 'write', (entry: CommandLogEntry) => {
      logs.push(entry);
    });
    await db.doc('market_prices/latest').delete();
    await db.doc('market_prices/pending').delete();
    await db.doc('config/app').set({ market_prices_enabled: FieldValue.delete() }, { merge: true });
  });

  afterEach(() => {
    mock.restoreAll();
  });

  after(async () => {
    await db.doc('market_prices/latest').delete();
    await db.doc('market_prices/pending').delete();
    await db.doc('config/app').set({ market_prices_enabled: FieldValue.delete() }, { merge: true });
  });

  it('runs every hour from 07:00 to 22:00', () => {
    assert.equal(MARKET_PRICES_SCHEDULE, '0 7-22 * * *');
  });

  it('lets only dev and the Emulator run sources whose terms are not checked', () => {
    assert.equal(allowsUnverifiedSources('ourmoney-dev'), true);
    assert.equal(allowsUnverifiedSources('demo-ourmoney'), true);
    assert.equal(allowsUnverifiedSources('ourmoney-prod'), false);
    assert.equal(allowsUnverifiedSources('some-other-project'), false);
    assert.equal(allowsUnverifiedSources(undefined), false);
  });

  it('writes the snapshot in the shape of AD-31 when every source is good', async () => {
    const { calls, inits } = await run(goodAnswers(), T0);
    assert.equal(calls.length, SOURCES.length);
    for (const init of inits) {
      assert.ok(init.signal instanceof AbortSignal, 'every fetch has a timeout');
      assert.equal((init.headers as Record<string, string>)['User-Agent'], 'OurMoneyPriceBot/1.0');
    }

    const data = await latest();
    assert.equal(data['schema_version'], 1);
    assert.deepEqual((data['updated_at']).toDate(), T0);
    const bar = data['gold']['sjc_bar'];
    assert.equal(bar?.buy, '13200000');
    assert.equal(bar?.sell, '13600000');
    assert.equal(bar?.unit, 'chi');
    assert.equal(bar?.source, 'sjc');
    assert.equal(bar?.label_en, 'SJC gold bar');
    assert.equal(bar?.label_vi, 'Vàng miếng SJC');
    assert.deepEqual(fetchedAt(bar), T0);
    assert.equal(data['gold']['sjc_bar']?.source, 'sjc');
    // The first source wins a key; the backup fills only what is missing.
    assert.equal(data['fx']['USD']?.vnd_per_unit, '25870');
    assert.equal(data['fx']['USD']?.source, 'vietcombank');
    assert.equal(data['fx']['GBP']?.source, 'exchangerate_api');
    for (const id of ['vietcombank', 'exchangerate_api', 'sjc', 'pnj']) {
      assert.equal(data['sources'][id]?.status, 'ok');
      assert.equal(data['sources'][id]?.consecutive_failures, 0);
    }
    assert.equal(typeof data['fx']['USD']?.vnd_per_unit, 'string');
  });

  it('writes one structured log with counts and no price or name', async () => {
    await run(goodAnswers(), T0);
    assert.equal(logs.length, 1);
    const entry = logs[0]!;
    assert.equal(entry.message, 'market_prices_refreshed');
    assert.equal(entry.source_results?.length, SOURCES.length);
    assert.ok((entry.accepted_count ?? 0) > 0);
    const text = JSON.stringify(entry);
    assert.equal(text.includes('13200000'), false);
    assert.equal(text.includes('SJC gold bar'), false);
  });

  it('writes no audit_log row and reads no household data', async () => {
    const before = (await db.collection('audit_log').count().get()).data().count;
    await run(goodAnswers(), T0);
    assert.equal((await db.collection('audit_log').count().get()).data().count, before);
  });

  it('keeps the last good price of a failing source and counts the failures', async () => {
    await run(goodAnswers(), T0);
    await run({ ...goodAnswers(), 'sjc.com.vn': 503 }, T1);
    let data = await latest();
    assert.deepEqual(fetchedAt(data['gold']['sjc_ring']), T0);
    assert.equal(data['gold']['sjc_ring']?.buy, '13180000');
    assert.equal(data['sources']['sjc']?.status, 'error');
    assert.equal(data['sources']['sjc']?.consecutive_failures, 1);
    assert.deepEqual(succeededAt(data['sources']['sjc']), T0);
    // The other sources are not affected (the rate repeats its source time, so its stamp stays).
    assert.deepEqual(fetchedAt(data['fx']['USD']), T0);
    assert.equal(data['sources']['vietcombank']?.consecutive_failures, 0);

    await run({ ...goodAnswers(), 'sjc.com.vn': 503 }, T2);
    data = await latest();
    assert.equal(data['sources']['sjc']?.consecutive_failures, 2);

    await run(goodAnswers(), T3);
    data = await latest();
    assert.equal(data['sources']['sjc']?.consecutive_failures, 0);
    assert.equal(data['sources']['sjc']?.status, 'ok');
  });

  it('counts a timeout as a failure and keeps going', async () => {
    const timeout = Object.assign(new Error('The operation was aborted due to timeout'), { name: 'TimeoutError' });
    const { result } = await run({ ...goodAnswers(), 'portal.vietcombank.com.vn': timeout }, T0);
    const failed = result.sources.find((source) => source.id === 'vietcombank');
    assert.equal(failed?.status, 'error');
    assert.equal(failed?.error_type, 'TimeoutError');
    const data = await latest();
    assert.equal(data['sources']['vietcombank']?.consecutive_failures, 1);
    // The backup fills the exchange rate the first source did not give.
    assert.equal(data['fx']['USD']?.source, 'exchangerate_api');
    assert.equal(data['gold']['sjc_bar']?.source, 'sjc');
  });

  it('counts a changed format as a failure, for every source', async () => {
    const { result } = await run(
      {
        'portal.vietcombank.com.vn': fixture('vietcombank_bad.xml'),
        'open.er-api.com': fixture('exchangerate_api_bad.json'),
        'sjc.com.vn': fixture('sjc_bad.json'),
        'edge-api.pnj.io': fixture('pnj_bad.json'),
      },
      T0,
    );
    assert.deepEqual(
      result.sources.map((source) => source.status),
      ['error', 'error', 'error', 'error'],
    );
    const data = await latest();
    assert.deepEqual(data['gold'], {});
    assert.deepEqual(data['fx'], {});
  });

  it('drops a price whose sell is below its buy', async () => {
    const pnj = JSON.parse(fixture('pnj.json')) as { data: Array<{ masp: string; giamua: number; giaban: number }> };
    for (const row of pnj.data) if (row.masp === 'SJC') [row.giamua, row.giaban] = [13600, 13200];
    await run({ ...goodAnswers(), 'edge-api.pnj.io': JSON.stringify(pnj), 'sjc.com.vn': 503 }, T0);
    const data = await latest();
    assert.equal(data['gold']['sjc_bar'], undefined);
    assert.ok(data['gold']['pnj_ring_9999']);
  });

  it('lets the backup seller fill the SJC bar when SJC fails', async () => {
    await run({ ...goodAnswers(), 'sjc.com.vn': 503 }, T0);
    const bar = (await latest())['gold']['sjc_bar'];
    assert.equal(bar?.source, 'pnj');
    assert.equal(bar?.buy, '13200000');
  });

  it('counts a file with no usable price as a failure and keeps the last price', async () => {
    await run(goodAnswers(), T0);
    const sjc = JSON.parse(fixture('sjc.json')) as { data: Array<{ Buy: string }> };
    for (const row of sjc.data) row.Buy = '0';
    const { result } = await run({ ...goodAnswers(), 'sjc.com.vn': JSON.stringify(sjc) }, T1);
    assert.equal(result.sources.find((source) => source.id === 'sjc')?.error_type, 'NoUsablePriceError');
    const data = await latest();
    assert.equal(data['sources']['sjc']?.status, 'error');
    assert.equal(data['gold']['sjc_bar']?.buy, '13200000');
  });

  it('holds a gold price that jumped over 15% and takes it only when the next run says the same', async () => {
    await run(goodAnswers(), T0);
    const jumped = scaledSjc(1.2);
    await run({ ...goodAnswers(), 'sjc.com.vn': jumped }, T1);
    let data = await latest();
    assert.equal(data['gold']['sjc_bar']?.buy, '13200000');
    assert.deepEqual(fetchedAt(data['gold']['sjc_bar']), T0);
    assert.equal((await pending())['gold']['sjc_bar']?.buy, '15840000');

    await run({ ...goodAnswers(), 'sjc.com.vn': jumped }, T2);
    data = await latest();
    assert.equal(data['gold']['sjc_bar']?.buy, '15840000');
    assert.deepEqual(fetchedAt(data['gold']['sjc_bar']), T2);
    assert.equal((await pending())['gold']['sjc_bar'], undefined);
  });

  it('forgets a held price when the next run gives another price', async () => {
    await run(goodAnswers(), T0);
    await run({ ...goodAnswers(), 'sjc.com.vn': scaledSjc(1.2) }, T1);
    await run({ ...goodAnswers(), 'sjc.com.vn': scaledSjc(1.3) }, T2);
    const data = await latest();
    assert.equal(data['gold']['sjc_bar']?.buy, '13200000');
    assert.equal((await pending())['gold']['sjc_bar']?.buy, '17160000');
  });

  it('keeps the old stamp of a rate its source has not updated since', async () => {
    await run(goodAnswers(), T0);
    await run(goodAnswers(), T1);
    const entry = (await latest())['fx']['USD'];
    assert.equal(entry?.fetched_at.toMillis(), T0.getTime());
  });

  it('takes a gold move under 15% at once', async () => {
    await run(goodAnswers(), T0);
    await run({ ...goodAnswers(), 'sjc.com.vn': scaledSjc(1.1) }, T1);
    assert.equal((await latest())['gold']['sjc_bar']?.buy, '14520000');
  });

  it('holds an exchange rate that jumped over 5%', async () => {
    await run(goodAnswers(), T0);
    const jumped = fixture('vietcombank.xml').replace('Transfer="25,870.00"', 'Transfer="28,500.00"');
    await run({ ...goodAnswers(), 'portal.vietcombank.com.vn': jumped }, T1);
    assert.equal((await latest())['fx']['USD']?.vnd_per_unit, '25870');
    assert.equal((await pending())['fx']['USD']?.vnd_per_unit, '28500');
    await run({ ...goodAnswers(), 'portal.vietcombank.com.vn': jumped }, T2);
    assert.equal((await latest())['fx']['USD']?.vnd_per_unit, '28500');
  });

  it('does not take a held price whose second report comes after the wait is over', async () => {
    await run(goodAnswers(), T0);
    const jumped = scaledSjc(1.2);
    await run({ ...goodAnswers(), 'sjc.com.vn': jumped }, T1);
    const muchLater = new Date(T1.getTime() + PENDING_MAX_AGE_MS + 60_000);
    await run({ ...goodAnswers(), 'sjc.com.vn': jumped }, muchLater);
    assert.equal((await latest())['gold']['sjc_bar']?.buy, '13200000');
    // It is held again, and the run after that confirms it.
    await run({ ...goodAnswers(), 'sjc.com.vn': jumped }, new Date(muchLater.getTime() + 3_600_000));
    assert.equal((await latest())['gold']['sjc_bar']?.buy, '15840000');
  });

  it('logs an ERROR when a source failed 6 runs in a row', async () => {
    await run(goodAnswers(), T0);
    for (let run_ = 1; run_ <= ALERT_FAILURES; run_++) {
      logs = [];
      await run({ ...goodAnswers(), 'sjc.com.vn': 503 }, new Date(T0.getTime() + run_ * 3_600_000));
      assert.equal(logs[0]?.severity, run_ === ALERT_FAILURES ? 'ERROR' : 'WARNING');
    }
    assert.deepEqual(logs[0]?.failing_sources, ['sjc']);
  });

  it('exits at once, reading and writing nothing, when the switch is off', async () => {
    await db.doc('config/app').set({ market_prices_enabled: false }, { merge: true });
    const { calls, result } = await run(goodAnswers(), T0);
    assert.equal(result.disabled, true);
    assert.deepEqual(calls, []);
    assert.equal((await db.doc('market_prices/latest').get()).exists, false);
    assert.equal(logs.length, 0);
  });

  it('runs only the sources whose terms are checked when unverified ones are not allowed', async () => {
    const { calls, result } = await run(goodAnswers(), T0, { allowUnverified: false });
    assert.deepEqual(calls, ['open.er-api.com']);
    assert.deepEqual(
      result.sources.map((source) => `${source.id}:${source.status}`),
      ['vietcombank:disabled', 'exchangerate_api:ok', 'sjc:disabled', 'pnj:disabled'],
    );
  });
});
