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
    it('lists the three read tools for every role, and the propose tools only for who may record', async () => {
      const { tokens } = await seedReady();
      const read = ['list_accounts', 'list_categories', 'list_transactions'];
      const propose = ['propose_delete', 'propose_edit', 'propose_transaction'];
      for (const [name, expected] of [
        ['owner', [...read, ...propose]],
        ['editor', [...read, ...propose]],
        ['locked', read],
        ['viewer', read],
      ] as const) {
        const client = await connect(tokens[name]!.token);
        const listed = await client.listTools();
        await client.close();
        assert.deepEqual(listed.tools.map((tool) => tool.name).sort(), [...expected].sort(), name);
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

    it('gold accounts and transactions carry currency_label and unit; private gold types only for their owner (Story 16.1)', async () => {
      const { seeded, tokens } = await seedReady();
      const house = householdDoc(seeded.hid);
      const sjc = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';
      const mine = 'XAU-GRAM-018f1b6e-7c3a-7d2b-9a4e-0123456789ac';
      const theirs = 'XAU-LUONG-018f1b6e-7c3a-7d2b-9a4e-0123456789ad';
      const gold = (label: string, unit: string) => ({
        kind: 'gold',
        label,
        unit,
        fx_to_main: '7000000',
        rate_source: 'manual',
        server_updated_at: Timestamp.now(),
      });
      await house.collection('currencies').doc(sjc).set(gold('SJC', 'chi'));
      await house.collection('currencies').doc('USD').set({ fx_to_main: '25000' });
      const zone = (name: string) => house.collection('private').doc(seeded.membershipIds[name]!);
      await zone('editor').collection('currencies').doc(mine).set(gold('Vàng riêng', 'gram'));
      await zone('owner').collection('currencies').doc(theirs).set(gold('Của chủ hộ', 'luong'));
      await house.collection('accounts').doc('acc-gold').set({ name: 'Vàng', type: 'gold', currency: sjc });
      await house.collection('accounts').doc('acc-1').set({ name: 'Ví', type: 'cash', currency: 'VND' });
      await zone('editor').collection('accounts').doc('fund-gold').set({ name: 'Quỹ vàng', type: 'fund', currency: mine });
      await house
        .collection('transactions')
        .doc('t-gold')
        .set(transactionData({ amount: 125, currency: sjc, account_id: 'acc-gold', fx_to_main: '7000000' }));
      await house
        .collection('transactions')
        .doc('t-buy')
        .set(
          transactionData({
            kind: 'transfer',
            amount: 7000000,
            account_id: 'acc-1',
            to_account_id: 'acc-gold',
            to_amount: 100,
            to_currency: sjc,
            category_id: null,
          }),
        );

      const accounts = (await call(tokens.editor!.token, 'list_accounts')) as { accounts: Record<string, unknown>[] };
      const byId = (id: string) => accounts.accounts.find((a) => a.id === id);
      assert.equal(byId('acc-gold')?.currency, sjc);
      assert.equal(byId('acc-gold')?.currency_label, 'SJC');
      assert.equal(byId('acc-gold')?.unit, 'chi');
      assert.equal(byId('fund-gold')?.currency_label, 'Vàng riêng');
      assert.equal(byId('fund-gold')?.unit, 'gram');
      assert.equal(byId('acc-1')?.currency_label, null);
      assert.equal(byId('acc-1')?.unit, null);

      const list = (await call(tokens.editor!.token, 'list_transactions', { from: '2026-12-01', to: '2026-12-31' })) as {
        transactions: Record<string, unknown>[];
      };
      const gt = list.transactions.find((t) => t.id === 't-gold');
      assert.equal(gt?.currency_label, 'SJC');
      assert.equal(gt?.unit, 'chi');
      assert.equal(gt?.amount, 125);
      const buy = list.transactions.find((t) => t.id === 't-buy');
      assert.equal(buy?.to_currency_label, 'SJC');
      assert.equal(buy?.to_unit, 'chi');

      // The owner never sees the editor's private gold type, nor the editor the owner's.
      const owner = (await call(tokens.owner!.token, 'list_accounts')) as { accounts: Record<string, unknown>[] };
      assert.equal(owner.accounts.some((a) => a.id === 'fund-gold'), false);
      await zone('owner').collection('accounts').doc('fund-owner-gold').set({ name: 'Q', type: 'fund', currency: mine });
      const again = (await call(tokens.owner!.token, 'list_accounts')) as { accounts: Record<string, unknown>[] };
      assert.equal(again.accounts.find((a) => a.id === 'fund-owner-gold')?.currency_label, null);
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
      assert.match(String(transfer.to_account_label), /^Tài khoản riêng của /);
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

  describe('propose tools (Story 14.3)', () => {
    interface Book {
      readonly ready: Ready;
      readonly house: ReturnType<typeof householdDoc>;
      readonly zone: (name: string) => ReturnType<typeof householdDoc>;
    }

    /** A household with accounts and categories. */
    async function seedBook(): Promise<Book> {
      const ready = await seedReady();
      const { seeded } = ready;
      const house = householdDoc(seeded.hid);
      const zone = (name: string) => house.collection('private').doc(seeded.membershipIds[name]!);
      const accounts = house.collection('accounts');
      await accounts.doc('acc-1').set({ name: 'Ví', type: 'cash', currency: 'VND' });
      await accounts.doc('acc-2').set({ name: 'Bank', type: 'bank', currency: 'VND' });
      await accounts.doc('acc-usd').set({ name: 'USD', type: 'cash', currency: 'USD' });
      await accounts.doc('acc-hidden').set({ name: 'Ẩn', type: 'cash', currency: 'VND', hidden: true });
      await accounts.doc('acc-gone').set({ name: 'Xoá', type: 'cash', currency: 'VND', deleted_at: Timestamp.now() });
      await zone('editor').collection('accounts').doc('fund-mine').set({ name: 'Quỹ', type: 'fund', currency: 'VND' });
      await zone('owner').collection('accounts').doc('fund-theirs').set({ name: 'Quỹ khác', type: 'fund', currency: 'VND' });
      const categories = house.collection('categories');
      await categories.doc('cat-exp').set({ name: 'Ăn', kind: 'expense', parent_id: null, hidden: false });
      await categories.doc('cat-inc').set({ name: 'Lương', kind: 'income', parent_id: null, hidden: false });
      await categories.doc('cat-hidden').set({ name: 'Ẩn', kind: 'expense', hidden: true });
      return { ready, house, zone };
    }

    const proposalsOf = async (book: Book, name: string) =>
      (await book.zone(name).collection('proposals').get()).docs.map((doc) => doc.data());

    async function refused(token: string, tool: string, args: Record<string, unknown>, pattern: RegExp): Promise<void> {
      const result = (await call(token, tool, args)) as { error?: string };
      assert.match(result.error ?? 'no error', pattern, JSON.stringify(args));
    }

    /** Calls [tool] once per case on one connection (a new one per call would hit the rate limit). */
    async function refusedAll(token: string, tool: string, cases: [Record<string, unknown>, RegExp][]): Promise<void> {
      const client = await connect(token);
      try {
        for (const [args, pattern] of cases) {
          const result = await client.callTool({ name: tool, arguments: args });
          const text = (result.content as { text: string }[])[0]?.text ?? '';
          assert.equal(result.isError, true, JSON.stringify(args));
          assert.match(text, pattern, JSON.stringify(args));
        }
      } finally {
        await client.close();
      }
    }

    const expense = { kind: 'expense', amount: 45000, account_id: 'acc-1', category_id: 'cat-exp', occurred_on: '2026-12-05' };

    it('stores a valid proposal as pending, writes no transaction and one audit row without data', async () => {
      const book = await seedBook();
      const { tokens, seeded } = book.ready;
      const before = Date.now();
      const receipt = (await call(tokens.editor!.token, 'propose_transaction', {
        ...expense,
        time: '08:30',
        note: 'phở bò riêng tư',
      })) as { proposal_id: string; status: string; message: string };
      assert.equal(receipt.status, 'pending');
      assert.match(receipt.message, /chờ xác nhận trong app/);

      const stored = (await book.zone('editor').collection('proposals').doc(receipt.proposal_id).get()).data()!;
      assert.equal(stored.action, 'create');
      assert.equal(stored.status, 'pending');
      assert.equal(stored.target_id, null);
      assert.equal(stored.base_edited_at, null);
      assert.equal(stored.resolved_at, null);
      assert.equal(stored.token_id, tokens.editor!.id);
      assert.deepEqual(stored.payload, {
        kind: 'expense',
        amount: 45000,
        account_id: 'acc-1',
        to_account_id: null,
        category_id: 'cat-exp',
        occurred_on: '2026-12-05',
        occurred_time: '08:30',
        note: 'phở bò riêng tư',
        currency: 'VND',
      });
      const lifetime = (stored.expires_at as Timestamp).toMillis() - (stored.created_at as Timestamp).toMillis();
      assert.equal(lifetime, 7 * DAY_MS);
      assert.ok((stored.created_at as Timestamp).toMillis() >= before - 1000);

      assert.equal((await book.house.collection('transactions').get()).size, 0);
      assert.equal((await book.zone('editor').collection('transactions').get()).size, 0);
      assert.equal((await proposalsOf(book, 'owner')).length, 0);

      const audit = await getFirestore().collection('audit_log').where('target_ids', 'array-contains', receipt.proposal_id).get();
      assert.equal(audit.size, 1);
      const row = audit.docs[0]!.data();
      assert.equal(row.command, 'propose_transaction');
      assert.equal(row.uid, seeded.uids.editor);
      assert.deepEqual(row.target_ids, [receipt.proposal_id, tokens.editor!.id]);
      // Ids and timestamps are random digits that can contain '45000' by chance, so leave them out.
      const withoutNoise = (_key: string, value: unknown) =>
        value instanceof Timestamp || (typeof value === 'string' && /^[0-9a-f]{8}-[0-9a-f-]{27}$/i.test(value)) ? undefined : value;
      const text = JSON.stringify(row, withoutNoise) + JSON.stringify(logs, withoutNoise);
      for (const secret of ['45000', 'phở bò', 'Ví']) assert.equal(text.includes(secret), false, secret);
    });

    it('stores the AI app name of the token, and null when the token has none', async () => {
      const book = await seedBook();
      const named = await seedToken(book.ready.seeded, 'editor', { client_name: 'Claude Desktop' });
      const first = (await call(named.token, 'propose_transaction', expense)) as { proposal_id: string };
      const second = (await call(book.ready.tokens.editor!.token, 'propose_transaction', expense)) as { proposal_id: string };
      const proposals = book.zone('editor').collection('proposals');
      assert.equal((await proposals.doc(first.proposal_id).get()).get('client_name'), 'Claude Desktop');
      assert.equal((await proposals.doc(second.proposal_id).get()).get('client_name'), null);
    });

    it('takes the pending limit from config/app.mcp_max_pending_proposals', async () => {
      const book = await seedBook();
      const config = getFirestore().collection('config').doc('app');
      await config.set({ mcp_max_pending_proposals: 2 }, { merge: true });
      try {
        const token = book.ready.tokens.owner!.token;
        await call(token, 'propose_transaction', expense);
        await call(token, 'propose_transaction', expense);
        await refused(token, 'propose_transaction', expense, /already 2 proposals/);
        await config.set({ mcp_max_pending_proposals: 0 }, { merge: true });
        const receipt = (await call(token, 'propose_transaction', expense)) as { status?: string };
        assert.equal(receipt.status, 'pending');
      } finally {
        await config.update({ mcp_max_pending_proposals: FieldValue.delete() });
      }
    });

    it('accepts an income, a transfer and a use of the own private fund', async () => {
      const book = await seedBook();
      const { tokens } = book.ready;
      await call(tokens.owner!.token, 'propose_transaction', {
        kind: 'income',
        amount: 9000000,
        account_id: 'acc-1',
        category_id: 'cat-inc',
        occurred_on: '2026-12-01',
      });
      await call(tokens.editor!.token, 'propose_transaction', {
        kind: 'transfer',
        amount: 100000,
        account_id: 'acc-1',
        to_account_id: 'fund-mine',
        occurred_on: '2026-12-02',
      });
      await call(tokens.editor!.token, 'propose_transaction', { ...expense, account_id: 'fund-mine', category_id: undefined });
      assert.equal((await proposalsOf(book, 'owner')).length, 1);
      assert.equal((await proposalsOf(book, 'editor')).length, 2);
    });

    it('refuses a proposal that carries gold (Story 16.1)', async () => {
      const book = await seedBook();
      const sjc = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';
      await book.house.collection('accounts').doc('acc-gold').set({ name: 'Vàng', type: 'gold', currency: sjc });
      const token = book.ready.tokens.editor!.token;
      const cases: [Record<string, unknown>, RegExp][] = [
        [{ ...expense, account_id: 'acc-gold' }, /proposals cannot carry gold/],
        [
          { kind: 'transfer', amount: 1, account_id: 'acc-1', to_account_id: 'acc-gold', occurred_on: '2026-12-01' },
          /proposals cannot carry gold/,
        ],
      ];
      await refusedAll(token, 'propose_transaction', cases);
      assert.equal((await proposalsOf(book, 'editor')).length, 0);
    });

    it('refuses what the app would not save, and stores nothing', async () => {
      const book = await seedBook();
      const token = book.ready.tokens.editor!.token;
      const transfer = { kind: 'transfer', amount: 1, account_id: 'acc-1', to_account_id: 'acc-2', occurred_on: '2026-12-01' };
      const cases: [Record<string, unknown>, RegExp][] = [
        [{ ...expense, account_id: 'nope' }, /not one of your accounts/],
        [{ ...expense, account_id: 'fund-theirs' }, /not one of your accounts/],
        [{ ...expense, account_id: 'pf:someone' }, /ID from list_accounts/],
        [{ ...expense, account_id: 'acc-gone' }, /not one of your accounts/],
        [{ ...expense, account_id: 'acc-hidden' }, /hidden/],
        [{ ...expense, amount: 0 }, /non-zero integer/],
        [{ ...expense, amount: 10.5 }, /non-zero integer/],
        [{ ...expense, category_id: 'cat-inc' }, /income category/],
        [{ ...expense, category_id: 'cat-hidden' }, /not a category you can use/],
        [{ ...expense, category_id: 'nope' }, /not a category you can use/],
        [{ ...expense, to_account_id: 'acc-2' }, /Only a transfer/],
        [{ ...expense, kind: 'adjustment' }, /not supported/],
        [{ ...expense, occurred_on: '2026-13-40' }, /YYYY-MM-DD/],
        [{ ...expense, time: '25:00' }, /HH:MM/],
        [{ ...expense, note: 'x'.repeat(1001) }, /at most 1000/],
        [{ ...transfer, to_account_id: undefined }, /needs to_account_id/],
        [{ ...transfer, amount: -1 }, /above zero/],
        [{ ...transfer, to_account_id: 'acc-1' }, /two different/],
        [{ ...transfer, category_id: 'cat-exp' }, /no category/],
        [{ ...transfer, to_account_id: 'acc-usd' }, /different currencies/],
        [{ ...transfer, to_account_id: 'fund-theirs' }, /not one of your accounts/],
      ];
      await refusedAll(token, 'propose_transaction', cases);
      assert.equal((await proposalsOf(book, 'editor')).length, 0);
    });

    it('says the first version does not support fees, installments, recurring, splits, photos or adjustments', async () => {
      const book = await seedBook();
      const token = book.ready.tokens.owner!.token;
      for (const field of ['fee', 'installment', 'recurring', 'splits', 'photos', 'attachments', 'balance_adjustment']) {
        await refused(token, 'propose_transaction', { ...expense, [field]: 1 }, /not supported in this version/);
      }
      await refused(token, 'propose_edit', { target_id: 't-1', changes: { fee: 5 } }, /not supported in this version/);
      assert.equal((await proposalsOf(book, 'owner')).length, 0);
    });

    it('refuses a role that cannot record: the tools are not there', async () => {
      const book = await seedBook();
      for (const name of ['locked', 'viewer']) {
        const result = (await call(book.ready.tokens[name]!.token, 'propose_transaction', expense)) as { error?: string };
        assert.ok(result.error !== undefined, name);
        assert.equal((await proposalsOf(book, name)).length, 0);
      }
    });

    it('refuses a new proposal when 100 are pending, and takes one again after one is resolved', async () => {
      const book = await seedBook();
      const zone = book.zone('owner').collection('proposals');
      const batch = getFirestore().batch();
      for (let i = 0; i < 100; i++) batch.set(zone.doc(`p-${i}`), { status: 'pending', expires_at: Timestamp.now() });
      await batch.commit();
      const token = book.ready.tokens.owner!.token;
      await refused(token, 'propose_transaction', expense, /already 100 proposals/);
      await zone.doc('p-0').update({ status: 'dismissed' });
      const receipt = (await call(token, 'propose_transaction', expense)) as { status?: string };
      assert.equal(receipt.status, 'pending');
    });

    describe('edit and delete', () => {
      async function seedTargets(book: Book): Promise<void> {
        const { seeded } = book.ready;
        const edited = Timestamp.fromMillis(1_700_000_000_000);
        const shared = book.house.collection('transactions');
        await shared.doc('t-1').set(transactionData({ edited_at: edited, created_by: seeded.uids.owner }));
        await shared.doc('t-gone').set(transactionData({ deleted_at: Timestamp.now() }));
        await shared.doc('t-moved').set({ id: 't-moved', moved: true, deleted_at: Timestamp.now() });
        await shared.doc('t-adj').set(transactionData({ origin: 'adjustment' }));
        await shared.doc('t-fee').set(transactionData({ origin: 'fee' }));
        await shared.doc('t-usd').set(
          transactionData({ kind: 'transfer', category_id: null, to_account_id: 'acc-usd', to_currency: 'USD', to_amount: 5 }),
        );
        // A transfer by the owner into the owner's private fund: the editor holds neither side.
        await shared.doc('t-other-fund').set(
          transactionData({
            kind: 'transfer',
            category_id: null,
            to_account_id: `pf:${seeded.membershipIds.owner}`,
            created_by: seeded.uids.owner,
          }),
        );
        // A transfer by the owner into the editor's fund: the editor holds the destination.
        await shared.doc('t-my-fund').set(
          transactionData({
            kind: 'transfer',
            category_id: null,
            to_account_id: `pf:${seeded.membershipIds.editor}`,
            created_by: seeded.uids.owner,
          }),
        );
        await book.zone('editor').collection('transactions').doc('t-private').set(transactionData({ account_id: 'fund-mine', edited_at: edited }));
        await book.zone('owner').collection('transactions').doc('t-owner-private').set(transactionData({ account_id: 'fund-theirs' }));
      }

      it('stores an edit with only the changed fields and the base edited_at', async () => {
        const book = await seedBook();
        await seedTargets(book);
        const token = book.ready.tokens.editor!.token;
        const receipt = (await call(token, 'propose_edit', {
          target_id: 't-1',
          changes: { amount: 60000, note: 'sửa', category_id: null, time: '09:15' },
        })) as { proposal_id: string };
        const stored = (await book.zone('editor').collection('proposals').doc(receipt.proposal_id).get()).data()!;
        assert.equal(stored.action, 'edit');
        assert.equal(stored.target_id, 't-1');
        assert.equal(stored.target_zone, 'shared');
        assert.equal((stored.base_edited_at as Timestamp).toMillis(), 1_700_000_000_000);
        assert.deepEqual(stored.payload, { amount: 60000, category_id: null, occurred_time: '09:15', note: 'sửa' });
        // The transaction itself is untouched.
        assert.equal((await book.house.collection('transactions').doc('t-1').get()).get('amount'), 50000);

        const other = (await call(token, 'propose_edit', { target_id: 't-1', changes: { account_id: 'acc-usd' } })) as {
          proposal_id: string;
        };
        const otherDoc = (await book.zone('editor').collection('proposals').doc(other.proposal_id).get()).data()!;
        assert.deepEqual(otherDoc.payload, { account_id: 'acc-usd', currency: 'USD' });

        const own = (await call(token, 'propose_edit', { target_id: 't-private', changes: { time: null, note: 'quỹ' } })) as {
          proposal_id: string;
        };
        const ownDoc = (await book.zone('editor').collection('proposals').doc(own.proposal_id).get()).data()!;
        assert.equal(ownDoc.target_zone, 'private');
        assert.deepEqual(ownDoc.payload, { occurred_time: null, note: 'quỹ' });
      });

      it('lets the holder of a private fund side change a transfer into it', async () => {
        const book = await seedBook();
        await seedTargets(book);
        const result = (await call(book.ready.tokens.editor!.token, 'propose_edit', {
          target_id: 't-my-fund',
          changes: { amount: 7 },
        })) as { status?: string };
        assert.equal(result.status, 'pending');
      });

      it('refuses an edit the app would not allow', async () => {
        const book = await seedBook();
        await seedTargets(book);
        const token = book.ready.tokens.editor!.token;
        const cases: [string, Record<string, unknown>, RegExp][] = [
          ['missing', { note: 'x' }, /no such transaction/],
          ['t-gone', { note: 'x' }, /no such transaction/],
          ['t-owner-private', { note: 'x' }, /no such transaction/],
          ['t-adj', { note: 'x' }, /adjustments and transfer fees/],
          ['t-fee', { note: 'x' }, /adjustments and transfer fees/],
          ['t-usd', { amount: 6 }, /between currencies/],
          ['t-other-fund', { note: 'x' }, /not allowed to change/],
          ['t-my-fund', { account_id: 'acc-2' }, /private fund cannot be changed/],
          ['t-moved', { note: 'x' }, /no such transaction/],
          ['t-private', { account_id: 'acc-1' }, /same place/],
          ['t-1', { account_id: 'fund-mine' }, /same place/],
          ['t-1', {}, /at least one field/],
          ['t-1', { amount: 0 }, /non-zero integer/],
          ['t-1', { category_id: 'cat-inc' }, /income category/],
          ['t-1', { account_id: 'acc-hidden' }, /hidden/],
          ['t-1', { to_account_id: 'acc-2' }, /Only a transfer/],
          ['t-1', { occurred_on: 'tomorrow' }, /YYYY-MM-DD/],
        ];
        await refusedAll(
          token,
          'propose_edit',
          cases.map(([target, changes, pattern]) => [{ target_id: target, changes }, pattern]),
        );
        assert.equal((await proposalsOf(book, 'editor')).length, 0);
      });

      it('stores a delete with the base edited_at, and refuses the same targets', async () => {
        const book = await seedBook();
        await seedTargets(book);
        const token = book.ready.tokens.editor!.token;
        const receipt = (await call(token, 'propose_delete', { target_id: 't-1' })) as { proposal_id: string };
        const stored = (await book.zone('editor').collection('proposals').doc(receipt.proposal_id).get()).data()!;
        assert.equal(stored.action, 'delete');
        assert.equal(stored.target_id, 't-1');
        assert.deepEqual(stored.payload, {});
        assert.equal((stored.base_edited_at as Timestamp).toMillis(), 1_700_000_000_000);
        assert.equal((await book.house.collection('transactions').doc('t-1').get()).exists, true);
        for (const target of ['missing', 't-gone', 't-owner-private']) {
          await refused(token, 'propose_delete', { target_id: target }, /no such transaction/);
        }
        await refused(token, 'propose_delete', { target_id: 't-other-fund' }, /not allowed to change/);
        await refused(token, 'propose_delete', { target_id: 't-adj' }, /adjustments and transfer fees/);
        assert.equal((await proposalsOf(book, 'editor')).length, 1);
      });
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
