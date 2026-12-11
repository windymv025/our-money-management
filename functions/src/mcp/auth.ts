// Authentication of one MCP request (Story 14.2, AD-26): the bearer token is
// found by its HMAC, then everything that decides what the caller may do is
// read again from Firestore, so a change takes effect on the next request.
import { timingSafeEqual } from 'node:crypto';

import type { DocumentSnapshot, Firestore, Timestamp } from 'firebase-admin/firestore';

import { accessOf, type HouseholdAccess, type HouseholdRole, HOUSEHOLD_ROLES } from '../command/household_access.ts';
import {
  hashMcpToken,
  MCP_OAUTH_ACCESS_PREFIX,
  MCP_OAUTH_GRANTS_COLLECTION,
  MCP_SCOPE_PROPOSE,
  MCP_TOKEN_PREFIX,
  MCP_TOKENS_COLLECTION,
} from '../commands/mcp_token_store.ts';
import { APP_CONFIG_PATH } from '../commands/record_consent.ts';

/** Why a request is refused: 401 for a bad token, 403 for a caller who may no longer connect. */
export class McpAuthError extends Error {
  readonly status: 401 | 403;
  readonly reason: string;
  /** The token that was found, when it was, for the log. */
  readonly tokenId: string | undefined;

  constructor(status: 401 | 403, reason: string, tokenId?: string) {
    super(reason);
    this.name = 'McpAuthError';
    this.status = status;
    this.reason = reason;
    this.tokenId = tokenId;
  }
}

/** Who a valid request speaks for. */
export interface McpContext {
  /** The id of the credential: a personal token's, or an OAuth grant's. */
  readonly tokenId: string;
  /** `token`: a personal access token (`mcp_tokens`); `oauth`: an OAuth grant (`mcp_oauth_grants`, Story 14.5). */
  readonly source: 'token' | 'oauth';
  /** Whether the credential may use the `propose_*` tools (always for a personal token). */
  readonly canPropose: boolean;
  readonly uid: string;
  readonly hid: string;
  readonly membershipId: string;
  readonly displayName: string;
  readonly role: HouseholdRole;
  readonly access: HouseholdAccess;
  /** `config/app.mcp_rate_limit_per_minute`, or the default. */
  readonly rateLimitPerMinute: number;
  /** `config/app.mcp_max_pending_proposals`, or the default. */
  readonly maxPendingProposals: number;
  /** The AI app the token was named for, when it was. */
  readonly clientName: string | null;
}

/** Calls a token may make per minute when `config/app` sets no limit. */
export const DEFAULT_RATE_LIMIT_PER_MINUTE = 60;

/** Proposals that may wait at once, per member, when `config/app` sets no limit. */
export const DEFAULT_MAX_PENDING_PROPOSALS = 100;

function positiveInt(value: unknown, fallback: number): number {
  return typeof value === 'number' && Number.isSafeInteger(value) && value > 0 ? value : fallback;
}

const BEARER = /^Bearer ([^\s]+)$/i;

/** The token of an `Authorization` header, or `undefined`. */
export function bearerTokenOf(header: string | undefined): string | undefined {
  const match = header === undefined ? null : BEARER.exec(header);
  return match?.[1];
}

function isSet(value: unknown): boolean {
  return value !== undefined && value !== null;
}

export function sameHash(a: string, b: string): boolean {
  const left = Buffer.from(a);
  const right = Buffer.from(b);
  return left.length === right.length && timingSafeEqual(left, right);
}

/**
 * Checks [header] and the caller's standing, and returns the context of the
 * request. Throws [McpAuthError]: 401 when the token is missing, unknown,
 * expired or revoked; 403 when the token is fine but the caller may not
 * connect now. Takes a personal token (`om_pat_`) or the access token of an
 * OAuth grant (`om_oat_`, Story 14.5).
 */
export async function authenticateMcpRequest(
  db: Firestore,
  header: string | undefined,
  pepper: string,
  nowMs: number = Date.now(),
): Promise<McpContext> {
  const token = bearerTokenOf(header);
  const oauth = token?.startsWith(MCP_OAUTH_ACCESS_PREFIX) === true;
  if (token === undefined || !(oauth || token.startsWith(MCP_TOKEN_PREFIX))) {
    throw new McpAuthError(401, 'A bearer token is needed.');
  }
  const hash = hashMcpToken(token, pepper);
  const collection = oauth ? MCP_OAUTH_GRANTS_COLLECTION : MCP_TOKENS_COLLECTION;
  const hashField = oauth ? 'access_hash' : 'token_hash';
  const found = await db.collection(collection).where(hashField, '==', hash).limit(1).get();
  const doc = found.docs[0];
  const storedHash: unknown = doc?.get(hashField);
  if (doc === undefined || typeof storedHash !== 'string' || !sameHash(storedHash, hash)) {
    throw new McpAuthError(401, 'The token is not valid.');
  }
  const expiresAt = doc.get(oauth ? 'access_expires_at' : 'expires_at') as Timestamp | undefined;
  if (isSet(doc.get('revoked_at')) || typeof expiresAt?.toMillis !== 'function' || expiresAt.toMillis() <= nowMs) {
    throw new McpAuthError(401, 'The token is expired or revoked.');
  }
  return standingOf(db, doc, oauth ? 'oauth' : 'token');
}

/** Reads everything that decides what the holder of [doc] may do, and refuses when it is no longer allowed. */
async function standingOf(db: Firestore, doc: DocumentSnapshot, source: McpContext['source']): Promise<McpContext> {
  const uid: unknown = doc.get('uid');
  const hid: unknown = doc.get('hid');
  const membershipId: unknown = doc.get('membership_id');
  if (typeof uid !== 'string' || typeof hid !== 'string' || typeof membershipId !== 'string') {
    throw new McpAuthError(401, 'The token is not valid.');
  }
  const scopes: unknown = doc.get('scopes');

  const householdRef = db.collection('households').doc(hid);
  const [config, user, household, member, integrations] = await Promise.all([
    db.collection(APP_CONFIG_PATH.collection).doc(APP_CONFIG_PATH.id).get(),
    db.collection('users').doc(uid).get(),
    householdRef.get(),
    householdRef.collection('members').doc(uid).get(),
    householdRef.collection('settings').doc('integrations').get(),
  ]);

  if (config.get('mcp_enabled') === false) {
    throw new McpAuthError(403, 'AI connections are switched off for the service.', doc.id);
  }
  if (isSet(user.get('deleted_at'))) throw new McpAuthError(403, 'The account was deleted.', doc.id);
  if (!household.exists || isSet(household.get('deleted_at'))) {
    throw new McpAuthError(403, 'The household does not exist.', doc.id);
  }
  const role: unknown = member.get('role');
  if (
    !member.exists ||
    member.get('status') !== 'active' ||
    member.get('membership_id') !== membershipId ||
    typeof role !== 'string' ||
    !(HOUSEHOLD_ROLES as readonly string[]).includes(role)
  ) {
    throw new McpAuthError(403, 'The member is no longer active in the household.', doc.id);
  }
  if (integrations.get('mcp_enabled') !== true) {
    throw new McpAuthError(403, 'AI connections are off for this household.', doc.id);
  }

  const clientName: unknown = doc.get('client_name');
  const typedRole = role as HouseholdRole;
  const displayName: unknown = member.get('display_name');
  return {
    tokenId: doc.id,
    source,
    canPropose: source === 'token' || (Array.isArray(scopes) && scopes.includes(MCP_SCOPE_PROPOSE)),
    uid,
    hid,
    membershipId,
    displayName: typeof displayName === 'string' ? displayName : '',
    role: typedRole,
    access: accessOf(typedRole, member.get('write_locked') === true),
    rateLimitPerMinute: positiveInt(config.get('mcp_rate_limit_per_minute'), DEFAULT_RATE_LIMIT_PER_MINUTE),
    maxPendingProposals: positiveInt(config.get('mcp_max_pending_proposals'), DEFAULT_MAX_PENDING_PROPOSALS),
    clientName: typeof clientName === 'string' && clientName !== '' ? clientName : null,
  };
}
