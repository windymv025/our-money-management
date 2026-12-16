// Tests of `revenueCatWebhook` (Story 18.2, AD-33) on the Firestore and Auth
// Emulators: the sample payloads in `fixtures/revenuecat/`, the secret, repeats,
// unknown users and products, and parallel calls with the same event ID. No
// test calls RevenueCat.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createServer, type Server } from 'node:http';
import type { AddressInfo } from 'node:net';
import { after, before, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, type DocumentData, type Timestamp } from 'firebase-admin/firestore';
import { v7 as uuidv7 } from 'uuid';

import { commandLog, type CommandLogEntry } from '../src/command/logger.ts';
import { handleRevenueCatRequest, secretMatches, type WebhookRequest } from '../src/commands/revenuecat_webhook.ts';
import { parseRevenueCatEvent } from '../src/plan/revenuecat_event.ts';
import { auditRowsOf, seedHousehold } from './support/members.ts';

const SECRET = 'test-revenuecat-secret';
const DAY_MS = 24 * 60 * 60 * 1000;
/** `purchased_at_ms` of the fixtures. */
const PURCHASED_MS = 1781000000000;
const EXPIRES_MS = 1783592000000;

let server: Server;
let origin: string;
let clock = new Date(PURCHASED_MS + DAY_MS);

before(async () => {
  await requireFirestoreEmulator();
  if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
  server = createServer((req, res) => {
    (async () => {
      const chunks: Buffer[] = [];
      for await (const chunk of req) chunks.push(chunk as Buffer);
      const text = Buffer.concat(chunks).toString();
      const incoming = req as WebhookRequest;
      incoming.body = text === '' ? undefined : (JSON.parse(text) as unknown);
      await handleRevenueCatRequest(incoming, res, { db: getFirestore(), secret: () => SECRET, now: () => clock });
    })().catch(() => {
      res.writeHead(500).end();
    });
  });
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  origin = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
});

after(async () => {
  await new Promise<void>((resolve) => server.close(() => resolve()));
});

type Payload = { event: Record<string, unknown> };

/** A fixture with fresh user, transaction and event IDs, and [overrides]. */
function payload(name: string, ids: { uid: string; to?: string; ref: string }, overrides: DocumentData = {}): Payload {
  const text = readFileSync(new URL(`./fixtures/revenuecat/${name}.json`, import.meta.url), 'utf8')
    .replaceAll('__UID__', ids.uid)
    .replaceAll('__TO__', ids.to ?? 'nobody');
  const body = JSON.parse(text) as Payload;
  if ('original_transaction_id' in body.event) body.event.original_transaction_id = ids.ref;
  body.event.id = `${String(body.event.id)}-${uuidv7()}`;
  Object.assign(body.event, overrides);
  return body;
}

async function post(body: unknown, authorization: string | null = SECRET, method = 'POST'): Promise<number> {
  const response = await fetch(origin, {
    method,
    headers: { 'content-type': 'application/json', ...(authorization === null ? {} : { authorization }) },
    ...(method === 'POST' ? { body: JSON.stringify(body) } : {}),
  });
  return response.status;
}

function millis(value: unknown): number {
  return (value as Timestamp).toMillis();
}

async function newUser(): Promise<string> {
  const uid = `rc-${uuidv7()}`;
  await getAuth().createUser({ uid });
  return uid;
}

async function sourcesOf(ref: string): Promise<DocumentData[]> {
  const found = await getFirestore().collection('entitlements').where('store_ref', '==', ref).get();
  return found.docs.map((doc) => ({ id: doc.id, ...doc.data() }));
}

async function planOf(hid: string): Promise<DocumentData | undefined> {
  return (await getFirestore().doc(`households/${hid}/server/plan`).get()).data();
}

async function eventOf(body: Payload): Promise<DocumentData | undefined> {
  return (await getFirestore().collection('revenuecat_events').doc(String(body.event.id)).get()).data();
}

async function flagsOf(uid: string): Promise<DocumentData[]> {
  const found = await getFirestore().collection('fraud_flags').where('uid', '==', uid).get();
  return found.docs.map((doc) => doc.data());
}

/** A user who owns exactly one household. */
async function userWithHousehold(): Promise<{ uid: string; hid: string }> {
  const uid = await newUser();
  const house = await seedHousehold({ owner: { role: 'owner', uid } });
  return { uid, hid: house.hid };
}

describe('secret and request checks', () => {
  it('compares the secret in constant time, never matching an empty one', () => {
    assert.equal(secretMatches(SECRET, SECRET), true);
    assert.equal(secretMatches('other', SECRET), false);
    assert.equal(secretMatches(undefined, SECRET), false);
    assert.equal(secretMatches('', ''), false);
  });

  it('answers 401 and writes nothing for a missing or wrong secret', async () => {
    const uid = await newUser();
    const ref = `GPA.${uuidv7()}`;
    const body = payload('initial_purchase', { uid, ref });
    assert.equal(await post(body, null), 401);
    assert.equal(await post(body, 'wrong'), 401);
    assert.equal(await post(body, `${SECRET}x`), 401);
    assert.deepEqual(await sourcesOf(ref), []);
    assert.equal(await eventOf(body), undefined);
  });

  it('answers 405 to a GET and 400 to a body without a safe event ID', async () => {
    assert.equal(await post({}, SECRET, 'GET'), 405);
    assert.equal(await post({}), 400);
    assert.equal(await post({ event: { id: 'a/b', type: 'RENEWAL' } }), 400);
    assert.equal(await post({ event: { id: 'x'.repeat(200), type: 'RENEWAL' } }), 400);
  });

  it('parses only the fields it needs', () => {
    const event = parseRevenueCatEvent({
      event: { id: 'e1', type: 'REFUND', entitlement_ids: ['premium', 'ai_ultra_plus'], price: 9.99 },
    });
    assert.equal(event?.tier, 'ai_ultra_plus');
    assert.equal(event?.refund, true);
    assert.equal(JSON.stringify(event).includes('9.99'), false);
  });
});

describe('purchase events', () => {
  it('creates a store source from INITIAL_PURCHASE, auto-applies it and recomputes the Plan', async () => {
    const { uid, hid } = await userWithHousehold();
    const ref = `GPA.${uuidv7()}`;
    const body = payload('initial_purchase', { uid, ref });
    assert.equal(await post(body), 200);

    const [source] = await sourcesOf(ref);
    assert.equal(source?.owner_uid, uid);
    assert.equal(source?.source, 'store');
    assert.equal(source?.tier, 'premium');
    assert.equal(source?.applied_hid, hid);
    assert.equal(source?.revoked_at, null);
    assert.equal(source?.will_renew, true);
    assert.equal(millis(source?.expires_at), EXPIRES_MS);
    assert.equal(source?.created_by, 'revenuecat');
    assert.equal((await eventOf(body))?.status, 'processed');

    const plan = await planOf(hid);
    assert.equal(plan?.tier, 'premium');
    assert.equal(plan?.source, 'store');
    assert.equal((await auditRowsOf(uid)).filter((row) => row.command === 'revenueCatWebhook').length, 1);
  });

  it('leaves the source unapplied when the user has several eligible households', async () => {
    const uid = await newUser();
    const first = await seedHousehold({ owner: { role: 'owner', uid } });
    await seedHousehold({ owner: { role: 'owner', uid } });
    const ref = `GPA.${uuidv7()}`;
    assert.equal(await post(payload('initial_purchase', { uid, ref })), 200);
    assert.equal((await sourcesOf(ref))[0]?.applied_hid, null);
    assert.equal(await planOf(first.hid), undefined);
  });

  it('takes ai_ultra_plus over premium', async () => {
    const { uid, hid } = await userWithHousehold();
    const ref = `GPA.${uuidv7()}`;
    await post(payload('initial_purchase', { uid, ref }, { entitlement_ids: ['premium', 'ai_ultra_plus'] }));
    assert.equal((await planOf(hid))?.tier, 'ai_ultra_plus');
  });

  it('updates the same source on RENEWAL, PRODUCT_CHANGE and UNCANCELLATION', async () => {
    const { uid, hid } = await userWithHousehold();
    const ref = `GPA.${uuidv7()}`;
    await post(payload('initial_purchase', { uid, ref }));
    const later = EXPIRES_MS + 30 * DAY_MS;

    assert.equal(await post(payload('renewal', { uid, ref }, { expiration_at_ms: later, event_timestamp_ms: PURCHASED_MS + 2000 })), 200);
    let sources = await sourcesOf(ref);
    assert.equal(sources.length, 1);
    assert.equal(millis(sources[0]?.expires_at), later);
    assert.equal(millis((await planOf(hid))?.expires_at), later);

    await post(
      payload('product_change', { uid, ref }, { entitlement_ids: ['ai_ultra_plus'], event_timestamp_ms: PURCHASED_MS + 3000 }),
    );
    assert.equal((await planOf(hid))?.tier, 'ai_ultra_plus');

    await post(payload('cancellation', { uid, ref }, { event_timestamp_ms: PURCHASED_MS + 4000 }));
    assert.equal((await sourcesOf(ref))[0]?.will_renew, false);
    await post(payload('uncancellation', { uid, ref }, { event_timestamp_ms: PURCHASED_MS + 5000 }));
    sources = await sourcesOf(ref);
    assert.equal(sources.length, 1);
    assert.equal(sources[0]?.will_renew, true);
  });

  it('ignores an event older than the last one handled', async () => {
    const { uid, hid } = await userWithHousehold();
    const ref = `GPA.${uuidv7()}`;
    await post(payload('initial_purchase', { uid, ref }, { event_timestamp_ms: PURCHASED_MS + 9000 }));
    const stale = payload('renewal', { uid, ref }, { expiration_at_ms: EXPIRES_MS + 99 * DAY_MS, event_timestamp_ms: PURCHASED_MS });
    assert.equal(await post(stale), 200);
    assert.equal(millis((await sourcesOf(ref))[0]?.expires_at), EXPIRES_MS);
    assert.equal((await eventOf(stale))?.status, 'ignored');
    assert.equal(millis((await planOf(hid))?.expires_at), EXPIRES_MS);
  });
});

describe('ending events', () => {
  it('EXPIRATION keeps the source, sets the expiry and the Plan goes back to free', async () => {
    const { uid, hid } = await userWithHousehold();
    const ref = `GPA.${uuidv7()}`;
    await post(payload('initial_purchase', { uid, ref }));
    const expiredAt = PURCHASED_MS + DAY_MS / 2;
    await post(payload('expiration', { uid, ref }, { expiration_at_ms: expiredAt, event_timestamp_ms: PURCHASED_MS + 5000 }));
    const [source] = await sourcesOf(ref);
    assert.equal(millis(source?.expires_at), expiredAt);
    assert.equal(source?.revoked_at, null);
    assert.equal((await planOf(hid))?.tier, 'free');
  });

  it('CANCELLATION without a refund only turns will_renew off', async () => {
    const { uid, hid } = await userWithHousehold();
    const ref = `GPA.${uuidv7()}`;
    await post(payload('initial_purchase', { uid, ref }));
    await post(payload('cancellation', { uid, ref }, { event_timestamp_ms: PURCHASED_MS + 5000 }));
    const [source] = await sourcesOf(ref);
    assert.equal(source?.will_renew, false);
    assert.equal(source?.revoked_at, null);
    assert.equal(millis(source?.expires_at), EXPIRES_MS);
    assert.equal((await planOf(hid))?.tier, 'premium');
  });

  for (const name of ['refund', 'cancellation_refund']) {
    it(`${name} revokes the source and no flag is raised within 3 days`, async () => {
      clock = new Date(PURCHASED_MS + DAY_MS);
      const { uid, hid } = await userWithHousehold();
      const ref = `GPA.${uuidv7()}`;
      await post(payload('initial_purchase', { uid, ref }));
      await post(payload(name, { uid, ref }, { event_timestamp_ms: PURCHASED_MS + 5000 }));
      const [source] = await sourcesOf(ref);
      assert.equal(source?.reason, 'store_refund');
      assert.equal(source?.revoked_by, 'revenuecat');
      assert.notEqual(source?.revoked_at, null);
      assert.equal((await planOf(hid))?.tier, 'free');
      assert.deepEqual(await flagsOf(uid), []);
    });
  }

  it('raises one refund_after_use flag for a source active 3 days or more', async () => {
    const { uid } = await userWithHousehold();
    const first = `GPA.${uuidv7()}`;
    const second = `GPA.${uuidv7()}`;
    clock = new Date(PURCHASED_MS + DAY_MS);
    await post(payload('initial_purchase', { uid, ref: first }));
    await post(payload('initial_purchase', { uid, ref: second }));
    clock = new Date(PURCHASED_MS + 5 * DAY_MS);
    await post(payload('refund', { uid, ref: first }, { event_timestamp_ms: PURCHASED_MS + 5000 }));
    await post(payload('refund', { uid, ref: second }, { event_timestamp_ms: PURCHASED_MS + 5000 }));
    clock = new Date(PURCHASED_MS + DAY_MS);

    const flags = await flagsOf(uid);
    assert.equal(flags.length, 1, 'no duplicate while one is open');
    assert.equal(flags[0]?.kind, 'refund_after_use');
    assert.equal(flags[0]?.status, 'open');
    assert.equal((flags[0]?.evidence as { active_days: number }).active_days, 5);
    assert.deepEqual(Object.keys(flags[0]?.evidence as object).sort(), ['active_days', 'entitlement_id']);
  });

  it('does not revive a revoked source', async () => {
    const { uid, hid } = await userWithHousehold();
    const ref = `GPA.${uuidv7()}`;
    await post(payload('initial_purchase', { uid, ref }));
    await post(payload('refund', { uid, ref }, { event_timestamp_ms: PURCHASED_MS + 5000 }));
    await post(payload('renewal', { uid, ref }, { event_timestamp_ms: PURCHASED_MS + 6000 }));
    assert.notEqual((await sourcesOf(ref))[0]?.revoked_at, null);
    assert.equal((await planOf(hid))?.tier, 'free');
  });

  it('EXPIRATION or CANCELLATION for an unknown purchase changes nothing', async () => {
    const uid = await newUser();
    const ref = `GPA.${uuidv7()}`;
    const body = payload('expiration', { uid, ref });
    assert.equal(await post(body), 200);
    assert.deepEqual(await sourcesOf(ref), []);
    assert.equal((await eventOf(body))?.status, 'ignored');
  });
});

describe('TRANSFER', () => {
  it('moves the source to the new user, unapplied, and recomputes the old household', async () => {
    const { uid, hid } = await userWithHousehold();
    const to = await newUser();
    const ref = `GPA.${uuidv7()}`;
    await post(payload('initial_purchase', { uid, ref }));
    assert.equal((await planOf(hid))?.tier, 'premium');

    assert.equal(await post(payload('transfer', { uid, to, ref }, { event_timestamp_ms: PURCHASED_MS + 5000 })), 200);
    const [source] = await sourcesOf(ref);
    assert.equal(source?.owner_uid, to);
    assert.equal(source?.applied_hid, null);
    assert.equal((await planOf(hid))?.tier, 'free');
  });

  it('is ignored when the new user does not exist', async () => {
    const { uid, hid } = await userWithHousehold();
    const ref = `GPA.${uuidv7()}`;
    await post(payload('initial_purchase', { uid, ref }));
    await post(payload('transfer', { uid, to: `ghost-${uuidv7()}`, ref }, { event_timestamp_ms: PURCHASED_MS + 5000 }));
    assert.equal((await sourcesOf(ref))[0]?.owner_uid, uid);
    assert.equal((await planOf(hid))?.tier, 'premium');
  });
});

describe('unknown users, products and repeats', () => {
  it('answers 200, writes no source, logs without payment data for an unknown user', async () => {
    const logs: CommandLogEntry[] = [];
    mock.method(commandLog, 'write', (entry: CommandLogEntry) => {
      logs.push(entry);
    });
    try {
      const ref = `GPA.${uuidv7()}`;
      const body = payload('initial_purchase', { uid: `ghost-${uuidv7()}`, ref });
      assert.equal(await post(body), 200);
      assert.deepEqual(await sourcesOf(ref), []);
      assert.equal((await eventOf(body))?.status, 'ignored');
      const entry = logs.find((log) => log.event_id === body.event.id);
      assert.equal(entry?.message, 'webhook_ignored');
      const text = JSON.stringify(logs);
      assert.equal(text.includes(ref), false);
      assert.equal(text.includes('ourmoney_premium'), false);
    } finally {
      mock.restoreAll();
    }
  });

  it('writes no source for an unknown product', async () => {
    const { uid, hid } = await userWithHousehold();
    const ref = `GPA.${uuidv7()}`;
    const body = payload('initial_purchase', { uid, ref }, { entitlement_ids: ['something_else'] });
    assert.equal(await post(body), 200);
    assert.deepEqual(await sourcesOf(ref), []);
    assert.equal((await eventOf(body))?.status, 'ignored');
    assert.equal(await planOf(hid), undefined);
  });

  it('marks an event type it does not act on as handled', async () => {
    const body = { event: { id: `evt-test-${uuidv7()}`, type: 'TEST' } };
    assert.equal(await post(body), 200);
    assert.equal((await eventOf(body))?.status, 'ignored');
  });

  it('does nothing the second time for a repeated event ID', async () => {
    const { uid, hid } = await userWithHousehold();
    const ref = `GPA.${uuidv7()}`;
    const body = payload('initial_purchase', { uid, ref });
    assert.equal(await post(body), 200);
    const renew = payload('renewal', { uid, ref }, { expiration_at_ms: EXPIRES_MS + DAY_MS, event_timestamp_ms: PURCHASED_MS + 5000 });
    assert.equal(await post(renew), 200);
    assert.equal(await post(body), 200);
    assert.equal(await post(renew), 200);
    const sources = await sourcesOf(ref);
    assert.equal(sources.length, 1);
    assert.equal(millis(sources[0]?.expires_at), EXPIRES_MS + DAY_MS);
    assert.equal(millis((await planOf(hid))?.expires_at), EXPIRES_MS + DAY_MS);
  });

  it('applies a parallel burst of the same event ID once', async () => {
    const { uid, hid } = await userWithHousehold();
    const ref = `GPA.${uuidv7()}`;
    const body = payload('initial_purchase', { uid, ref });
    const results = await Promise.all(Array.from({ length: 6 }, () => post(body)));
    assert.deepEqual(results, [200, 200, 200, 200, 200, 200]);
    assert.equal((await sourcesOf(ref)).length, 1);
    assert.equal((await planOf(hid))?.tier, 'premium');
    assert.equal((await auditRowsOf(uid)).filter((row) => row.command === 'revenueCatWebhook').length, 1);
  });

  it('keeps payment data out of the stored event and the audit row', async () => {
    const { uid } = await userWithHousehold();
    const ref = `GPA.${uuidv7()}`;
    const body = payload('initial_purchase', { uid, ref });
    await post(body);
    const stored = JSON.stringify(await eventOf(body));
    assert.equal(stored.includes(ref), false);
    assert.equal(stored.includes('ourmoney_premium'), false);
    assert.equal(JSON.stringify(await auditRowsOf(uid)).includes('ourmoney_premium'), false);
  });
});
