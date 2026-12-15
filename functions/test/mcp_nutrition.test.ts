// Tests of the Ăn uống read tools of the `mcp` endpoint (Story 23.1): the
// handler runs behind a local HTTP server and is called with the MCP SDK's
// client, on the Firestore Emulator. Data is invented.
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
import { householdDoc, memberDoc, seedHousehold, type SeededHousehold } from './support/members.ts';

const PEPPER = 'test-pepper-for-mcp-nutrition';
const DAY_MS = 86_400_000;
const TOOLS = ['list_foods', 'list_meal_profiles', 'list_meal_plan'];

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
};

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
  });
  const household = householdDoc(seeded.hid);
  await household.collection('settings').doc('integrations').set({ mcp_enabled: true });
  await household.collection('settings').doc('nutrition').set(flags);
  const foodId = uuidv7();
  const profileId = uuidv7();
  await household.collection('nutrition_foods').doc(foodId).set(RICE);
  await household.collection('nutrition_profiles').doc(profileId).set({ ...PROFILE, deleted_at: null });
  const tokens: Record<string, string> = {};
  for (const name of Object.keys(seeded.uids)) tokens[name] = await seedToken(seeded, name);
  return { seeded, tokens, profileId, foodId };
}

async function seedItem(hid: string, data: Record<string, unknown>): Promise<string> {
  const id = uuidv7();
  await householdDoc(hid)
    .collection('nutrition_plan_items')
    .doc(id)
    .set({ meal: 'lunch', quantity: 1, status: 'open', unplanned: false, origin: 'manual', deleted_at: null, ...data });
  return id;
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

/** What a tool answers; a field is there only for the tool that fills it (the tests know which). */
interface Reply {
  readonly error: string;
  readonly foods: { id: string; name: string; kcal_per_100g: number; shopping: string }[];
  readonly profiles: {
    id: string;
    targets: { daily_target: number; tdee: number; expected_on: string; assessment: string };
  }[];
  readonly items: { kcal: number; status: string }[];
}

async function call(token: string, name: string, args: Record<string, unknown> = {}): Promise<Reply> {
  const client = await connect(token);
  try {
    const result = await client.callTool({ name, arguments: args });
    const content = result.content as { type: string; text: string }[];
    const body = content[0]?.text ?? '';
    return (result.isError === true ? { error: body } : JSON.parse(body)) as Reply;
  } catch (error) {
    return { error: (error as Error).message } as Reply;
  } finally {
    await client.close();
  }
}

describe('mcp nutrition tools', () => {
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

  it('with both flags on, the three tools return the invented data', async () => {
    const { tokens, profileId, foodId, seeded } = await seedReady();
    await seedItem(seeded.hid, { profile_id: profileId, occurred_on: '2026-12-14', food_id: foodId, quantity: 2 });
    const names = await toolNames(tokens.owner!);
    for (const tool of TOOLS) assert.ok(names.includes(tool), tool);

    const foods = await call(tokens.owner!, 'list_foods');
    assert.equal(foods.foods.length, 1);
    assert.equal(foods.foods[0]!.name, 'Cơm trắng');
    assert.equal(foods.foods[0]!.kcal_per_100g, 130);
    assert.equal(foods.foods[0]!.shopping, 'cook');

    const profiles = await call(tokens.owner!, 'list_meal_profiles');
    assert.equal(profiles.profiles.length, 1);
    const profile = profiles.profiles[0]!;
    assert.equal(profile.id, profileId);
    assert.ok(Math.abs(profile.targets.daily_target - 2396.8125) < 1e-6);
    assert.ok(Math.abs(profile.targets.tdee - 2671.8125) < 1e-6);
    assert.equal(profile.targets.expected_on, '2027-03-23');
    assert.equal(profile.targets.assessment, 'reasonable');

    const plan = await call(tokens.owner!, 'list_meal_plan', {
      profile_id: profileId,
      from: '2026-12-14',
      to: '2026-12-14',
    });
    assert.equal(plan.items.length, 1);
    assert.ok(Math.abs(plan.items[0]!.kcal - 390) < 1e-6);
    assert.equal(plan.items[0]!.status, 'open');
  });

  it('every role reads, a viewer included', async () => {
    const { tokens } = await seedReady();
    for (const name of ['owner', 'editor', 'viewer']) {
      const profiles = await call(tokens[name]!, 'list_meal_profiles');
      assert.equal(profiles.profiles.length, 1, name);
    }
  });

  it('the tools are not there while enabled or ai_enabled is off, and a call is an error', async () => {
    for (const flags of [{ enabled: false, ai_enabled: true }, { enabled: true, ai_enabled: false }, {}]) {
      const { tokens } = await seedReady(flags);
      const names = await toolNames(tokens.owner!);
      for (const tool of TOOLS) assert.equal(names.includes(tool), false, `${tool} ${JSON.stringify(flags)}`);
      assert.ok(names.includes('list_accounts'));
      const result = await call(tokens.owner!, 'list_foods');
      assert.ok(result.error !== undefined);
    }
  });

  it('refuses a range over 31 days, a bad day, a backwards range and an unknown profile', async () => {
    const { tokens } = await seedReady();
    const over = await call(tokens.owner!, 'list_meal_plan', { from: '2026-12-01', to: '2027-01-01' });
    assert.match(over.error, /at most 31 days/);
    const ok31 = await call(tokens.owner!, 'list_meal_plan', { from: '2026-12-01', to: '2026-12-31' });
    assert.deepEqual(ok31.items, []);
    const bad = await call(tokens.owner!, 'list_meal_plan', { from: '2026-13-01', to: '2026-12-31' });
    assert.match(bad.error, /YYYY-MM-DD/);
    const backwards = await call(tokens.owner!, 'list_meal_plan', { from: '2026-12-10', to: '2026-12-01' });
    assert.match(backwards.error, /before/);
    const unknown = await call(tokens.owner!, 'list_meal_plan', {
      profile_id: 'nope',
      from: '2026-12-01',
      to: '2026-12-02',
    });
    assert.match(unknown.error, /profile/);
  });

  it('leaves out deleted foods, profiles and items, but a deleted food still counts in an old item', async () => {
    const { tokens, profileId, foodId, seeded } = await seedReady();
    const household = householdDoc(seeded.hid);
    const goneFood = uuidv7();
    await household
      .collection('nutrition_foods')
      .doc(goneFood)
      .set({ ...RICE, name: 'Món cũ', unit: 'g', kcal_per_100g: 100, deleted_at: Timestamp.now() });
    const goneProfile = uuidv7();
    await household
      .collection('nutrition_profiles')
      .doc(goneProfile)
      .set({ ...PROFILE, deleted_at: Timestamp.now() });
    await seedItem(seeded.hid, { profile_id: profileId, occurred_on: '2026-12-14', food_id: goneFood, quantity: 200 });
    await seedItem(seeded.hid, {
      profile_id: profileId,
      occurred_on: '2026-12-14',
      food_id: foodId,
      deleted_at: Timestamp.now(),
    });
    await seedItem(seeded.hid, { profile_id: goneProfile, occurred_on: '2026-12-14', food_id: foodId });

    assert.equal((await call(tokens.owner!, 'list_foods')).foods.length, 1);
    assert.equal((await call(tokens.owner!, 'list_meal_profiles')).profiles.length, 1);
    const plan = await call(tokens.owner!, 'list_meal_plan', { from: '2026-12-14', to: '2026-12-14' });
    assert.equal(plan.items.length, 1);
    assert.ok(Math.abs(plan.items[0]!.kcal - 200) < 1e-6);
    const asked = await call(tokens.owner!, 'list_meal_plan', {
      profile_id: goneProfile,
      from: '2026-12-14',
      to: '2026-12-14',
    });
    assert.ok(asked.error);
  });

  it('a member who left is refused, and another household is never shown', async () => {
    const { tokens, seeded } = await seedReady();
    const other = await seedReady();
    await householdDoc(other.seeded.hid)
      .collection('nutrition_foods')
      .doc(uuidv7())
      .set({ ...RICE, name: 'Món của nhà khác' });
    const foods = await call(tokens.owner!, 'list_foods');
    assert.equal(JSON.stringify(foods).includes('nhà khác'), false);

    await memberDoc(seeded.hid, seeded.uids.viewer!).update({ status: 'left' });
    const response = await fetch(url, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Accept: 'application/json, text/event-stream',
        Authorization: `Bearer ${tokens.viewer}`,
      },
      body: JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'tools/list' }),
    });
    assert.ok(response.status === 401 || response.status === 403);
  });

  it('logs the tool, the row count and the result, and no name or number', async () => {
    const { tokens, profileId, foodId, seeded } = await seedReady();
    await seedItem(seeded.hid, { profile_id: profileId, occurred_on: '2026-12-14', food_id: foodId });
    for (const tool of TOOLS) {
      await call(tokens.owner!, tool, tool === 'list_meal_plan' ? { from: '2026-12-14', to: '2026-12-14' } : {});
    }
    const entries = logs.filter((entry) => TOOLS.includes(String(entry.tool)));
    assert.equal(entries.length, 3);
    for (const entry of entries) {
      assert.equal(entry.result, 'ok');
      assert.equal(entry.row_count, 1);
    }
    const text = JSON.stringify(logs);
    for (const secret of ['Cơm', 'Người A', '2396', 'Tinh bột']) assert.equal(text.includes(secret), false, secret);
  });
});
