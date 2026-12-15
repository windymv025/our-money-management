// Story 23.2: `propose_meal_plan` over the real MCP server on the Firestore Emulator (FR-79, AD-36).
// No model is called; the data is invented.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { createServer, type Server } from 'node:http';
import type { AddressInfo } from 'node:net';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js';
import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';
import { v7 as uuidv7 } from 'uuid';

import { hashMcpToken, MCP_TOKEN_PREFIX, MCP_TOKENS_COLLECTION } from '../src/commands/mcp_token_store.ts';
import { handleMcpRequest, type McpRequest } from '../src/mcp/handler.ts';
import { mcpLog, type McpLogEntry } from '../src/mcp/log.ts';
import { proposeMealPlan, vietnamToday } from '../src/nutrition/propose_meal_plan.ts';
import { householdDoc, seedHousehold, type SeededHousehold } from './support/members.ts';

const PEPPER = 'test-pepper-for-mcp-meal-plan';
const DAY_MS = 86_400_000;

let server: Server;
let url: URL;
let logs: McpLogEntry[] = [];

interface Ready {
  readonly seeded: SeededHousehold;
  readonly tokens: Record<string, string>;
  readonly profileId: string;
  readonly foodId: string;
}

async function readBody(req: McpRequest): Promise<unknown> {
  const chunks: Buffer[] = [];
  for await (const chunk of req) chunks.push(chunk as Buffer);
  const body = Buffer.concat(chunks).toString();
  return body === '' ? undefined : JSON.parse(body);
}

async function seedToken(seeded: SeededHousehold, name: string): Promise<string> {
  const id = uuidv7();
  const token = `${MCP_TOKEN_PREFIX}${uuidv7()}${uuidv7()}`;
  await getFirestore()
    .collection(MCP_TOKENS_COLLECTION)
    .doc(id)
    .set({
      id,
      token_hash: hashMcpToken(token, PEPPER),
      uid: seeded.uids[name],
      hid: seeded.hid,
      membership_id: seeded.membershipIds[name],
      label: 'test',
      client_name: null,
      created_at: Timestamp.now(),
      expires_at: Timestamp.fromMillis(Date.now() + 30 * DAY_MS),
      last_used_at: null,
      revoked_at: null,
    });
  return token;
}

const PROFILE = {
  display_name: 'Người A',
  membership_id: null,
  sex: 'male',
  age: 35,
  height_cm: 175,
  start_weight_kg: 80,
  activity: 'moderate',
  plan_start_on: '2026-12-01',
  goal_weight_kg: 76,
  plan_weeks: 16,
  min_kcal_override: null,
  tolerance_pct: 10,
  protein_g_per_kg: 1.6,
  fat_pct: 25,
  consent_id: 'c1',
  deleted_at: null,
};

// 2 bowls of 150 g at 130 kcal per 100 g are 390 kcal.
const RICE = {
  name: 'Cơm trắng',
  unit: 'bát',
  grams_per_unit: 150,
  kcal_per_100g: 130,
  protein_per_100g: 2.7,
  carb_per_100g: 28,
  fat_per_100g: 0.3,
  group: 'Tinh bột',
  favorite: true,
  shopping: 'cook',
  deleted_at: null,
};

async function seedReady(
  flags: { enabled?: boolean; ai_enabled?: boolean } = { enabled: true, ai_enabled: true },
): Promise<Ready> {
  const seeded = await seedHousehold({
    owner: { role: 'owner' },
    editor: { role: 'editor' },
    viewer: { role: 'viewer' },
    locked: { role: 'editor', writeLocked: true },
  });
  const household = householdDoc(seeded.hid);
  await household.collection('settings').doc('integrations').set({ mcp_enabled: true });
  await household.collection('settings').doc('nutrition').set(flags);
  const foodId = uuidv7();
  const profileId = uuidv7();
  await household.collection('nutrition_foods').doc(foodId).set(RICE);
  await household.collection('nutrition_profiles').doc(profileId).set(PROFILE);
  const tokens: Record<string, string> = {};
  for (const name of Object.keys(seeded.uids)) tokens[name] = await seedToken(seeded, name);
  return { seeded, tokens, profileId, foodId };
}

async function connect(token: string): Promise<Client> {
  const client = new Client({ name: 'test-client', version: '1.0.0' });
  await client.connect(
    new StreamableHTTPClientTransport(url, { requestInit: { headers: { Authorization: `Bearer ${token}` } } }),
  );
  return client;
}

async function toolNames(token: string): Promise<string[]> {
  const client = await connect(token);
  try {
    return (await client.listTools()).tools.map((tool) => tool.name);
  } finally {
    await client.close();
  }
}

/** What the tool answers; a field is there only when the tool fills it. */
interface Reply {
  readonly error: string;
  readonly proposal_id: string;
  readonly days: number;
  readonly items: number;
  readonly summary: { occurred_on: string; kcal: number; daily_target: number | null }[];
}

async function call(token: string, args: Record<string, unknown>): Promise<Reply> {
  const client = await connect(token);
  try {
    const result = await client.callTool({ name: 'propose_meal_plan', arguments: args });
    const content = result.content as { type: string; text: string }[];
    const text = content[0]?.text ?? '';
    return (result.isError === true ? { error: text } : JSON.parse(text)) as Reply;
  } catch (error) {
    return { error: (error as Error).message } as Reply;
  } finally {
    await client.close();
  }
}

function dayOffset(days: number): string {
  return new Date(Date.parse(`${vietnamToday()}T00:00:00Z`) + days * DAY_MS).toISOString().slice(0, 10);
}

function zoneOf(ready: Ready, name: string): FirebaseFirestore.CollectionReference {
  return householdDoc(ready.seeded.hid)
    .collection('private')
    .doc(ready.seeded.membershipIds[name]!)
    .collection('proposals');
}

describe('mcp propose_meal_plan', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
    server = createServer((req, res) => {
      (async () => {
        const request = req as McpRequest;
        request.body = await readBody(request);
        await handleMcpRequest(request, res, { db: getFirestore(), pepper: () => PEPPER });
      })().catch(() => {
        res.writeHead(500).end();
      });
    });
    await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
    url = new URL(`http://127.0.0.1:${(server.address() as AddressInfo).port}/`);
  });

  after(async () => {
    await new Promise<void>((resolve) => server.close(() => resolve()));
  });

  beforeEach(() => {
    logs = [];
    mock.method(mcpLog, 'write', (entry: McpLogEntry) => {
      logs.push(entry);
    });
  });

  afterEach(() => {
    mock.restoreAll();
  });

  function args(ready: Ready, extra: Record<string, unknown> = {}): Record<string, unknown> {
    return {
      profile_id: ready.profileId,
      mode: 'replace',
      items: [{ occurred_on: dayOffset(1), meal: 'lunch', food_id: ready.foodId, quantity: 2, cooking: 'luộc' }],
      ...extra,
    };
  }

  async function refused(ready: Ready, payload: Record<string, unknown>, pattern: RegExp): Promise<void> {
    const reply = await call(ready.tokens.owner!, payload);
    assert.match(reply.error, pattern);
    assert.equal((await zoneOf(ready, 'owner').get()).size, 0);
  }

  it('stores one pending meal_plan proposal for the owner and the editor, with a summary and no item data in logs', async () => {
    for (const name of ['owner', 'editor']) {
      const ready = await seedReady();
      const reply = await call(ready.tokens[name]!, args(ready, { mode: 'add', note: 'ghi chú riêng' }));
      assert.equal(reply.days, 1);
      assert.equal(reply.items, 1);
      assert.equal(reply.summary[0]!.occurred_on, dayOffset(1));
      assert.equal(reply.summary[0]!.kcal, 390);
      assert.equal(typeof reply.summary[0]!.daily_target, 'number');

      const docs = (await zoneOf(ready, name).get()).docs;
      assert.equal(docs.length, 1);
      const stored = docs[0]!.data();
      assert.equal(docs[0]!.id, reply.proposal_id);
      assert.equal(stored.action, 'meal_plan');
      assert.equal(stored.status, 'pending');
      assert.equal(stored.target_id, ready.profileId);
      assert.deepEqual(stored.payload, {
        mode: 'add',
        items: [{ occurred_on: dayOffset(1), meal: 'lunch', food_id: ready.foodId, quantity: 2, cooking: 'luộc' }],
        note: 'ghi chú riêng',
      });
      const lifetime = (stored.expires_at as Timestamp).toMillis() - (stored.created_at as Timestamp).toMillis();
      assert.equal(lifetime, 7 * DAY_MS);
      assert.equal((await householdDoc(ready.seeded.hid).collection('nutrition_plan_items').get()).size, 0);

      const audit = await getFirestore().collection('audit_log').where('target_ids', 'array-contains', reply.proposal_id).get();
      assert.equal(audit.size, 1);
      assert.equal(audit.docs[0]!.get('command'), 'propose_meal_plan');
      const written = JSON.stringify(logs) + JSON.stringify(audit.docs[0]!.data());
      for (const secret of ['Cơm', 'luộc', 'ghi chú riêng']) assert.equal(written.includes(secret), false, secret);
      const entry = logs.find((l) => l.tool === 'propose_meal_plan');
      assert.equal(entry?.result, 'ok');
      assert.equal(entry?.row_count, 1);
    }
  });

  it('accepts seven days from today to today + 30, and sums the kcal of a day', async () => {
    const ready = await seedReady();
    const items = [0, 1, 2, 3, 4, 5].map((n) => ({
      occurred_on: dayOffset(n),
      meal: 'dinner',
      food_id: ready.foodId,
      quantity: 1,
    }));
    items.push({ occurred_on: dayOffset(30), meal: 'lunch', food_id: ready.foodId, quantity: 1 });
    items.push({ occurred_on: dayOffset(30), meal: 'dinner', food_id: ready.foodId, quantity: 1 });
    const reply = await call(ready.tokens.owner!, args(ready, { items }));
    assert.equal(reply.days, 7);
    assert.equal(reply.items, 8);
    assert.equal(reply.summary[0]!.kcal, 195);
    assert.equal(reply.summary.at(-1)!.kcal, 390);
  });

  it('gives a viewer and a locked editor no tool and creates nothing', async () => {
    const ready = await seedReady();
    for (const name of ['viewer', 'locked']) {
      assert.equal((await toolNames(ready.tokens[name]!)).includes('propose_meal_plan'), false, name);
      const reply = await call(ready.tokens[name]!, args(ready));
      assert.ok(reply.error !== undefined, name);
      assert.equal((await zoneOf(ready, name).get()).size, 0);
    }
  });

  it('is listed only while both Ăn uống flags are on', async () => {
    const on = await seedReady();
    assert.ok((await toolNames(on.tokens.owner!)).includes('propose_meal_plan'));
    for (const flags of [
      { enabled: false, ai_enabled: true },
      { enabled: true, ai_enabled: false },
    ]) {
      const off = await seedReady(flags);
      assert.equal((await toolNames(off.tokens.owner!)).includes('propose_meal_plan'), false);
      const reply = await call(off.tokens.owner!, args(off));
      assert.ok(reply.error !== undefined);
      assert.equal((await zoneOf(off, 'owner').get()).size, 0);
    }
  });

  it('refuses bad input and creates nothing', async () => {
    const ready = await seedReady();
    const item = (extra: Record<string, unknown>) => ({
      occurred_on: dayOffset(1),
      meal: 'lunch',
      food_id: ready.foodId,
      quantity: 1,
      ...extra,
    });
    const items = (list: Record<string, unknown>[]) => args(ready, { items: list });
    await refused(ready, items([item({ occurred_on: dayOffset(-1) })]), /from today/);
    await refused(ready, items([item({ occurred_on: dayOffset(31) })]), /from today/);
    await refused(ready, items([item({ occurred_on: '2026-02-30' })]), /must be a day/);
    await refused(ready, items([]), /at least one/);
    const eightDays = [0, 1, 2, 3, 4, 5, 6, 7].map((n) => item({ occurred_on: dayOffset(n) }));
    await refused(ready, items(eightDays), /at most 7 different days/);
    await refused(ready, items(Array.from({ length: 61 }, () => item({}))), /at most 60/);
    await refused(ready, items([item({ quantity: 0 })]), /quantity/);
    await refused(ready, items([item({ quantity: 10001 })]), /quantity/);
    await refused(ready, items([item({ meal: 'brunch' })]), /meal|Invalid/);
    await refused(ready, items([item({ cooking: 'x'.repeat(81) })]), /cooking/);
    await refused(ready, items([item({ note: 'x'.repeat(501) })]), /item note/);
    await refused(ready, items([item({ food_id: uuidv7() })]), /food/);
    await refused(ready, args(ready, { profile_id: uuidv7() }), /profile/);
    await refused(ready, args(ready, { note: 'x'.repeat(501) }), /note/);
  });

  it('refuses a deleted food and a deleted profile', async () => {
    const ready = await seedReady();
    const house = householdDoc(ready.seeded.hid);
    await house.collection('nutrition_foods').doc(ready.foodId).update({ deleted_at: Timestamp.now() });
    await refused(ready, args(ready), /food/);
    await house.collection('nutrition_foods').doc(ready.foodId).update({ deleted_at: null });
    await house.collection('nutrition_profiles').doc(ready.profileId).update({ deleted_at: Timestamp.now() });
    await refused(ready, args(ready), /profile/);
  });

  it('does not see a profile or a food of another household', async () => {
    const ready = await seedReady();
    const other = await seedReady();
    await refused(ready, args(ready, { profile_id: other.profileId }), /profile/);
    await refused(
      ready,
      args(ready, { items: [{ occurred_on: dayOffset(1), meal: 'lunch', food_id: other.foodId, quantity: 1 }] }),
      /food/,
    );
  });

  it('refuses a new proposal when 100 are pending', async () => {
    const ready = await seedReady();
    const zone = zoneOf(ready, 'owner');
    const batch = getFirestore().batch();
    for (let i = 0; i < 100; i++) batch.set(zone.doc(`p-${i}`), { status: 'pending', expires_at: Timestamp.now() });
    await batch.commit();
    const reply = await call(ready.tokens.owner!, args(ready));
    assert.match(reply.error, /already 100 proposals/);
    assert.equal((await zone.get()).size, 100);
  });

  it('counts today in Vietnam time (UTC+7)', async () => {
    assert.equal(vietnamToday(new Date('2026-12-15T18:00:00Z')), '2026-12-16');
    assert.equal(vietnamToday(new Date('2026-12-15T16:59:00Z')), '2026-12-15');
    const ready = await seedReady();
    const ctx = { hid: ready.seeded.hid, access: 'owner' } as Parameters<typeof proposeMealPlan>[1];
    const late = new Date('2026-12-15T18:00:00Z');
    const item = (day: string) => ({ occurred_on: day, meal: 'lunch', food_id: ready.foodId, quantity: 1 });
    await assert.rejects(
      proposeMealPlan(getFirestore(), ctx, { profile_id: ready.profileId, mode: 'add', items: [item('2026-12-15')] }, late),
      /from today/,
    );
  });
});
