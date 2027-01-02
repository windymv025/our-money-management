// The app side of the OAuth connection from claude.ai (Story 14.5, FR-58,
// AD-5, AD-26). `/authorize` of the `mcp` function stores a request in
// `mcp_oauth_requests` and sends the user to the app's consent screen (S43),
// which uses:
//
// `describeMcpAuthorization` `{request_id}` (a read, like `listMcpTokens`)
// returns `{client_name, redirect_host, scopes}` for the screen. A request
// that is missing or expired is `not-found`; one already answered is
// `failed-precondition`.
//
// `approveMcpAuthorization` `{request_id, household_id, decision}` (a
// Command) returns `{redirect_url}`, the address to send the browser back to:
// - `allow`: the caller is an active member of the household, the owner
//   turned AI connections on and the caller consented (`requireMcpAllowed`,
//   the same checks as `createMcpToken`). A one-time code (10 minutes) is
//   stored as its HMAC only, and the URL is the AI app's `redirect_uri` with
//   `code` and `state`. The code is in the response and nowhere else: never
//   in the audit row, the log or an error.
// - `deny`: the URL carries `error=access_denied` and `state`.
// Either way the request is marked answered, so it cannot be used again.
//
// `cleanupMcpOAuth` is the scheduled job that deletes what has expired.
import { getApps, initializeApp } from 'firebase-admin/app';
import {
  getFirestore,
  Timestamp,
  type CollectionReference,
  type Firestore,
  type Query,
} from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/https';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { v7 as uuidv7 } from 'uuid';

import { commandLog } from '../command/logger.ts';
import { omitsJob } from '../command/scheduled_jobs.ts';
import { appCheckEnforced, COMMAND_REGION, defineCommand } from '../command/define_command.ts';
import { requireHouseholdPermission } from '../command/household_access.ts';
import {
  AUTHORIZATION_CODE_LIFETIME_MS,
  newAuthorizationCode,
  DEFAULT_CLIENT_NAME,
} from '../mcp/oauth_provider.ts';
import {
  hashMcpToken,
  MCP_OAUTH_CLIENTS_COLLECTION,
  MCP_OAUTH_CODES_COLLECTION,
  MCP_OAUTH_GRANTS_COLLECTION,
  MCP_OAUTH_REQUESTS_COLLECTION,
  MCP_TOKEN_PEPPER,
} from './mcp_token_store.ts';
import { MAX_LIVE_TOKENS, requireMcpAllowed } from './mcp_tokens.ts';
import { hasExactKeys, isOneOf, isPlainObject, UUID_V7 } from './request_checks.ts';

/** The decisions of `approveMcpAuthorization`. */
export const MCP_AUTHORIZATION_DECISIONS = ['allow', 'deny'] as const;

/** An authorization request id: random base64url, as `/authorize` makes it. */
const REQUEST_ID = /^[A-Za-z0-9_-]{16,64}$/;

/** A checked `approveMcpAuthorization` request. */
export interface ApproveMcpAuthorizationRequest {
  readonly requestId: string;
  readonly householdId: string;
  readonly decision: (typeof MCP_AUTHORIZATION_DECISIONS)[number];
}

/** What `approveMcpAuthorization` returns: where to send the browser next. */
export interface ApproveMcpAuthorizationResponse {
  readonly redirect_url: string;
}

function invalid(): HttpsError {
  // A fixed message: the request data never goes back into the error.
  return new HttpsError('invalid-argument', 'Invalid authorization request.');
}

/** Checks a request: exactly `{request_id, household_id, decision}`. Throws `invalid-argument` otherwise. */
export function parseApproveMcpAuthorizationRequest(data: unknown): ApproveMcpAuthorizationRequest {
  if (!isPlainObject(data) || !hasExactKeys(data, ['decision', 'household_id', 'request_id'])) throw invalid();
  const { request_id: requestId, household_id: householdId, decision } = data;
  if (typeof requestId !== 'string' || !REQUEST_ID.test(requestId)) throw invalid();
  if (typeof householdId !== 'string' || !UUID_V7.test(householdId)) throw invalid();
  if (!isOneOf(MCP_AUTHORIZATION_DECISIONS, decision)) throw invalid();
  return { requestId, householdId, decision };
}

/** The AI app's redirect URI with [params] added. */
function redirectWith(redirectUri: string, params: Record<string, string | null>): string {
  const url = new URL(redirectUri);
  for (const [name, value] of Object.entries(params)) {
    if (value !== null) url.searchParams.set(name, value);
  }
  return url.href;
}

/** Allows or denies an authorization request of an AI app. */
export const approveMcpAuthorization = defineCommand<ApproveMcpAuthorizationRequest, ApproveMcpAuthorizationResponse>({
  name: 'approveMcpAuthorization',
  parse: parseApproveMcpAuthorizationRequest,
  secrets: [MCP_TOKEN_PEPPER],
  async handler({ data, db, uid, writes, setHouseholdId }) {
    const requestRef = db.collection(MCP_OAUTH_REQUESTS_COLLECTION).doc(data.requestId);
    const request = await writes.get(requestRef);
    if (!request.exists) throw new HttpsError('not-found', 'The authorization request was not found.');
    if (request.get('status') !== 'pending') {
      throw new HttpsError('failed-precondition', 'The authorization request was already answered.');
    }
    const expiresAt = request.get('expires_at') as Timestamp | undefined;
    const nowMs = Date.now();
    if (typeof expiresAt?.toMillis !== 'function' || expiresAt.toMillis() <= nowMs) {
      throw new HttpsError('not-found', 'The authorization request has expired.');
    }
    const redirectUri: unknown = request.get('redirect_uri');
    const state: unknown = request.get('state');
    if (typeof redirectUri !== 'string') throw new HttpsError('not-found', 'The authorization request was not found.');
    const stateParam = typeof state === 'string' ? state : null;

    if (data.decision === 'deny') {
      writes.update(requestRef, { status: 'denied', used_at: Timestamp.fromMillis(nowMs) });
      return { redirect_url: redirectWith(redirectUri, { error: 'access_denied', state: stateParam }) };
    }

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

    const grants = await writes.query(
      db.collection(MCP_OAUTH_GRANTS_COLLECTION).where('uid', '==', uid).where('hid', '==', hid),
    );
    const liveGrants = grants.docs.filter((doc) => {
      const revoked: unknown = doc.get('revoked_at');
      const expires = (doc.get('refresh_expires_at') as Timestamp | undefined)?.toMillis() ?? 0;
      return (revoked === undefined || revoked === null) && expires > nowMs;
    });
    if (liveGrants.length >= MAX_LIVE_TOKENS) {
      throw new HttpsError('resource-exhausted', 'Too many live AI connections.');
    }

    const code = newAuthorizationCode();
    const clientName: unknown = request.get('client_name');
    writes.create(db.collection(MCP_OAUTH_CODES_COLLECTION).doc(uuidv7()), {
      code_hash: hashMcpToken(code, MCP_TOKEN_PEPPER.value()),
      client_id: request.get('client_id') as unknown,
      client_name: typeof clientName === 'string' ? clientName : DEFAULT_CLIENT_NAME,
      redirect_uri: redirectUri,
      code_challenge: request.get('code_challenge') as unknown,
      scopes: request.get('scopes') as unknown,
      uid,
      hid,
      membership_id: caller.membershipId,
      created_at: Timestamp.fromMillis(nowMs),
      expires_at: Timestamp.fromMillis(nowMs + AUTHORIZATION_CODE_LIFETIME_MS),
      used_at: null,
      grant_id: null,
    });
    writes.update(requestRef, { status: 'approved', used_at: Timestamp.fromMillis(nowMs), uid, hid });
    return { redirect_url: redirectWith(redirectUri, { code, state: stateParam }) };
  },
});

/** What `describeMcpAuthorization` returns for the consent screen. */
export interface McpAuthorizationSummary {
  /** The name the AI app declared for itself. */
  readonly client_name: string;
  /** The host the browser goes back to, for the member to check. */
  readonly redirect_host: string;
  readonly scopes: string[];
}

/**
 * Describes an authorization request for the consent screen. A read, not a
 * Command: it writes nothing and leaves no audit row (the app may not read
 * `mcp_oauth_requests`, AD-6), but it keeps the Command region, App Check and
 * sign-in rules.
 */
export const describeMcpAuthorization = onCall(
  { region: COMMAND_REGION, enforceAppCheck: appCheckEnforced() },
  async (request): Promise<McpAuthorizationSummary> => {
    if (request.auth?.uid === undefined) throw new HttpsError('unauthenticated', 'Sign in to continue.');
    const data: unknown = request.data;
    if (!isPlainObject(data) || !hasExactKeys(data, ['request_id'])) throw invalid();
    const requestId = data.request_id;
    if (typeof requestId !== 'string' || !REQUEST_ID.test(requestId)) throw invalid();

    const app = getApps().find((candidate) => candidate.name === '[DEFAULT]') ?? initializeApp();
    const doc = await getFirestore(app).collection(MCP_OAUTH_REQUESTS_COLLECTION).doc(requestId).get();
    const expiresAt: unknown = doc.get('expires_at');
    const redirectUri: unknown = doc.get('redirect_uri');
    const clientName: unknown = doc.get('client_name');
    const scopes: unknown = doc.get('scopes');
    if (!doc.exists || !(expiresAt instanceof Timestamp) || expiresAt.toMillis() <= Date.now() || typeof redirectUri !== 'string') {
      throw new HttpsError('not-found', 'The authorization request was not found or has expired.');
    }
    if (doc.get('status') !== 'pending') {
      throw new HttpsError('failed-precondition', 'The authorization request was already answered.');
    }
    return {
      client_name: typeof clientName === 'string' ? clientName : DEFAULT_CLIENT_NAME,
      redirect_host: new URL(redirectUri).host,
      scopes: Array.isArray(scopes) ? scopes.filter((scope): scope is string => typeof scope === 'string') : [],
    };
  },
);

/** How often the clean-up runs (App Engine cron syntax). */
export const CLEANUP_MCP_OAUTH_SCHEDULE = 'every 24 hours';

/** Name used in the log. */
export const CLEANUP_MCP_OAUTH = 'cleanupMcpOAuth';

/** A client or a revoked grant is kept this long after its last use or revocation. */
export const MCP_OAUTH_KEEP_MS = 30 * 24 * 60 * 60 * 1000;

const DELETE_BATCH = 400;

async function deleteAll(db: Firestore, query: Query): Promise<number> {
  let deleted = 0;
  for (;;) {
    const snapshot = await query.limit(DELETE_BATCH).get();
    if (snapshot.empty) return deleted;
    const batch = db.batch();
    for (const doc of snapshot.docs) batch.delete(doc.ref);
    await batch.commit();
    deleted += snapshot.size;
  }
}

/**
 * Deletes what the OAuth flow no longer needs at [now]: expired requests and
 * codes, grants whose refresh token expired or that were revoked more than 30
 * days ago, and clients unused for 30 days. Returns how many documents of
 * each kind. Safe to run again.
 */
export async function cleanupMcpOAuthRecords(
  db: Firestore,
  now: Date = new Date(),
): Promise<{ requests: number; codes: number; grants: number; clients: number }> {
  const at = Timestamp.fromDate(now);
  const cutoff = Timestamp.fromMillis(now.getTime() - MCP_OAUTH_KEEP_MS);
  const col = (name: string): CollectionReference => db.collection(name);
  const requests = await deleteAll(db, col(MCP_OAUTH_REQUESTS_COLLECTION).where('expires_at', '<=', at));
  const codes = await deleteAll(db, col(MCP_OAUTH_CODES_COLLECTION).where('expires_at', '<=', at));
  const grants =
    (await deleteAll(db, col(MCP_OAUTH_GRANTS_COLLECTION).where('refresh_expires_at', '<=', at))) +
    (await deleteAll(db, col(MCP_OAUTH_GRANTS_COLLECTION).where('revoked_at', '<=', cutoff)));
  const clients = await deleteAll(db, col(MCP_OAUTH_CLIENTS_COLLECTION).where('last_used_at', '<=', cutoff));
  return { requests, codes, grants, clients };
}

/** The scheduled function; exported from `src/index.ts`. */
export const cleanupMcpOAuth = onSchedule(
  {
    schedule: CLEANUP_MCP_OAUTH_SCHEDULE,
    omit: omitsJob('cleanupMcpOAuth', process.env['GCLOUD_PROJECT']),
    timeZone: 'Asia/Ho_Chi_Minh',
    region: COMMAND_REGION,
    timeoutSeconds: 120,
    maxInstances: 1,
  },
  async () => {
    const app = getApps().find((candidate) => candidate.name === '[DEFAULT]') ?? initializeApp();
    const started = Date.now();
    const counts = await cleanupMcpOAuthRecords(getFirestore(app));
    const total = counts.requests + counts.codes + counts.grants + counts.clients;
    if (total > 0) {
      commandLog.write({
        severity: 'INFO',
        message: 'command_succeeded',
        command: CLEANUP_MCP_OAUTH,
        deleted_count: total,
        duration_ms: Date.now() - started,
      });
    }
  },
);
