// `createMcpToken` and `revokeMcpToken` (Story 14.1, FR-58, AD-5, AD-26): a
// member connects an AI client to their ledger with a personal access token.
//
// `createMcpToken` `{household_id, label, expires_in_days}`:
// 1. The caller is an active member of the household (`read_book`), and the
//    owner turned AI connections on (`settings/integrations.mcp_enabled`):
//    `failed-precondition` otherwise.
// 2. The caller's latest `mcp` consent record accepts the current terms
//    version (`recordConsent`): `failed-precondition` otherwise.
// 3. At most [MAX_LIVE_TOKENS] tokens of the caller for the household are
//    live (not revoked, not expired): `resource-exhausted` otherwise.
// Then `mcp_tokens/{token_id}` holds only the HMAC of the token (pepper
// `MCP_TOKEN_PEPPER`), and the response carries the token itself, once. The
// token never goes into the audit row, the log or the error.
//
// `revokeMcpToken` `{token_id}` (a token's or an OAuth grant's id) sets `revoked_at` on the caller's own token;
// a token that is not the caller's is `not-found`, one already revoked
// succeeds without a write.
import { randomBytes } from 'node:crypto';

import { getApps, initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore, Timestamp, type Firestore, type QueryDocumentSnapshot } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/https';
import { v7 as uuidv7 } from 'uuid';

import { appCheckEnforced, COMMAND_REGION, type CommandWrites, defineCommand } from '../command/define_command.ts';
import { requireHouseholdPermission } from '../command/household_access.ts';
import { HOUSEHOLDS_COLLECTION } from './create_household.ts';
import {
  hashMcpToken,
  MCP_OAUTH_GRANTS_COLLECTION,
  MCP_TOKEN_PEPPER,
  MCP_TOKEN_PREFIX,
  MCP_TOKENS_COLLECTION,
} from './mcp_token_store.ts';
import { APP_CONFIG_PATH, CONSENTS_COLLECTION, currentPolicyVersion, MCP_CONSENT_PURPOSE } from './record_consent.ts';
import { hasExactKeys, isPlainObject, runeLength, UUID_V7 } from './request_checks.ts';

/** The lifetimes a token may be created with, in days; the app offers 90 first. */
export const MCP_TOKEN_LIFETIMES_DAYS = [30, 90, 365] as const;

/** `details` of the `failed-precondition` for a household with AI connections off (the app tells it from missing consent). */
export const MCP_DISABLED_DETAILS = 'mcp_disabled';

/** Most live tokens one member has for one household (AD-26). */
export const MAX_LIVE_TOKENS = 5;

/** Longest token name, in characters. */
export const MCP_TOKEN_LABEL_MAX_LENGTH = 50;

const DAY_MS = 24 * 60 * 60 * 1000;
const CREATE_KEYS = ['expires_in_days', 'household_id', 'label'];

/** A checked `createMcpToken` request. */
export interface CreateMcpTokenRequest {
  readonly householdId: string;
  readonly label: string;
  readonly expiresInDays: (typeof MCP_TOKEN_LIFETIMES_DAYS)[number];
}

/** What `createMcpToken` returns; `token` is shown once and never stored. */
export interface CreateMcpTokenResponse {
  readonly token_id: string;
  readonly token: string;
  /** ISO 8601, UTC. */
  readonly expires_at: string;
}

function invalid(): HttpsError {
  // A fixed message: the request data never goes back into the error.
  return new HttpsError('invalid-argument', 'Invalid token request.');
}

/** Checks a request: exactly `{household_id, label, expires_in_days}`. Throws `invalid-argument` otherwise. */
export function parseCreateMcpTokenRequest(data: unknown): CreateMcpTokenRequest {
  if (!isPlainObject(data) || !hasExactKeys(data, CREATE_KEYS)) throw invalid();
  const { household_id: householdId, label, expires_in_days: days } = data;
  if (typeof householdId !== 'string' || !UUID_V7.test(householdId)) throw invalid();
  if (typeof label !== 'string') throw invalid();
  const trimmed = label.trim();
  if (trimmed === '' || runeLength(trimmed) > MCP_TOKEN_LABEL_MAX_LENGTH) throw invalid();
  const lifetime = MCP_TOKEN_LIFETIMES_DAYS.find((allowed) => allowed === days);
  if (lifetime === undefined) throw invalid();
  return { householdId, label: trimmed, expiresInDays: lifetime };
}

/** A new token: the prefix and 256 random bits, base64url. */
function newToken(): string {
  return `${MCP_TOKEN_PREFIX}${randomBytes(32).toString('base64url')}`;
}

/**
 * Checks that [uid] may connect an AI to household [hid] now: the owner
 * turned AI connections on (`failed-precondition` with
 * [MCP_DISABLED_DETAILS]) and the caller's latest `mcp` consent accepts the
 * current terms (`failed-precondition`). Shared by `createMcpToken` and
 * `approveMcpAuthorization`, so the two ways to connect never differ. Reads
 * only: call it before the Command's first write.
 */
export async function requireMcpAllowed(db: Firestore, writes: CommandWrites, uid: string, hid: string): Promise<void> {
  const integrations = await writes.get(
    db.collection(HOUSEHOLDS_COLLECTION).doc(hid).collection('settings').doc('integrations'),
  );
  if (integrations.get('mcp_enabled') !== true) {
    throw new HttpsError('failed-precondition', 'AI connections are off for this household.', MCP_DISABLED_DETAILS);
  }

  const config = await writes.get(db.collection(APP_CONFIG_PATH.collection).doc(APP_CONFIG_PATH.id));
  const consents = await writes.query(
    db.collection(CONSENTS_COLLECTION).where('uid', '==', uid).where('purpose', '==', MCP_CONSENT_PURPOSE),
  );
  const latest = consents.docs
    .map((doc) => ({ doc, time: (doc.get('server_time') as Timestamp | undefined)?.toMillis() }))
    .filter((entry): entry is { doc: (typeof entry)['doc']; time: number } => entry.time !== undefined)
    .sort((a, b) => b.time - a.time || (a.doc.id < b.doc.id ? 1 : -1))[0]?.doc;
  if (latest?.get('accepted') !== true || latest.get('policy_version') !== currentPolicyVersion(config.data())) {
    throw new HttpsError('failed-precondition', 'Consent to AI connections is needed.');
  }
}

/** Creates a token for the caller and returns it once. */
export const createMcpToken = defineCommand<CreateMcpTokenRequest, CreateMcpTokenResponse>({
  name: 'createMcpToken',
  parse: parseCreateMcpTokenRequest,
  secrets: [MCP_TOKEN_PEPPER],
  async handler({ data, db, uid, writes, setHouseholdId }) {
    const hid = data.householdId;
    setHouseholdId(hid);
    const caller = await requireHouseholdPermission({
      db,
      writes,
      uid,
      householdId: hid,
      permission: 'read_book',
    });

    await requireMcpAllowed(db, writes, uid, hid);

    const tokens = await writes.query(
      db.collection(MCP_TOKENS_COLLECTION).where('uid', '==', uid).where('hid', '==', hid),
    );
    const nowMs = Date.now();
    const live = tokens.docs.filter((doc) => {
      const revoked: unknown = doc.get('revoked_at');
      const expires = (doc.get('expires_at') as Timestamp | undefined)?.toMillis() ?? 0;
      return (revoked === undefined || revoked === null) && expires > nowMs;
    });
    if (live.length >= MAX_LIVE_TOKENS) {
      throw new HttpsError('resource-exhausted', 'Too many live AI connections.');
    }

    const token = newToken();
    const tokenId = uuidv7();
    const expiresAt = Timestamp.fromMillis(nowMs + data.expiresInDays * DAY_MS);
    writes.create(db.collection(MCP_TOKENS_COLLECTION).doc(tokenId), {
      id: tokenId,
      token_hash: hashMcpToken(token, MCP_TOKEN_PEPPER.value()),
      uid,
      hid,
      membership_id: caller.membershipId,
      label: data.label,
      client_name: null,
      created_at: Timestamp.fromMillis(nowMs),
      expires_at: expiresAt,
      last_used_at: null,
      revoked_at: null,
    });
    return { token_id: tokenId, token, expires_at: expiresAt.toDate().toISOString() };
  },
});

/** A checked `revokeMcpToken` request. */
export interface RevokeMcpTokenRequest {
  readonly tokenId: string;
}

/** Checks a request: exactly `{token_id}`, a UUID v7. Throws `invalid-argument` otherwise. */
export function parseRevokeMcpTokenRequest(data: unknown): RevokeMcpTokenRequest {
  if (!isPlainObject(data) || !hasExactKeys(data, ['token_id'])) throw invalid();
  const tokenId = data.token_id;
  if (typeof tokenId !== 'string' || !UUID_V7.test(tokenId)) throw invalid();
  return { tokenId };
}

/**
 * Revokes one of the caller's connections: a personal token or, since Story
 * 14.5, an OAuth grant (both ids are listed by `listMcpTokens`). A grant's
 * access and refresh tokens both end with it.
 */
export const revokeMcpToken = defineCommand<RevokeMcpTokenRequest, Record<string, never>>({
  name: 'revokeMcpToken',
  parse: parseRevokeMcpTokenRequest,
  async handler({ data, db, uid, writes, setHouseholdId }) {
    const tokenRef = db.collection(MCP_TOKENS_COLLECTION).doc(data.tokenId);
    const grantRef = db.collection(MCP_OAUTH_GRANTS_COLLECTION).doc(data.tokenId);
    const [token, grant] = [await writes.get(tokenRef), await writes.get(grantRef)];
    const found = token.exists && token.get('uid') === uid ? token : grant.exists && grant.get('uid') === uid ? grant : undefined;
    if (found === undefined) throw new HttpsError('not-found', 'Token not found.');
    const hid: unknown = found.get('hid');
    if (typeof hid === 'string') setHouseholdId(hid);
    const revoked: unknown = found.get('revoked_at');
    if (revoked === undefined || revoked === null) {
      writes.update(found.ref, { revoked_at: FieldValue.serverTimestamp() });
    }
    return {};
  },
});

/** One live token as `listMcpTokens` returns it: never the token or its hash. */
export interface McpTokenSummary {
  /** The id `revokeMcpToken` takes: a token's, or an OAuth grant's. */
  readonly token_id: string;
  /** `token`: a personal access token; `oauth`: a connection made from claude.ai (Story 14.5). */
  readonly kind: 'token' | 'oauth';
  readonly label: string;
  /** ISO 8601, UTC. */
  readonly created_at: string;
  readonly expires_at: string;
  /** ISO 8601, UTC; `null` when never used. */
  readonly last_used_at: string | null;
}

function isoOf(value: unknown): string | null {
  return value instanceof Timestamp ? value.toDate().toISOString() : null;
}

/**
 * The caller's live tokens (not revoked, not expired) for a household, newest
 * first. A read, not a Command: it writes nothing and leaves no audit row
 * (the app may not read `mcp_tokens` itself, AD-6), but it keeps the Command
 * region, App Check and sign-in rules. Only the caller's own tokens are ever
 * read, so another member's are never listed.
 */
export const listMcpTokens = onCall(
  { region: COMMAND_REGION, enforceAppCheck: appCheckEnforced() },
  async (request): Promise<{ tokens: McpTokenSummary[] }> => {
    const uid = request.auth?.uid;
    if (uid === undefined) throw new HttpsError('unauthenticated', 'Sign in to continue.');
    const data: unknown = request.data;
    if (!isPlainObject(data) || !hasExactKeys(data, ['household_id'])) throw invalid();
    const hid = data.household_id;
    if (typeof hid !== 'string' || !UUID_V7.test(hid)) throw invalid();

    const app = getApps().find((candidate) => candidate.name === '[DEFAULT]') ?? initializeApp();
    const db = getFirestore(app);
    const [tokenDocs, grantDocs] = await Promise.all([
      db.collection(MCP_TOKENS_COLLECTION).where('uid', '==', uid).where('hid', '==', hid).get(),
      db.collection(MCP_OAUTH_GRANTS_COLLECTION).where('uid', '==', uid).where('hid', '==', hid).get(),
    ]);
    const nowMs = Date.now();
    const tokens: McpTokenSummary[] = [];
    const add = (doc: QueryDocumentSnapshot, kind: McpTokenSummary['kind'], expiryField: string, labelField: string): void => {
      const revoked: unknown = doc.get('revoked_at');
      const expiresAt = isoOf(doc.get(expiryField));
      const createdAt = isoOf(doc.get('created_at'));
      const label: unknown = doc.get(labelField);
      if (revoked !== undefined && revoked !== null) return;
      if (expiresAt === null || createdAt === null || typeof label !== 'string') return;
      if (new Date(expiresAt).getTime() <= nowMs) return;
      tokens.push({
        token_id: doc.id,
        kind,
        label,
        created_at: createdAt,
        expires_at: expiresAt,
        last_used_at: isoOf(doc.get('last_used_at')),
      });
    };
    for (const doc of tokenDocs.docs) add(doc, 'token', 'expires_at', 'label');
    // A grant lives as long as its refresh token; its label is the AI app's name.
    for (const doc of grantDocs.docs) add(doc, 'oauth', 'refresh_expires_at', 'client_name');
    tokens.sort((a, b) => (a.created_at < b.created_at ? 1 : a.created_at > b.created_at ? -1 : 0));
    return { tokens };
  },
);
