// Tests of the `mcp` endpoint (Story 14.2): the handler runs behind a local
// HTTP server and is called with the MCP SDK's own client, on the Firestore
// Emulator. Every test seeds its own household and uids (support/members.ts).
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { createServer, type Server } from 'node:http';
import type { AddressInfo } from 'node:net';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js';
import { getApps, initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore, Timestamp } from 'firebase-admin/firestore';
import { v7 as uuidv7 } from 'uuid';

import { hashMcpToken, MCP_TOKEN_PREFIX, MCP_TOKENS_COLLECTION } from '../src/commands/mcp_token_store.ts';
import { handleMcpRequest, type McpRequest } from '../src/mcp/handler.ts';
import { mcpLog, type McpLogEntry } from '../src/mcp/log.ts';
import { householdDoc, seedHousehold, type SeededHousehold } from './support/members.ts';

const PEPPER = 'test-pepper-for-mcp-server';
const DAY_MS = 86_400_000;

let server: Server;
let url: URL;
let logs: McpLogEntry[] = [];

interface Ready {
  readonly seeded: SeededHousehold;
  /** Tokens by the name of their member. */
  readonly tokens: Record<string, { id: string; token: string }>;
}

async function readBody(req: McpRequest): Promise<unknown> {
  const chunks: Buffer[] = [];
  for await (const chunk of req) chunks.push(chunk as Buffer);
  const text = Buffer.concat(chunks).toString();
  return text === '' ? undefined : JSON.parse(text);
}

async function seedToken(
  seeded: SeededHousehold,
  name: string,
  overrides: Record<string, unknown> = {},
): Promise<{ id: string; token: string }> {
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
      ...overrides,
    });
  return { id, token };
}

/** A household with AI connections on and a token for each member. */
async function seedReady(): Promise<Ready> {
  const seeded = await seedHousehold({
    owner: { role: 'owner' },
    editor: { role: 'editor' },
    locked: { role: 'editor', writeLocked: true },
    viewer: { role: 'viewer' },
  });
  await householdDoc(seeded.hid).collection('settings').doc('integrations').set({ mcp_enabled: true });
  const tokens: Ready['tokens'] = {};
  for (const name of Object.keys(seeded.uids)) tokens[name] = await seedToken(seeded, name);
  return { seeded, tokens };
}

async function connect(token: string | undefined): Promise<Client> {
  const headers: Record<string, string> = token === undefined ? {} : { Authorization: `Bearer ${token}` };
  const client = new Client({ name: 'test-client', version: '1.0.0' });
  await client.connect(new StreamableHTTPClientTransport(url, { requestInit: { headers } }));
  return client;
}

async function post(authorization: string | undefined): Promise<Response> {
  return fetch(url, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Accept: 'application/json, text/event-stream',
      ...(authorization === undefined ? {} : { Authorization: authorization }),
    },
    body: JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'tools/list' }),
  });
}

async function call(token: string, name: string, args: Record<string, unknown> = {}): Promise<unknown> {
  const client = await connect(token);
  try {
    const result = await client.callTool({ name, arguments: args });
    const content = result.content as { type: string; text: string }[];
    const text = content[0]?.text ?? '';
    return result.isError === true ? { error: text } : JSON.parse(text);
  } finally {
    await client.close();
  }
}

function transactionData(overrides: Record<string, unknown>): Record<string, unknown> {
  return {
    kind: 'expense',
    amount: 50000,
    currency: 'VND',
    occurred_on: '2026-12-01',
    occurred_at: Timestamp.fromDate(new Date('2026-12-01T05:00:00Z')),
    account_id: 'acc-1',
    category_id: 'cat-1',
    note: '',
    tags: [],
    origin: 'normal',
    deleted_at: null,
    ...overrides,
  };
}

describe('mcp endpoint', () => {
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

  describe('authentication', () => {
    it('answers 401 with a challenge when there is no token', async () => {
      const response = await post(undefined);
      assert.equal(response.status, 401);
      assert.match(response.headers.get('www-authenticate') ?? '', /^Bearer/);
    });

    it('answers 401 for a wrong token, an expired one and a revoked one', async () => {
      const { seeded } = await seedReady();
      const expired = await seedToken(seeded, 'owner', { expires_at: Timestamp.fromMillis(Date.now() - 1000) });
      const revoked = await seedToken(seeded, 'owner', { revoked_at: Timestamp.now() });
      for (const header of [
        `Bearer ${MCP_TOKEN_PREFIX}not-a-real-token`,
        'Bearer something-else',
        'Basic abc',
        `Bearer ${expired.token}`,
        `Bearer ${revoked.token}`,
      ]) {
        const response = await post(header);
        assert.equal(response.status, 401, header);
        assert.match(response.headers.get('www-authenticate') ?? '', /invalid_token/);
      }
    });

    it('never logs the token', async () => {
      const { tokens } = await seedReady();
      await post('Bearer om_pat_wrong');
      await call(tokens.owner!.token, 'list_accounts');
      assert.ok(logs.length >= 2);
      assert.equal(JSON.stringify(logs).includes('om_pat_'), false);
    });
  });

  describe('standing is checked on every request', () => {
    async function refusedWith(token: string): Promise<number> {
      return (await post(`Bearer ${token}`)).status;
    }

    it('refuses a member who is no longer active', async () => {
      const { seeded, tokens } = await seedReady();
      assert.equal(await refusedWith(tokens.editor!.token), 200);
      await householdDoc(seeded.hid).collection('members').doc(seeded.uids.editor!).update({ status: 'left' });
      assert.equal(await refusedWith(tokens.editor!.token), 403);
    });

    it('refuses a member whose membership_id changed (rejoined)', async () => {
      const { seeded, tokens } = await seedReady();
      await householdDoc(seeded.hid).collection('members').doc(seeded.uids.editor!).update({ membership_id: uuidv7() });
      assert.equal(await refusedWith(tokens.editor!.token), 403);
    });

    it('refuses once the household is deleted', async () => {
      const { seeded, tokens } = await seedReady();
      await householdDoc(seeded.hid).update({ deleted_at: Timestamp.now() });
      assert.equal(await refusedWith(tokens.owner!.token), 403);
    });

    it('refuses a deleted account', async () => {
      const { seeded, tokens } = await seedReady();
      await getFirestore().collection('users').doc(seeded.uids.owner!).set({ deleted_at: Timestamp.now() });
      assert.equal(await refusedWith(tokens.owner!.token), 403);
    });

    it('refuses when the household switch is off', async () => {
      const { seeded, tokens } = await seedReady();
      await householdDoc(seeded.hid).collection('settings').doc('integrations').set({ mcp_enabled: false });
      assert.equal(await refusedWith(tokens.owner!.token), 403);
    });

    it('refuses when the service switch config/app.mcp_enabled is off', async () => {
      const { tokens } = await seedReady();
      const config = getFirestore().collection('config').doc('app');
      await config.set({ mcp_enabled: false }, { merge: true });
      try {
        assert.equal(await refusedWith(tokens.owner!.token), 403);
      } finally {
        await config.set({ mcp_enabled: true }, { merge: true });
      }
      assert.equal(await refusedWith(tokens.owner!.token), 200);
    });

    it('answers with a reason and the right log result', async () => {
      const { seeded, tokens } = await seedReady();
      await householdDoc(seeded.hid).collection('settings').doc('integrations').set({ mcp_enabled: false });
      const response = await post(`Bearer ${tokens.owner!.token}`);
      const body = (await response.json()) as { error: { message: string } };
      assert.match(body.error.message, /off for this household/);
      assert.equal(logs.at(-1)?.result, 'forbidden');
    });
  });

  describe('tools', () => {
    it('lists only the three read tools, for every role', async () => {
      const { tokens } = await seedReady();
      for (const name of ['owner', 'editor', 'locked', 'viewer']) {
        const client = await connect(tokens[name]!.token);
        const listed = await client.listTools();
        await client.close();
        assert.deepEqual(listed.tools.map((tool) => tool.name).sort(), [
          'list_accounts',
          'list_categories',
          'list_transactions',
        ]);
      }
    });

    it('list_accounts gives shared accounts and own private funds, without balances or others funds', async () => {
      const { seeded, tokens } = await seedReady();
      const house = householdDoc(seeded.hid);
      await house.collection('accounts').doc('acc-1').set({ name: 'Ví', type: 'cash', currency: 'VND', initial_balance: 999 });
      await house.collection('accounts').doc('acc-gone').set({ name: 'Cũ', type: 'cash', currency: 'VND', deleted_at: Timestamp.now() });
      const ownFund = house.collection('private').doc(seeded.membershipIds.editor!).collection('accounts');
      await ownFund.doc('fund-mine').set({ name: 'Quỹ của tôi', type: 'fund', currency: 'VND', initial_balance: 5 });
      const otherFund = house.collection('private').doc(seeded.membershipIds.owner!).collection('accounts');
      await otherFund.doc('fund-theirs').set({ name: 'Quỹ người khác', type: 'fund', currency: 'VND' });

      const result = (await call(tokens.editor!.token, 'list_accounts')) as { accounts: Record<string, unknown>[] };
      const ids = result.accounts.map((account) => account.id).sort();
      assert.deepEqual(ids, ['acc-1', 'fund-mine']);
      for (const account of result.accounts) {
        assert.equal('initial_balance' in account, false);
        assert.equal('balance' in account, false);
      }
      assert.equal(result.accounts.find((a) => a.id === 'fund-mine')?.scope, 'private');
    });

    it('list_categories gives live, visible categories with parents', async () => {
      const { seeded, tokens } = await seedReady();
      const categories = householdDoc(seeded.hid).collection('categories');
      await categories.doc('parent').set({ name: 'Ăn uống', kind: 'expense', parent_id: null, hidden: false });
      await categories.doc('child').set({ name: 'Cà phê', kind: 'expense', parent_id: 'parent', hidden: false });
      await categories.doc('hidden').set({ name: 'Điều chỉnh', kind: 'expense', hidden: true });
      await categories.doc('gone').set({ name: 'Đã xoá', kind: 'expense', deleted_at: Timestamp.now() });

      const result = (await call(tokens.viewer!.token, 'list_categories')) as {
        categories: { id: string; parent_id: string | null }[];
      };
      assert.deepEqual(result.categories.map((c) => c.id).sort(), ['child', 'parent']);
      assert.equal(result.categories.find((c) => c.id === 'child')?.parent_id, 'parent');
    });
  });

  describe('list_transactions', () => {
    async function seedBook(): Promise<Ready> {
      const ready = await seedReady();
      const { seeded } = ready;
      const house = householdDoc(seeded.hid);
      const shared = house.collection('transactions');
      await shared.doc('t-1').set(transactionData({ amount: 1000, occurred_on: '2026-12-01', note: 'chợ' }));
      await shared.doc('t-2').set(transactionData({ amount: 2000, occurred_on: '2026-12-03', kind: 'income', category_id: 'cat-2' }));
      await shared.doc('t-old').set(transactionData({ occurred_on: '2026-01-01' }));
      await shared.doc('t-del').set(transactionData({ occurred_on: '2026-12-02', deleted_at: Timestamp.now() }));
      await shared.doc('t-adj').set(transactionData({ occurred_on: '2026-12-02', origin: 'adjustment' }));
      await shared.doc('t-xfer-other').set(
        transactionData({
          kind: 'transfer',
          occurred_on: '2026-12-04',
          account_id: 'acc-1',
          to_account_id: `pf:${seeded.membershipIds.owner}`,
          category_id: null,
        }),
      );
      await shared.doc('t-xfer-mine').set(
        transactionData({
          kind: 'transfer',
          occurred_on: '2026-12-05',
          account_id: 'acc-1',
          to_account_id: `pf:${seeded.membershipIds.editor}`,
          category_id: null,
        }),
      );
      const mine = house.collection('private').doc(seeded.membershipIds.editor!).collection('transactions');
      await mine.doc('p-mine').set(transactionData({ amount: 7000, occurred_on: '2026-12-02', note: 'riêng của tôi' }));
      const theirs = house.collection('private').doc(seeded.membershipIds.owner!).collection('transactions');
      await theirs.doc('p-theirs').set(transactionData({ amount: 9000, occurred_on: '2026-12-02', note: 'bí mật' }));
      await house.collection('private').doc(seeded.membershipIds.owner!).collection('history').doc('h-1').set({ transaction_id: 'p-theirs' });
      return ready;
    }

    type Page = { transactions: Record<string, unknown>[]; next_cursor: string | null };

    it('gives shared and own private rows by occurred_on, and never another private zone', async () => {
      const { tokens } = await seedBook();
      const page = (await call(tokens.editor!.token, 'list_transactions', { from: '2026-12-01', to: '2026-12-31' })) as Page;
      assert.deepEqual(
        page.transactions.map((t) => t.id),
        ['t-1', 'p-mine', 't-2', 't-xfer-other', 't-xfer-mine'],
      );
      assert.equal(page.next_cursor, null);
      const first = page.transactions[0]!;
      assert.equal(first.amount, 1000);
      assert.equal(first.currency, 'VND');
      assert.equal(first.occurred_on, '2026-12-01');
      assert.equal(first.zone, 'shared');
      assert.equal(page.transactions[1]!.zone, 'private');
      assert.equal(JSON.stringify(page).includes('bí mật'), false);
    });

    it('labels the private fund of another member by name and reads nothing of their zone', async () => {
      const { tokens } = await seedBook();
      const page = (await call(tokens.editor!.token, 'list_transactions', { from: '2026-12-04', to: '2026-12-04' })) as Page;
      assert.equal(page.transactions.length, 1);
      const transfer = page.transactions[0]!;
      assert.match(String(transfer.to_account_label), /^Quỹ riêng của /);
      assert.equal(String(transfer.to_account_label).includes('Minh'), true);
    });

    it('does not show the private zone of the owner to the editor, and the reverse', async () => {
      const { tokens } = await seedBook();
      const owner = (await call(tokens.owner!.token, 'list_transactions', { from: '2026-12-02', to: '2026-12-02' })) as Page;
      assert.deepEqual(owner.transactions.map((t) => t.id), ['p-theirs']);
      const editor = (await call(tokens.editor!.token, 'list_transactions', { from: '2026-12-02', to: '2026-12-02' })) as Page;
      assert.deepEqual(editor.transactions.map((t) => t.id), ['p-mine']);
    });

    it('filters by kind, category and account', async () => {
      const { seeded, tokens } = await seedBook();
      const range = { from: '2026-12-01', to: '2026-12-31' };
      const income = (await call(tokens.editor!.token, 'list_transactions', { ...range, filter: { kind: 'income' } })) as Page;
      assert.deepEqual(income.transactions.map((t) => t.id), ['t-2']);
      const category = (await call(tokens.editor!.token, 'list_transactions', { ...range, filter: { category_id: 'cat-2' } })) as Page;
      assert.deepEqual(category.transactions.map((t) => t.id), ['t-2']);
      const alias = `pf:${seeded.membershipIds.editor}`;
      const account = (await call(tokens.editor!.token, 'list_transactions', { ...range, filter: { account_id: alias } })) as Page;
      assert.deepEqual(account.transactions.map((t) => t.id), ['t-xfer-mine']);
    });

    it('rejects a bad or too long range with a tool error', async () => {
      const { tokens } = await seedReady();
      for (const range of [
        { from: '2026-12-31', to: '2026-12-01' },
        { from: '2026-01-01', to: '2027-01-02' },
        { from: '2026/01/01', to: '2026-02-01' },
        { from: '2026-02-30', to: '2026-03-01' },
      ]) {
        const result = (await call(tokens.owner!.token, 'list_transactions', range)) as { error?: string };
        assert.ok(result.error !== undefined, JSON.stringify(range));
      }
    });

    it('accepts exactly 366 days', async () => {
      const { tokens } = await seedReady();
      const result = (await call(tokens.owner!.token, 'list_transactions', { from: '2026-01-01', to: '2027-01-01' })) as Page;
      assert.deepEqual(result.transactions, []);
    });

    it('pages at 500 rows with a cursor', async () => {
      const { seeded, tokens } = await seedReady();
      const shared = householdDoc(seeded.hid).collection('transactions');
      const mine = householdDoc(seeded.hid).collection('private').doc(seeded.membershipIds.owner!).collection('transactions');
      for (let start = 0; start < 600; start += 300) {
        const batch = getFirestore().batch();
        for (let i = start; i < start + 300; i++) {
          const ref = (i % 2 === 0 ? shared : mine).doc(`row-${String(i).padStart(4, '0')}`);
          batch.set(ref, transactionData({ occurred_on: '2026-11-15' }));
        }
        await batch.commit();
      }
      const first = (await call(tokens.owner!.token, 'list_transactions', { from: '2026-11-01', to: '2026-11-30' })) as Page;
      assert.equal(first.transactions.length, 500);
      assert.ok(first.next_cursor !== null);
      const second = (await call(tokens.owner!.token, 'list_transactions', {
        from: '2026-11-01',
        to: '2026-11-30',
        cursor: first.next_cursor,
      })) as Page;
      assert.equal(second.transactions.length, 100);
      assert.equal(second.next_cursor, null);
      const ids = [...first.transactions, ...second.transactions].map((t) => t.id);
      assert.equal(new Set(ids).size, 600);
      assert.deepEqual(ids, [...ids].sort());
    });
  });

  describe('list_transactions in one big zone', () => {
    type BigPage = { transactions: { id: string }[]; next_cursor: string | null };

    async function seedBig(rows: number, rare: ReadonlySet<number>): Promise<Ready> {
      const ready = await seedReady();
      const shared = householdDoc(ready.seeded.hid).collection('transactions');
      for (let start = 0; start < rows; start += 300) {
        const batch = getFirestore().batch();
        for (let i = start; i < Math.min(rows, start + 300); i++) {
          batch.set(
            shared.doc(`big-${String(i).padStart(5, '0')}`),
            transactionData({ occurred_on: '2026-10-10', category_id: rare.has(i) ? 'cat-rare' : 'cat-bulk' }),
          );
        }
        await batch.commit();
      }
      return ready;
    }

    it('gives every row once across pages when one zone is over a page', async () => {
      const { tokens } = await seedBig(1100, new Set());
      const range = { from: '2026-10-01', to: '2026-10-31' };
      const seen: string[] = [];
      let cursor: string | null = null;
      for (let guard = 0; guard < 5; guard++) {
        const page = (await call(tokens.owner!.token, 'list_transactions', {
          ...range,
          ...(cursor === null ? {} : { cursor }),
        })) as BigPage;
        seen.push(...page.transactions.map((t) => t.id));
        cursor = page.next_cursor;
        if (cursor === null) break;
      }
      assert.equal(seen.length, 1100);
      assert.equal(new Set(seen).size, 1100);
      assert.deepEqual(seen, [...seen].sort());
    });

    it('finds the few rows a filter keeps across several rounds', async () => {
      const { tokens } = await seedBig(1100, new Set([10, 600, 1050]));
      const page = (await call(tokens.owner!.token, 'list_transactions', {
        from: '2026-10-01',
        to: '2026-10-31',
        filter: { category_id: 'cat-rare' },
      })) as BigPage;
      assert.deepEqual(page.transactions.map((t) => t.id), ['big-00010', 'big-00600', 'big-01050']);
      assert.equal(page.next_cursor, null);
    });
  });

  describe('rate limit', () => {
    it('refuses calls over the limit from config/app, and counts per token', async () => {
      const { tokens } = await seedReady();
      const config = getFirestore().collection('config').doc('app');
      await config.set({ mcp_rate_limit_per_minute: 3 }, { merge: true });
      try {
        const statuses: number[] = [];
        for (let i = 0; i < 4; i++) statuses.push((await post(`Bearer ${tokens.owner!.token}`)).status);
        assert.deepEqual(statuses, [200, 200, 200, 429]);
        assert.equal((await post(`Bearer ${tokens.editor!.token}`)).status, 200);
        assert.equal(logs.some((entry) => entry.result === 'rate_limited'), true);
      } finally {
        await config.update({ mcp_rate_limit_per_minute: FieldValue.delete() });
      }
    });

    it('allows 60 calls a minute by default', async () => {
      const { tokens } = await seedReady();
      const tokenId = tokens.owner!.id;
      const now = Math.floor(Date.now() / 60_000);
      await getFirestore().collection(MCP_TOKENS_COLLECTION).doc(tokenId).update({ rate_window: now, rate_count: 59 });
      assert.equal((await post(`Bearer ${tokens.owner!.token}`)).status, 200);
      const next = await post(`Bearer ${tokens.owner!.token}`);
      // Right at a minute boundary the window may have moved on.
      assert.ok(next.status === 429 || Math.floor(Date.now() / 60_000) !== now);
    });
  });

  describe('logs', () => {
    it('log token_id, tool, row count, result and time only', async () => {
      const { seeded, tokens } = await seedReady();
      await householdDoc(seeded.hid).collection('accounts').doc('acc-1').set({ name: 'Ví Bí Mật', type: 'cash', currency: 'VND' });
      await householdDoc(seeded.hid).collection('transactions').doc('t-1').set(transactionData({ note: 'ghi chú riêng', amount: 123456 }));
      await call(tokens.owner!.token, 'list_accounts');
      await call(tokens.owner!.token, 'list_transactions', { from: '2026-12-01', to: '2026-12-31' });

      const toolLogs = logs.filter((entry) => entry.message === 'mcp_tool_call');
      assert.deepEqual(toolLogs.map((entry) => entry.tool), ['list_accounts', 'list_transactions']);
      assert.deepEqual(toolLogs.map((entry) => entry.row_count), [1, 1]);
      for (const entry of toolLogs) {
        assert.equal(entry.token_id, tokens.owner!.id);
        assert.equal(entry.result, 'ok');
        assert.equal(typeof entry.duration_ms, 'number');
      }
      const text = JSON.stringify(logs);
      for (const secret of ['Ví Bí Mật', 'ghi chú riêng', '123456', 'Minh']) {
        assert.equal(text.includes(secret), false, secret);
      }
    });
  });

  it('answers 405 to GET on a valid token (no sessions)', async () => {
    const { tokens } = await seedReady();
    const response = await fetch(url, { headers: { Authorization: `Bearer ${tokens.owner!.token}` } });
    assert.equal(response.status, 405);
  });
});
