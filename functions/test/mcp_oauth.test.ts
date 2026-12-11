// Tests of the OAuth connection from claude.ai (Story 14.5): the `mcp`
// function's OAuth endpoints run behind a local HTTP server like in
// production (the body is parsed before the router, as the Functions host
// does), and the browser step is replaced by calling the
// `approveMcpAuthorization` handler on the Firestore Emulator. Every test seeds
// its own household and uids (support/members.ts).
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { createHash, randomBytes } from 'node:crypto';
import { createServer, type Server } from 'node:http';
import type { AddressInfo } from 'node:net';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { auth, type OAuthClientProvider } from '@modelcontextprotocol/sdk/client/auth.js';
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js';
import type {
  OAuthClientInformationMixed,
  OAuthClientMetadata,
  OAuthTokens,
} from '@modelcontextprotocol/sdk/shared/auth.js';
import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp, type DocumentData } from 'firebase-admin/firestore';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { commandLog, type CommandLogEntry } from '../src/command/logger.ts';
import { deleteAccount } from '../src/commands/delete_account.ts';
import { deleteHousehold } from '../src/commands/delete_household.ts';
import { leaveHousehold } from '../src/commands/leave_household.ts';
import {
  approveMcpAuthorization,
  cleanupMcpOAuthRecords,
  describeMcpAuthorization,
  parseApproveMcpAuthorizationRequest,
} from '../src/commands/mcp_authorization.ts';
import {
  hashMcpToken,
  MCP_OAUTH_CLIENTS_COLLECTION,
  MCP_OAUTH_CODES_COLLECTION,
  MCP_OAUTH_GRANTS_COLLECTION,
  MCP_OAUTH_REQUESTS_COLLECTION,
} from '../src/commands/mcp_token_store.ts';
import { listMcpTokens, revokeMcpToken } from '../src/commands/mcp_tokens.ts';
import { removeMember } from '../src/commands/remove_member.ts';
import { authenticateMcpRequest } from '../src/mcp/auth.ts';
import { mcpLog, type McpLogEntry } from '../src/mcp/log.ts';
import { handleHttpRequest } from '../src/mcp/oauth_app.ts';
import type { McpRequest } from '../src/mcp/handler.ts';
import { auditRowsOf, householdDoc, request, seedHousehold, type SeededHousehold } from './support/members.ts';

const PEPPER = 'test-pepper-for-mcp-oauth';
process.env.MCP_TOKEN_PEPPER = PEPPER;

const WEB_ORIGIN = 'https://app.example.test';
const REDIRECT = 'https://claude.example.test/callback';
const CLIENT_NAME = 'Claude Test';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callApprove = testEnv.wrap(approveMcpAuthorization);
const callDescribe = testEnv.wrap(describeMcpAuthorization);
const callList = testEnv.wrap(listMcpTokens);
const callRevoke = testEnv.wrap(revokeMcpToken);
const callLeave = testEnv.wrap(leaveHousehold);
const callRemove = testEnv.wrap(removeMember);
const callDeleteHousehold = testEnv.wrap(deleteHousehold);
const callDeleteAccount = testEnv.wrap(deleteAccount);

let server: Server;
let origin: string;
let logs: McpLogEntry[] = [];
let commandLogs: CommandLogEntry[] = [];

async function readBody(req: McpRequest): Promise<unknown> {
  const chunks: Buffer[] = [];
  for await (const chunk of req) chunks.push(chunk as Buffer);
  const text = Buffer.concat(chunks).toString();
  if (text === '') return undefined;
  const type = req.headers['content-type'] ?? '';
  if (type.includes('application/json')) return JSON.parse(text);
  if (type.includes('application/x-www-form-urlencoded')) return Object.fromEntries(new URLSearchParams(text));
  return text;
}

function minutesAgo(minutes: number): number {
  return Math.floor(Date.now() / 1000) - minutes * 60;
}

async function setConsent(uid: string): Promise<void> {
  const id = uuidv7();
  await getFirestore().collection('consents').doc(id).set({
    id,
    uid,
    purpose: 'mcp',
    accepted: true,
    policy_version: 1,
    server_time: Timestamp.now(),
  });
}

/** A household with AI connections on and a consenting member of each role. */
async function seedReady(): Promise<SeededHousehold> {
  const seeded = await seedHousehold({
    owner: { role: 'owner' },
    editor: { role: 'editor' },
    viewer: { role: 'viewer' },
  });
  await householdDoc(seeded.hid).collection('settings').doc('integrations').set({ mcp_enabled: true });
  for (const uid of Object.values(seeded.uids)) await setConsent(uid);
  return seeded;
}

async function setWebOrigin(value: string | null): Promise<void> {
  await getFirestore()
    .collection('config')
    .doc('app')
    .set(value === null ? {} : { web_origin: value }, { merge: true });
  if (value === null) await getFirestore().collection('config').doc('app').update({ web_origin: null });
}

function pkce(): { verifier: string; challenge: string } {
  const verifier = randomBytes(32).toString('base64url');
  return { verifier, challenge: createHash('sha256').update(verifier).digest('base64url') };
}

async function post(path: string, body: Record<string, string> | Record<string, unknown>, json = false): Promise<Response> {
  return fetch(`${origin}${path}`, {
    method: 'POST',
    headers: { 'Content-Type': json ? 'application/json' : 'application/x-www-form-urlencoded' },
    body: json ? JSON.stringify(body) : new URLSearchParams(body as Record<string, string>).toString(),
  });
}

async function register(redirectUris: string[] = [REDIRECT], name: string | undefined = CLIENT_NAME): Promise<string> {
  const response = await post(
    '/register',
    {
      redirect_uris: redirectUris,
      token_endpoint_auth_method: 'none',
      grant_types: ['authorization_code', 'refresh_token'],
      response_types: ['code'],
      ...(name === undefined ? {} : { client_name: name }),
    },
    true,
  );
  assert.equal(response.status, 201);
  return ((await response.json()) as { client_id: string }).client_id;
}

interface Started {
  readonly clientId: string;
  readonly verifier: string;
  readonly requestId: string;
}

/** Registers a client and starts an authorization; the browser is sent to the app with `request=<id>`. */
async function start(params: Record<string, string> = {}): Promise<Started> {
  const clientId = await register();
  const { verifier, challenge } = pkce();
  const query = new URLSearchParams({
    response_type: 'code',
    client_id: clientId,
    redirect_uri: REDIRECT,
    code_challenge: challenge,
    code_challenge_method: 'S256',
    state: 'xyz',
    ...params,
  });
  const response = await fetch(`${origin}/authorize?${query.toString()}`, { redirect: 'manual' });
  assert.equal(response.status, 302);
  const location = new URL(response.headers.get('location') ?? '');
  assert.equal(location.origin, WEB_ORIGIN);
  assert.equal(location.pathname, '/connect-ai');
  const requestId = location.searchParams.get('request');
  assert.ok(requestId !== null && requestId !== '');
  return { clientId, verifier, requestId };
}

function approve(
  started: Started,
  seeded: SeededHousehold,
  caller: string,
  decision: 'allow' | 'deny' = 'allow',
): Promise<{ redirect_url: string }> {
  return callApprove(
    request({ request_id: started.requestId, household_id: seeded.hid, decision }, caller),
  ) as Promise<{ redirect_url: string }>;
}

function codeOf(redirectUrl: string): string {
  const code = new URL(redirectUrl).searchParams.get('code');
  assert.ok(code !== null && code.startsWith('om_oac_'));
  return code;
}

function exchange(started: Started, code: string, overrides: Record<string, string> = {}): Promise<Response> {
  return post('/token', {
    grant_type: 'authorization_code',
    client_id: started.clientId,
    code,
    code_verifier: started.verifier,
    redirect_uri: REDIRECT,
    ...overrides,
  });
}

interface Tokens {
  access_token: string;
  refresh_token: string;
  expires_in: number;
  scope: string;
  token_type: string;
}

/** Runs the whole flow for [caller] and returns the tokens. */
async function connectAs(
  seeded: SeededHousehold,
  caller: string,
  params: Record<string, string> = {},
): Promise<{ started: Started; tokens: Tokens }> {
  const started = await start(params);
  const { redirect_url: url } = await approve(started, seeded, caller);
  const response = await exchange(started, codeOf(url));
  assert.equal(response.status, 200);
  return { started, tokens: (await response.json()) as Tokens };
}

function refreshWith(started: Started, refreshToken: string): Promise<Response> {
  return post('/token', { grant_type: 'refresh_token', client_id: started.clientId, refresh_token: refreshToken });
}

async function mcpStatus(accessToken: string): Promise<number> {
  const response = await fetch(`${origin}/`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Accept: 'application/json, text/event-stream',
      Authorization: `Bearer ${accessToken}`,
    },
    body: JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'tools/list' }),
  });
  return response.status;
}

async function toolNames(accessToken: string): Promise<string[]> {
  const client = new Client({ name: 'test-client', version: '1.0.0' });
  await client.connect(
    new StreamableHTTPClientTransport(new URL(`${origin}/`), {
      requestInit: { headers: { Authorization: `Bearer ${accessToken}` } },
    }),
  );
  try {
    return (await client.listTools()).tools.map((tool) => tool.name).sort();
  } finally {
    await client.close();
  }
}

async function grantsOf(filter: { uid?: string; hid?: string }): Promise<DocumentData[]> {
  let query = getFirestore().collection(MCP_OAUTH_GRANTS_COLLECTION) as FirebaseFirestore.Query;
  if (filter.uid !== undefined) query = query.where('uid', '==', filter.uid);
  if (filter.hid !== undefined) query = query.where('hid', '==', filter.hid);
  return (await query.get()).docs.map((doc) => doc.data());
}

async function grantByAccess(accessToken: string): Promise<FirebaseFirestore.QueryDocumentSnapshot> {
  const found = await getFirestore()
    .collection(MCP_OAUTH_GRANTS_COLLECTION)
    .where('access_hash', '==', hashMcpToken(accessToken, PEPPER))
    .get();
  assert.equal(found.size, 1);
  return found.docs[0]!;
}

function isRevoked(doc: DocumentData): boolean {
  return doc.revoked_at !== null && doc.revoked_at !== undefined;
}

/** A grant written directly, for the tests of revocation and listing. */
async function seedGrant(seeded: SeededHousehold, name: string, overrides: DocumentData = {}): Promise<string> {
  const id = uuidv7();
  await getFirestore()
    .collection(MCP_OAUTH_GRANTS_COLLECTION)
    .doc(id)
    .set({
      id,
      uid: seeded.uids[name],
      hid: seeded.hid,
      membership_id: seeded.membershipIds[name],
      client_id: 'seeded-client',
      client_name: 'Claude Seed',
      scopes: ['ledger:read', 'ledger:propose'],
      created_at: Timestamp.now(),
      access_hash: hashMcpToken(`om_oat_${id}`, PEPPER),
      access_expires_at: Timestamp.fromMillis(Date.now() + 3_600_000),
      refresh_hash: hashMcpToken(`om_ort_${id}`, PEPPER),
      refresh_expires_at: Timestamp.fromMillis(Date.now() + 30 * 86_400_000),
      prev_refresh_hash: null,
      last_used_at: null,
      revoked_at: null,
      ...overrides,
    });
  return id;
}

describe('mcp oauth', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
    server = createServer((req, res) => {
      (async () => {
        const incoming = req as McpRequest;
        incoming.body = await readBody(incoming);
        await handleHttpRequest(incoming, res, { db: getFirestore(), pepper: () => PEPPER, oauthRateLimit: false });
      })().catch(() => {
        res.writeHead(500).end();
      });
    });
    await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
    origin = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
  });

  after(async () => {
    await new Promise<void>((resolve) => server.close(() => resolve()));
    testEnv.cleanup();
  });

  beforeEach(async () => {
    logs = [];
    commandLogs = [];
    mock.method(mcpLog, 'write', (entry: McpLogEntry) => {
      logs.push(entry);
    });
    mock.method(commandLog, 'write', (entry: CommandLogEntry) => {
      commandLogs.push(entry);
    });
    await setWebOrigin(WEB_ORIGIN);
  });

  afterEach(() => {
    mock.restoreAll();
  });

  describe('discovery and registration', () => {
    it('serves the protected resource and authorization server metadata at the origin', async () => {
      const resource = (await (await fetch(`${origin}/.well-known/oauth-protected-resource`)).json()) as Record<
        string,
        unknown
      >;
      assert.equal(resource.resource, `${origin}/`);
      assert.deepEqual(resource.authorization_servers, [`${origin}/`]);
      assert.deepEqual(resource.scopes_supported, ['ledger:read', 'ledger:propose']);

      const meta = (await (await fetch(`${origin}/.well-known/oauth-authorization-server`)).json()) as Record<
        string,
        unknown
      >;
      assert.equal(meta.issuer, `${origin}/`);
      assert.deepEqual(meta.code_challenge_methods_supported, ['S256']);
      assert.equal(meta.authorization_endpoint, `${origin}/authorize`);
      assert.equal(meta.token_endpoint, `${origin}/token`);
      assert.equal(meta.registration_endpoint, `${origin}/register`);
      assert.equal(meta.revocation_endpoint, `${origin}/revoke`);
    });

    it('registers https and loopback redirect URIs and stores the client', async () => {
      const clientId = await register([REDIRECT, 'http://localhost:33418/callback', 'http://127.0.0.1/cb']);
      const stored = await getFirestore().collection(MCP_OAUTH_CLIENTS_COLLECTION).doc(clientId).get();
      assert.ok(stored.exists);
      assert.equal(stored.get('client_id'), clientId);
    });

    it('refuses other redirect URIs', async () => {
      for (const uri of ['http://evil.example.test/cb', 'ftp://claude.example.test/cb', 'javascript:alert(1)', 'https://u:p@x.test/cb', 'https://x.test/cb#frag']) {
        const response = await post('/register', { redirect_uris: [uri], token_endpoint_auth_method: 'none' }, true);
        assert.equal(response.status, 400, uri);
        const error = ((await response.json()) as { error: string }).error;
        assert.ok(['invalid_redirect_uri', 'invalid_client_metadata'].includes(error), `${uri} ${error}`);
      }
      const mixed = await post(
        '/register',
        { redirect_uris: [REDIRECT, 'http://evil.example.test/cb'], token_endpoint_auth_method: 'none' },
        true,
      );
      assert.equal(mixed.status, 400);
      assert.equal(((await mixed.json()) as { error: string }).error, 'invalid_redirect_uri');
    });

    it('cleans the name the client declares', async () => {
      const clientId = await register([REDIRECT], `  ${'A'.repeat(100)}\n\tB  `);
      const info = (await getFirestore().collection(MCP_OAUTH_CLIENTS_COLLECTION).doc(clientId).get()).get('info') as {
        client_name: string;
      };
      assert.equal(info.client_name.length, 60);
      assert.ok(!/[\n\t]/.test(info.client_name));
    });
  });

  describe('authorize', () => {
    it('stores the request and sends the browser to the app', async () => {
      const started = await start();
      const stored = await getFirestore().collection(MCP_OAUTH_REQUESTS_COLLECTION).doc(started.requestId).get();
      assert.equal(stored.get('client_name'), CLIENT_NAME);
      assert.equal(stored.get('redirect_uri'), REDIRECT);
      assert.equal(stored.get('state'), 'xyz');
      assert.equal(stored.get('status'), 'pending');
      assert.deepEqual(stored.get('scopes'), ['ledger:read', 'ledger:propose']);
      const lifetime = (stored.get('expires_at') as Timestamp).toMillis() - (stored.get('created_at') as Timestamp).toMillis();
      assert.equal(lifetime, 10 * 60 * 1000);
    });

    it('refuses an unregistered redirect URI without storing anything', async () => {
      const clientId = await register();
      const { challenge } = pkce();
      const query = new URLSearchParams({
        response_type: 'code',
        client_id: clientId,
        redirect_uri: 'https://evil.example.test/callback',
        code_challenge: challenge,
        code_challenge_method: 'S256',
      });
      const response = await fetch(`${origin}/authorize?${query.toString()}`, { redirect: 'manual' });
      assert.equal(response.status, 400);
      const requests = await getFirestore().collection(MCP_OAUTH_REQUESTS_COLLECTION).where('client_id', '==', clientId).get();
      assert.equal(requests.size, 0);
    });

    it('refuses a request without PKCE S256 by redirecting an error to the client', async () => {
      const clientId = await register();
      for (const extra of [{}, { code_challenge: 'abc', code_challenge_method: 'plain' }]) {
        const query = new URLSearchParams({
          response_type: 'code',
          client_id: clientId,
          redirect_uri: REDIRECT,
          ...extra,
        });
        const response = await fetch(`${origin}/authorize?${query.toString()}`, { redirect: 'manual' });
        const location = new URL(response.headers.get('location') ?? REDIRECT);
        assert.equal(location.origin + location.pathname, REDIRECT);
        assert.equal(location.searchParams.get('error'), 'invalid_request');
      }
      const requests = await getFirestore().collection(MCP_OAUTH_REQUESTS_COLLECTION).where('client_id', '==', clientId).get();
      assert.equal(requests.size, 0);
    });

    it('answers a server error when config/app has no usable web_origin', async () => {
      for (const bad of [null, 'http://app.example.test', 'ftp://app.example.test', 'not a url']) {
        await setWebOrigin(bad);
        const clientId = await register();
        const { challenge } = pkce();
        const query = new URLSearchParams({
          response_type: 'code',
          client_id: clientId,
          redirect_uri: REDIRECT,
          code_challenge: challenge,
          code_challenge_method: 'S256',
        });
        const response = await fetch(`${origin}/authorize?${query.toString()}`, { redirect: 'manual' });
        const location = new URL(response.headers.get('location') ?? '');
        assert.equal(location.searchParams.get('error'), 'server_error', String(bad));
      }
    });

    it('refuses an unsupported scope and defaults to both scopes', async () => {
      const clientId = await register();
      const { challenge } = pkce();
      const query = new URLSearchParams({
        response_type: 'code',
        client_id: clientId,
        redirect_uri: REDIRECT,
        code_challenge: challenge,
        code_challenge_method: 'S256',
        scope: 'ledger:read admin',
      });
      const response = await fetch(`${origin}/authorize?${query.toString()}`, { redirect: 'manual' });
      assert.equal(new URL(response.headers.get('location') ?? '').searchParams.get('error'), 'invalid_scope');
    });
  });

  describe('describeMcpAuthorization', () => {
    it('tells the app who asks and where the browser goes back to', async () => {
      const seeded = await seedReady();
      const started = await start();
      const summary = await callDescribe(request({ request_id: started.requestId }, seeded.uids.owner));
      assert.deepEqual(summary, {
        client_name: CLIENT_NAME,
        redirect_host: 'claude.example.test',
        scopes: ['ledger:read', 'ledger:propose'],
      });
    });

    it('refuses a missing, expired, answered or malformed request and an unsigned caller', async () => {
      const seeded = await seedReady();
      const owner = seeded.uids.owner!;
      await assert.rejects(callDescribe(request({ request_id: 'a'.repeat(32) }, owner)), { code: 'not-found' });
      const expired = await start();
      await getFirestore()
        .collection(MCP_OAUTH_REQUESTS_COLLECTION)
        .doc(expired.requestId)
        .update({ expires_at: Timestamp.fromMillis(Date.now() - 1000) });
      await assert.rejects(callDescribe(request({ request_id: expired.requestId }, owner)), { code: 'not-found' });
      const answered = await start();
      await approve(answered, seeded, owner, 'deny');
      await assert.rejects(callDescribe(request({ request_id: answered.requestId }, owner)), {
        code: 'failed-precondition',
      });
      await assert.rejects(callDescribe(request({ request_id: answered.requestId })), { code: 'unauthenticated' });
      for (const bad of [{}, { request_id: 'short' }, { request_id: 'a'.repeat(32), extra: 1 }, null]) {
        await assert.rejects(callDescribe(request(bad, owner)), { code: 'invalid-argument' });
      }
    });
  });

  describe('approveMcpAuthorization', () => {
    it('allows: a one-time code stored as its HMAC, sent back with the state', async () => {
      const seeded = await seedReady();
      const owner = seeded.uids.owner!;
      const started = await start();

      const { redirect_url: url } = await approve(started, seeded, owner);

      const target = new URL(url);
      assert.equal(target.origin + target.pathname, REDIRECT);
      assert.equal(target.searchParams.get('state'), 'xyz');
      const code = codeOf(url);
      const codes = await getFirestore()
        .collection(MCP_OAUTH_CODES_COLLECTION)
        .where('code_hash', '==', hashMcpToken(code, PEPPER))
        .get();
      assert.equal(codes.size, 1);
      const stored = codes.docs[0]!.data();
      assert.equal(stored.uid, owner);
      assert.equal(stored.hid, seeded.hid);
      assert.equal(stored.membership_id, seeded.membershipIds.owner);
      assert.equal(stored.client_name, CLIENT_NAME);
      assert.equal(stored.used_at, null);
      assert.equal((stored.expires_at as Timestamp).toMillis() - (stored.created_at as Timestamp).toMillis(), 600_000);
      assert.ok(!JSON.stringify(stored).includes(code));
      const request1 = await getFirestore().collection(MCP_OAUTH_REQUESTS_COLLECTION).doc(started.requestId).get();
      assert.equal(request1.get('status'), 'approved');
    });

    it('writes one audit row and a log without the code, the name or the redirect', async () => {
      const seeded = await seedReady();
      const owner = seeded.uids.owner!;
      const started = await start();

      const { redirect_url: url } = await approve(started, seeded, owner);

      const rows = await auditRowsOf(owner);
      assert.equal(rows.length, 1);
      assert.equal(rows[0]!.command, 'approveMcpAuthorization');
      assert.equal(rows[0]!.result, 'succeeded');
      assert.equal(rows[0]!.household_id, seeded.hid);
      for (const value of [rows, commandLogs]) {
        const text = JSON.stringify(value);
        assert.ok(!text.includes(codeOf(url)));
        assert.ok(!text.includes('om_oac_'));
        assert.ok(!text.includes(CLIENT_NAME));
        assert.ok(!text.includes('claude.example.test'));
      }
    });

    it('denies: access_denied with the state, and the request cannot be used again', async () => {
      const seeded = await seedReady();
      const owner = seeded.uids.owner!;
      const started = await start();

      const { redirect_url: url } = await approve(started, seeded, owner, 'deny');

      const target = new URL(url);
      assert.equal(target.searchParams.get('error'), 'access_denied');
      assert.equal(target.searchParams.get('state'), 'xyz');
      assert.equal(target.searchParams.get('code'), null);
      assert.equal((await getFirestore().collection(MCP_OAUTH_CODES_COLLECTION).where('uid', '==', owner).get()).size, 0);
      await assert.rejects(approve(started, seeded, owner), { code: 'failed-precondition' });
    });

    it('refuses a sixth live connection, as createMcpToken does', async () => {
      const seeded = await seedReady();
      const owner = seeded.uids.owner!;
      const later = Timestamp.fromMillis(Date.now() + 3_600_000);
      for (let i = 0; i < 5; i += 1) {
        await getFirestore()
          .collection(MCP_OAUTH_GRANTS_COLLECTION)
          .doc(uuidv7())
          .set({ uid: owner, hid: seeded.hid, revoked_at: null, refresh_expires_at: later });
      }
      await assert.rejects(approve(await start(), seeded, owner), { code: 'resource-exhausted' });
    });

    it('cannot be answered twice', async () => {
      const seeded = await seedReady();
      const started = await start();
      await approve(started, seeded, seeded.uids.owner!);
      await assert.rejects(approve(started, seeded, seeded.uids.editor!), { code: 'failed-precondition' });
      await assert.rejects(approve(started, seeded, seeded.uids.editor!, 'deny'), { code: 'failed-precondition' });
    });

    it('refuses a household with AI connections off, without consent, or a non-member, and keeps the request open', async () => {
      const seeded = await seedReady();
      const started = await start();
      const outsider = `outsider-${uuidv7()}`;
      await setConsent(outsider);
      await assert.rejects(approve(started, seeded, outsider), { code: 'permission-denied' });

      const unconsented = await seedHousehold({ owner: { role: 'owner' } });
      await householdDoc(unconsented.hid).collection('settings').doc('integrations').set({ mcp_enabled: true });
      await assert.rejects(approve(started, unconsented, unconsented.uids.owner!), { code: 'failed-precondition' });

      await householdDoc(seeded.hid).collection('settings').doc('integrations').set({ mcp_enabled: false });
      await assert.rejects(approve(started, seeded, seeded.uids.owner!), {
        code: 'failed-precondition',
        details: 'mcp_disabled',
      });

      const stored = await getFirestore().collection(MCP_OAUTH_REQUESTS_COLLECTION).doc(started.requestId).get();
      assert.equal(stored.get('status'), 'pending');
      assert.equal((await getFirestore().collection(MCP_OAUTH_CODES_COLLECTION).where('client_id', '==', started.clientId).get()).size, 0);
    });

    it('refuses an unknown or expired request and a malformed call', async () => {
      const seeded = await seedReady();
      const owner = seeded.uids.owner!;
      await assert.rejects(
        callApprove(request({ request_id: 'a'.repeat(32), household_id: seeded.hid, decision: 'allow' }, owner)),
        { code: 'not-found' },
      );
      const started = await start();
      await getFirestore()
        .collection(MCP_OAUTH_REQUESTS_COLLECTION)
        .doc(started.requestId)
        .update({ expires_at: Timestamp.fromMillis(Date.now() - 1000) });
      await assert.rejects(approve(started, seeded, owner), { code: 'not-found' });
      await assert.rejects(approve(started, seeded, owner, 'deny'), { code: 'not-found' });
      await assert.rejects(
        callApprove(request({ request_id: started.requestId, household_id: seeded.hid, decision: 'allow' })),
        { code: 'unauthenticated' },
      );
      for (const bad of [
        {},
        { request_id: 'x', household_id: seeded.hid, decision: 'allow' },
        { request_id: started.requestId, household_id: 'nope', decision: 'allow' },
        { request_id: started.requestId, household_id: seeded.hid, decision: 'maybe' },
        { request_id: started.requestId, household_id: seeded.hid, decision: 'allow', extra: 1 },
      ]) {
        assert.throws(() => parseApproveMcpAuthorizationRequest(bad), { code: 'invalid-argument' });
      }
    });
  });

  describe('token', () => {
    it('exchanges the code for an access token (1 hour) and a refresh token (30 days), stored as HMACs', async () => {
      const seeded = await seedReady();
      const owner = seeded.uids.owner!;

      const { tokens } = await connectAs(seeded, owner);

      assert.match(tokens.access_token, /^om_oat_[A-Za-z0-9_-]{43}$/);
      assert.match(tokens.refresh_token, /^om_ort_[A-Za-z0-9_-]{43}$/);
      assert.equal(tokens.token_type, 'Bearer');
      assert.equal(tokens.expires_in, 3600);
      assert.equal(tokens.scope, 'ledger:read ledger:propose');
      const grants = await grantsOf({ uid: owner });
      assert.equal(grants.length, 1);
      const grant = grants[0]!;
      assert.equal(grant.hid, seeded.hid);
      assert.equal(grant.membership_id, seeded.membershipIds.owner);
      assert.equal(grant.client_name, CLIENT_NAME);
      assert.equal(grant.access_hash, hashMcpToken(tokens.access_token, PEPPER));
      assert.equal(grant.refresh_hash, hashMcpToken(tokens.refresh_token, PEPPER));
      assert.equal(grant.prev_refresh_hash, null);
      assert.equal(grant.revoked_at, null);
      const access = (grant.access_expires_at as Timestamp).toMillis() - (grant.created_at as Timestamp).toMillis();
      const refresh = (grant.refresh_expires_at as Timestamp).toMillis() - (grant.created_at as Timestamp).toMillis();
      assert.equal(access, 3_600_000);
      assert.equal(refresh, 30 * 86_400_000);
      const text = JSON.stringify(grant);
      assert.ok(!text.includes(tokens.access_token));
      assert.ok(!text.includes(tokens.refresh_token));
    });

    it('rejects a code used twice and revokes the grant the first use made', async () => {
      const seeded = await seedReady();
      const owner = seeded.uids.owner!;
      const started = await start();
      const code = codeOf((await approve(started, seeded, owner)).redirect_url);

      const first = await exchange(started, code);
      assert.equal(first.status, 200);
      const tokens = (await first.json()) as Tokens;
      assert.equal(await mcpStatus(tokens.access_token), 200);

      const second = await exchange(started, code);
      assert.equal(second.status, 400);
      assert.equal(((await second.json()) as { error: string }).error, 'invalid_grant');
      assert.ok(isRevoked((await grantsOf({ uid: owner }))[0]!));
      assert.equal(await mcpStatus(tokens.access_token), 401);
      assert.equal((await refreshWith(started, tokens.refresh_token)).status, 400);
    });

    it('rejects a wrong verifier, and the code still works with the right one', async () => {
      const seeded = await seedReady();
      const started = await start();
      const code = codeOf((await approve(started, seeded, seeded.uids.owner!)).redirect_url);

      const wrong = await exchange(started, code, { code_verifier: pkce().verifier });
      assert.equal(wrong.status, 400);
      assert.equal(((await wrong.json()) as { error: string }).error, 'invalid_grant');
      assert.equal((await grantsOf({ uid: seeded.uids.owner! })).length, 0);

      assert.equal((await exchange(started, code)).status, 200);
    });

    it('rejects a different redirect_uri, another client, an unknown and an expired code', async () => {
      const seeded = await seedReady();
      const started = await start();
      const code = codeOf((await approve(started, seeded, seeded.uids.owner!)).redirect_url);

      const other = await exchange(started, code, { redirect_uri: 'https://evil.example.test/callback' });
      assert.equal(((await other.json()) as { error: string }).error, 'invalid_grant');

      const strangerId = await register();
      const stranger = await exchange(started, code, { client_id: strangerId });
      assert.equal(((await stranger.json()) as { error: string }).error, 'invalid_grant');

      const unknown = await exchange(started, 'om_oac_nope');
      assert.equal(((await unknown.json()) as { error: string }).error, 'invalid_grant');

      const codeDoc = (
        await getFirestore().collection(MCP_OAUTH_CODES_COLLECTION).where('code_hash', '==', hashMcpToken(code, PEPPER)).get()
      ).docs[0]!;
      await codeDoc.ref.update({ expires_at: Timestamp.fromMillis(Date.now() - 1000) });
      const expired = await exchange(started, code);
      assert.equal(((await expired.json()) as { error: string }).error, 'invalid_grant');
      assert.equal((await grantsOf({ uid: seeded.uids.owner! })).length, 0);
    });

    it('rejects the code when the member left before the exchange', async () => {
      const seeded = await seedReady();
      const started = await start();
      const code = codeOf((await approve(started, seeded, seeded.uids.editor!)).redirect_url);
      await callLeave(request({ household_id: seeded.hid }, seeded.uids.editor));

      const response = await exchange(started, code);

      assert.equal(response.status, 400);
      assert.equal((await grantsOf({ uid: seeded.uids.editor! })).length, 0);
    });
  });

  describe('refresh tokens', () => {
    it('rotates: a new pair, and the old refresh token no longer works', async () => {
      const seeded = await seedReady();
      const { started, tokens } = await connectAs(seeded, seeded.uids.owner!);

      const response = await refreshWith(started, tokens.refresh_token);

      assert.equal(response.status, 200);
      const next = (await response.json()) as Tokens;
      assert.notEqual(next.access_token, tokens.access_token);
      assert.notEqual(next.refresh_token, tokens.refresh_token);
      assert.equal(next.expires_in, 3600);
      assert.equal(await mcpStatus(next.access_token), 200);
      assert.equal(await mcpStatus(tokens.access_token), 401);
      const grant = (await grantsOf({ uid: seeded.uids.owner! }))[0]!;
      assert.equal(grant.refresh_hash, hashMcpToken(next.refresh_token, PEPPER));
      assert.equal(grant.prev_refresh_hash, hashMcpToken(tokens.refresh_token, PEPPER));
    });

    it('revokes the whole grant when an old refresh token is used again', async () => {
      const seeded = await seedReady();
      const { started, tokens } = await connectAs(seeded, seeded.uids.owner!);
      const next = (await (await refreshWith(started, tokens.refresh_token)).json()) as Tokens;

      const reuse = await refreshWith(started, tokens.refresh_token);

      assert.equal(reuse.status, 400);
      assert.equal(((await reuse.json()) as { error: string }).error, 'invalid_grant');
      assert.ok(isRevoked((await grantsOf({ uid: seeded.uids.owner! }))[0]!));
      assert.equal(await mcpStatus(next.access_token), 401);
      assert.equal((await refreshWith(started, next.refresh_token)).status, 400);
    });

    it('rejects an expired refresh token, another client, a wider scope; narrows a scope', async () => {
      const seeded = await seedReady();
      const { started, tokens } = await connectAs(seeded, seeded.uids.owner!);

      const strangerId = await register();
      const stranger = await post('/token', {
        grant_type: 'refresh_token',
        client_id: strangerId,
        refresh_token: tokens.refresh_token,
      });
      assert.equal(stranger.status, 400);

      const wider = await post('/token', {
        grant_type: 'refresh_token',
        client_id: started.clientId,
        refresh_token: tokens.refresh_token,
        scope: 'ledger:read admin',
      });
      assert.equal(((await wider.json()) as { error: string }).error, 'invalid_scope');

      const narrow = await post('/token', {
        grant_type: 'refresh_token',
        client_id: started.clientId,
        refresh_token: tokens.refresh_token,
        scope: 'ledger:read',
      });
      assert.equal(narrow.status, 200);
      const narrowed = (await narrow.json()) as Tokens;
      assert.equal(narrowed.scope, 'ledger:read');
      assert.deepEqual(await toolNames(narrowed.access_token), ['list_accounts', 'list_categories', 'list_transactions']);

      const doc = await grantByAccess(narrowed.access_token);
      await doc.ref.update({ refresh_expires_at: Timestamp.fromMillis(Date.now() - 1000) });
      const expired = await refreshWith(started, narrowed.refresh_token);
      assert.equal(((await expired.json()) as { error: string }).error, 'invalid_grant');
    });
  });

  describe('calling the MCP server with an access token', () => {
    it('works like a personal token: the tools follow the role, and the app name is the client name', async () => {
      const seeded = await seedReady();
      const owner = await connectAs(seeded, seeded.uids.owner!);
      const viewer = await connectAs(seeded, seeded.uids.viewer!);

      assert.deepEqual(await toolNames(owner.tokens.access_token), [
        'list_accounts',
        'list_categories',
        'list_transactions',
        'propose_delete',
        'propose_edit',
        'propose_transaction',
      ]);
      assert.deepEqual(await toolNames(viewer.tokens.access_token), [
        'list_accounts',
        'list_categories',
        'list_transactions',
      ]);

      const context = await authenticateMcpRequest(getFirestore(), `Bearer ${owner.tokens.access_token}`, PEPPER);
      assert.equal(context.source, 'oauth');
      assert.equal(context.clientName, CLIENT_NAME);
      assert.equal(context.uid, seeded.uids.owner);
      assert.equal(context.hid, seeded.hid);
      assert.equal(context.canPropose, true);
    });

    it('counts the rate limit and last use on the grant', async () => {
      const seeded = await seedReady();
      const { tokens } = await connectAs(seeded, seeded.uids.owner!);
      await toolNames(tokens.access_token);
      const grant = (await grantsOf({ uid: seeded.uids.owner! }))[0]!;
      assert.ok((grant.rate_count as number) >= 1);
      assert.ok(grant.last_used_at instanceof Timestamp);
    });

    it('answers 401 with a challenge that points at the resource metadata', async () => {
      const response = await fetch(`${origin}/`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Accept: 'application/json, text/event-stream' },
        body: JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'tools/list' }),
      });
      assert.equal(response.status, 401);
      const challenge = response.headers.get('www-authenticate') ?? '';
      assert.match(challenge, /^Bearer realm="OurMoney MCP"/);
      assert.ok(challenge.includes(`resource_metadata="${origin}/.well-known/oauth-protected-resource"`));
    });

    it('answers 401 for an unknown, expired or revoked access token and 403 when the household switched it off', async () => {
      const seeded = await seedReady();
      const { tokens } = await connectAs(seeded, seeded.uids.owner!);
      assert.equal(await mcpStatus('om_oat_unknown'), 401);

      await householdDoc(seeded.hid).collection('settings').doc('integrations').set({ mcp_enabled: false });
      assert.equal(await mcpStatus(tokens.access_token), 403);
      await householdDoc(seeded.hid).collection('settings').doc('integrations').set({ mcp_enabled: true });
      assert.equal(await mcpStatus(tokens.access_token), 200);

      const grant = await grantByAccess(tokens.access_token);
      await grant.ref.update({ access_expires_at: Timestamp.fromMillis(Date.now() - 1000) });
      assert.equal(await mcpStatus(tokens.access_token), 401);
      await grant.ref.update({ access_expires_at: Timestamp.fromMillis(Date.now() + 60_000), revoked_at: Timestamp.now() });
      assert.equal(await mcpStatus(tokens.access_token), 401);
    });

    it('never logs a token or a code', async () => {
      const seeded = await seedReady();
      const { tokens } = await connectAs(seeded, seeded.uids.owner!);
      await mcpStatus(tokens.access_token);
      await mcpStatus('om_oat_wrong');
      const text = JSON.stringify([logs, commandLogs]);
      assert.ok(!text.includes('om_oat_'));
      assert.ok(!text.includes('om_ort_'));
      assert.ok(!text.includes('om_oac_'));
    });
  });

  describe('revoke', () => {
    it('/revoke ends the grant by its access or its refresh token; again is a no-op', async () => {
      const seeded = await seedReady();
      for (const kind of ['access_token', 'refresh_token'] as const) {
        const { started, tokens } = await connectAs(seeded, seeded.uids.owner!);
        const response = await post('/revoke', { client_id: started.clientId, token: tokens[kind] });
        assert.equal(response.status, 200);
        assert.equal(await mcpStatus(tokens.access_token), 401);
        assert.equal((await refreshWith(started, tokens.refresh_token)).status, 400);
        const before = await grantByAccess(tokens.access_token);
        const again = await post('/revoke', { client_id: started.clientId, token: tokens[kind] });
        assert.equal(again.status, 200);
        const after = await grantByAccess(tokens.access_token);
        assert.deepEqual(after.get('revoked_at'), before.get('revoked_at'));
      }
    });

    it('/revoke of an unknown token, or one of another client, changes nothing', async () => {
      const seeded = await seedReady();
      const { started, tokens } = await connectAs(seeded, seeded.uids.owner!);
      assert.equal((await post('/revoke', { client_id: started.clientId, token: 'om_oat_nope' })).status, 200);
      const strangerId = await register();
      assert.equal((await post('/revoke', { client_id: strangerId, token: tokens.access_token })).status, 200);
      assert.equal(await mcpStatus(tokens.access_token), 200);
    });
  });

  describe('listing and revoking in the app (S41)', () => {
    it('lists live grants as kind oauth, labeled with the AI app, beside the tokens', async () => {
      const seeded = await seedReady();
      const owner = seeded.uids.owner!;
      const live = await seedGrant(seeded, 'owner');
      await seedGrant(seeded, 'owner', { revoked_at: Timestamp.now() });
      await seedGrant(seeded, 'owner', { refresh_expires_at: Timestamp.fromMillis(Date.now() - 1000) });
      await seedGrant(seeded, 'editor');

      const response = (await callList(request({ household_id: seeded.hid }, owner))) as unknown as {
        tokens: Record<string, unknown>[];
      };

      assert.equal(response.tokens.length, 1);
      const item = response.tokens[0]!;
      assert.deepEqual(Object.keys(item).sort(), ['created_at', 'expires_at', 'kind', 'label', 'last_used_at', 'token_id']);
      assert.equal(item.kind, 'oauth');
      assert.equal(item.token_id, live);
      assert.equal(item.label, 'Claude Seed');
      assert.ok(!JSON.stringify(response).includes('_hash'));
    });

    it('revokeMcpToken revokes the caller’s grant and refuses another member’s', async () => {
      const seeded = await seedReady();
      const owner = seeded.uids.owner!;
      const { tokens } = await connectAs(seeded, owner);
      const grant = await grantByAccess(tokens.access_token);

      await assert.rejects(callRevoke(request({ token_id: grant.id }, seeded.uids.editor)), { code: 'not-found' });
      assert.equal(await mcpStatus(tokens.access_token), 200);

      await callRevoke(request({ token_id: grant.id }, owner));
      assert.equal(await mcpStatus(tokens.access_token), 401);
      const revokedAt = (await grant.ref.get()).get('revoked_at') as Timestamp;
      await callRevoke(request({ token_id: grant.id }, owner));
      assert.deepEqual((await grant.ref.get()).get('revoked_at'), revokedAt);
    });
  });

  describe('the revoking Commands also revoke grants', () => {
    it('leaveHousehold revokes the leaver’s grants of that household only', async () => {
      const seeded = await seedReady();
      const other = await seedHousehold({ owner: { role: 'owner' }, editor: { role: 'editor', uid: seeded.uids.editor! } });
      const editor = seeded.uids.editor!;
      await seedGrant(seeded, 'editor');
      await seedGrant(other, 'editor');
      await seedGrant(seeded, 'viewer');

      await callLeave(request({ household_id: seeded.hid }, editor));

      assert.deepEqual((await grantsOf({ uid: editor, hid: seeded.hid })).map(isRevoked), [true]);
      assert.deepEqual((await grantsOf({ uid: editor, hid: other.hid })).map(isRevoked), [false]);
      assert.deepEqual((await grantsOf({ uid: seeded.uids.viewer!, hid: seeded.hid })).map(isRevoked), [false]);
    });

    it('a member who left cannot use an access token made earlier', async () => {
      const seeded = await seedReady();
      const { tokens } = await connectAs(seeded, seeded.uids.editor!);
      assert.equal(await mcpStatus(tokens.access_token), 200);
      await callLeave(request({ household_id: seeded.hid }, seeded.uids.editor));
      assert.equal(await mcpStatus(tokens.access_token), 401);
    });

    it('removeMember revokes the removed member’s grants', async () => {
      const seeded = await seedReady();
      const viewer = seeded.uids.viewer!;
      await seedGrant(seeded, 'viewer');
      await seedGrant(seeded, 'editor');

      await callRemove(request({ household_id: seeded.hid, member_uid: viewer }, seeded.uids.owner));

      assert.deepEqual((await grantsOf({ uid: viewer })).map(isRevoked), [true]);
      assert.deepEqual((await grantsOf({ uid: seeded.uids.editor! })).map(isRevoked), [false]);
    });

    it('deleteHousehold revokes the grants of every member', async () => {
      const seeded = await seedReady();
      await seedGrant(seeded, 'owner');
      await seedGrant(seeded, 'editor');

      await callDeleteHousehold(request({ household_id: seeded.hid }, seeded.uids.owner, { authTime: minutesAgo(1) }));

      assert.deepEqual((await grantsOf({ hid: seeded.hid })).map(isRevoked), [true, true]);
    });

    it('deleteAccount revokes every grant of the user, in every household', async () => {
      const me = `me-${uuidv7()}`;
      await getAuth().createUser({ uid: me });
      const alone = await seedHousehold({ owner: { role: 'owner', uid: me } });
      const shared = await seedHousehold({ owner: { role: 'owner' }, me: { role: 'editor', uid: me } });
      await seedGrant(alone, 'owner');
      await seedGrant(shared, 'me');
      await seedGrant(shared, 'owner');

      await callDeleteAccount(request({ new_owners: {} }, me, { authTime: minutesAgo(1) }));

      assert.deepEqual((await grantsOf({ uid: me })).map(isRevoked), [true, true]);
      assert.deepEqual((await grantsOf({ uid: shared.uids.owner! })).map(isRevoked), [false]);
    });
  });

  describe('cleanupMcpOAuth', () => {
    it('deletes what expired and keeps what is live', async () => {
      const seeded = await seedReady();
      const db = getFirestore();
      const now = Date.now();
      const past = Timestamp.fromMillis(now - 1000);
      const future = Timestamp.fromMillis(now + 600_000);
      const old = Timestamp.fromMillis(now - 31 * 86_400_000);
      const tag = uuidv7();
      await db.collection(MCP_OAUTH_REQUESTS_COLLECTION).doc(`old-${tag}`).set({ expires_at: past });
      await db.collection(MCP_OAUTH_REQUESTS_COLLECTION).doc(`new-${tag}`).set({ expires_at: future });
      await db.collection(MCP_OAUTH_CODES_COLLECTION).doc(`old-${tag}`).set({ expires_at: past });
      await db.collection(MCP_OAUTH_CODES_COLLECTION).doc(`new-${tag}`).set({ expires_at: future });
      await db.collection(MCP_OAUTH_CLIENTS_COLLECTION).doc(`old-${tag}`).set({ last_used_at: old });
      await db.collection(MCP_OAUTH_CLIENTS_COLLECTION).doc(`new-${tag}`).set({ last_used_at: Timestamp.now() });
      const expiredGrant = await seedGrant(seeded, 'owner', { refresh_expires_at: past });
      const oldRevoked = await seedGrant(seeded, 'owner', { revoked_at: old });
      const freshRevoked = await seedGrant(seeded, 'owner', { revoked_at: Timestamp.now() });
      const liveGrant = await seedGrant(seeded, 'owner');

      const counts = await cleanupMcpOAuthRecords(db);

      assert.ok(counts.requests >= 1 && counts.codes >= 1 && counts.clients >= 1 && counts.grants >= 2);
      const exists = async (collection: string, id: string): Promise<boolean> =>
        (await db.collection(collection).doc(id).get()).exists;
      assert.equal(await exists(MCP_OAUTH_REQUESTS_COLLECTION, `old-${tag}`), false);
      assert.equal(await exists(MCP_OAUTH_REQUESTS_COLLECTION, `new-${tag}`), true);
      assert.equal(await exists(MCP_OAUTH_CODES_COLLECTION, `old-${tag}`), false);
      assert.equal(await exists(MCP_OAUTH_CODES_COLLECTION, `new-${tag}`), true);
      assert.equal(await exists(MCP_OAUTH_CLIENTS_COLLECTION, `old-${tag}`), false);
      assert.equal(await exists(MCP_OAUTH_CLIENTS_COLLECTION, `new-${tag}`), true);
      assert.equal(await exists(MCP_OAUTH_GRANTS_COLLECTION, expiredGrant), false);
      assert.equal(await exists(MCP_OAUTH_GRANTS_COLLECTION, oldRevoked), false);
      assert.equal(await exists(MCP_OAUTH_GRANTS_COLLECTION, freshRevoked), true);
      assert.equal(await exists(MCP_OAUTH_GRANTS_COLLECTION, liveGrant), true);
    });
  });

  describe('a client that follows the SDK flow', () => {
    it('discovers, registers, signs in, calls a tool and refreshes', async () => {
      const seeded = await seedReady();
      const owner = seeded.uids.owner!;
      const serverUrl = new URL(`${origin}/`);

      let information: OAuthClientInformationMixed | undefined;
      let saved: OAuthTokens | undefined;
      let verifier = '';
      let authorizationUrl: URL | undefined;
      const metadata: OAuthClientMetadata = {
        client_name: 'SDK Test Client',
        redirect_uris: ['http://localhost:33418/callback'],
        token_endpoint_auth_method: 'none',
        grant_types: ['authorization_code', 'refresh_token'],
        response_types: ['code'],
      };
      const provider: OAuthClientProvider = {
        get redirectUrl() {
          return 'http://localhost:33418/callback';
        },
        get clientMetadata() {
          return metadata;
        },
        clientInformation: () => information,
        saveClientInformation: (value) => {
          information = value;
        },
        tokens: () => saved,
        saveTokens: (value) => {
          saved = value;
        },
        redirectToAuthorization: (url) => {
          authorizationUrl = url;
        },
        saveCodeVerifier: (value) => {
          verifier = value;
        },
        codeVerifier: () => verifier,
      };

      assert.equal(await auth(provider, { serverUrl }), 'REDIRECT');
      assert.ok(authorizationUrl !== undefined);
      const redirect = await fetch(authorizationUrl, { redirect: 'manual' });
      assert.equal(redirect.status, 302);
      const requestId = new URL(redirect.headers.get('location') ?? '').searchParams.get('request');
      assert.ok(requestId !== null);
      const summary = (await callDescribe(request({ request_id: requestId }, owner))) as unknown as {
        client_name: string;
        redirect_host: string;
      };
      assert.equal(summary.client_name, 'SDK Test Client');
      assert.equal(summary.redirect_host, 'localhost:33418');

      const { redirect_url: back } = (await callApprove(
        request({ request_id: requestId, household_id: seeded.hid, decision: 'allow' }, owner),
      )) as { redirect_url: string };
      const returned = new URL(back);
      assert.equal(returned.origin + returned.pathname, 'http://localhost:33418/callback');
      assert.equal(returned.searchParams.get('state'), authorizationUrl.searchParams.get('state'));

      const code = returned.searchParams.get('code') ?? '';
      assert.equal(await auth(provider, { serverUrl, authorizationCode: code }), 'AUTHORIZED');
      assert.ok(saved !== undefined);

      const client = new Client({ name: 'sdk-client', version: '1.0.0' });
      await client.connect(new StreamableHTTPClientTransport(serverUrl, { authProvider: provider }));
      try {
        const result = await client.callTool({ name: 'list_accounts', arguments: {} });
        assert.ok(result.isError !== true);
      } finally {
        await client.close();
      }

      // The access token ran out: the client uses its refresh token.
      const grant = await grantByAccess(saved.access_token);
      await grant.ref.update({ access_expires_at: Timestamp.fromMillis(Date.now() - 1000) });
      const before = saved.access_token;
      const again = new Client({ name: 'sdk-client', version: '1.0.0' });
      await again.connect(new StreamableHTTPClientTransport(serverUrl, { authProvider: provider }));
      try {
        assert.ok((await again.listTools()).tools.length >= 3);
      } finally {
        await again.close();
      }
      assert.notEqual(saved.access_token, before);
    });
  });
});
