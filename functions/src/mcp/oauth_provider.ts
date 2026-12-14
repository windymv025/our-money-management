// The OAuth 2.1 authorization server of the `mcp` function (Story 14.5,
// AD-26), for connectors such as claude.ai that cannot paste a personal
// token. It is the SDK's `OAuthServerProvider` on Firestore. The collections
// are server only (firestore.rules):
// - `mcp_oauth_clients/{client_id}`: clients registered with RFC 7591;
// - `mcp_oauth_requests/{request_id}`: one authorization request, waiting for
//   the member to allow or deny it in the app (S43);
// - `mcp_oauth_codes/{id}`: the one-time code `approveMcpAuthorization`
//   issues (HMAC only, 10 minutes);
// - `mcp_oauth_grants/{grant_id}`: one connection, with the HMACs of its
//   access token (1 hour) and its refresh token (30 days, rotating).
// A token or code is stored only as the HMAC-SHA256 of it with
// `MCP_TOKEN_PEPPER`, and never goes into a log, an audit row or an error.
import { randomBytes } from 'node:crypto';

import type { Response } from 'express';
import {
  FieldValue,
  Timestamp,
  type DocumentReference,
  type DocumentSnapshot,
  type Firestore,
} from 'firebase-admin/firestore';
import type { OAuthRegisteredClientsStore } from '@modelcontextprotocol/sdk/server/auth/clients.js';
import {
  CustomOAuthError,
  InvalidGrantError,
  InvalidScopeError,
  InvalidTokenError,
  ServerError,
} from '@modelcontextprotocol/sdk/server/auth/errors.js';
import type { AuthorizationParams, OAuthServerProvider } from '@modelcontextprotocol/sdk/server/auth/provider.js';
import type { AuthInfo } from '@modelcontextprotocol/sdk/server/auth/types.js';
import type {
  OAuthClientInformationFull,
  OAuthTokenRevocationRequest,
  OAuthTokens,
} from '@modelcontextprotocol/sdk/shared/auth.js';
import { v7 as uuidv7 } from 'uuid';

import {
  hashMcpToken,
  MCP_OAUTH_ACCESS_PREFIX,
  MCP_OAUTH_CLIENTS_COLLECTION,
  MCP_OAUTH_CODE_PREFIX,
  MCP_OAUTH_CODES_COLLECTION,
  MCP_OAUTH_GRANTS_COLLECTION,
  MCP_OAUTH_REFRESH_PREFIX,
  MCP_OAUTH_REQUESTS_COLLECTION,
  MCP_SCOPE_READ,
  MCP_SCOPES,
} from '../commands/mcp_token_store.ts';
import { APP_CONFIG_PATH } from '../commands/record_consent.ts';
import { runeLength, takeRunes } from '../commands/request_checks.ts';
import { sameHash } from './auth.ts';

/** Life of an access token, an authorization code, an authorization request, and a refresh token. */
export const ACCESS_TOKEN_LIFETIME_MS = 60 * 60 * 1000;
export const AUTHORIZATION_CODE_LIFETIME_MS = 10 * 60 * 1000;
export const AUTHORIZATION_REQUEST_LIFETIME_MS = 10 * 60 * 1000;
export const REFRESH_TOKEN_LIFETIME_MS = 30 * 24 * 60 * 60 * 1000;

/** Longest AI app name kept, in characters; the name is declared by the client itself. */
export const CLIENT_NAME_MAX_LENGTH = 60;

/** The most redirect URIs one client may register. */
const MAX_REDIRECT_URIS = 10;

/** The path of the app's consent screen (S43), under `config/app.web_origin`. */
export const MCP_AUTHORIZE_WEB_PATH = '/connect-ai';

const LOOPBACK_HOSTS = ['localhost', '127.0.0.1'];

/** Whether [value] is a redirect URI a client may register: `https`, or `http` to `localhost` / `127.0.0.1`; no fragment or user info. */
export function isAllowedRedirectUri(value: string): boolean {
  let url: URL;
  try {
    url = new URL(value);
  } catch {
    return false;
  }
  if (url.hash !== '' || url.username !== '' || url.password !== '') return false;
  if (url.protocol === 'https:') return true;
  return url.protocol === 'http:' && LOOPBACK_HOSTS.includes(url.hostname);
}

/** The origin of `config/app.web_origin` when it is `https` (or `http` to a loopback host); `undefined` otherwise. */
export function parseWebOrigin(value: unknown): string | undefined {
  if (typeof value !== 'string') return undefined;
  try {
    const url = new URL(value);
    const ok = url.protocol === 'https:' || (url.protocol === 'http:' && LOOPBACK_HOSTS.includes(url.hostname));
    return ok ? url.origin : undefined;
  } catch {
    return undefined;
  }
}

/** A name the AI app declared, cleaned: no control characters, at most [CLIENT_NAME_MAX_LENGTH] characters; `undefined` when empty. */
export function cleanClientName(value: unknown): string | undefined {
  if (typeof value !== 'string') return undefined;
  // eslint-disable-next-line no-control-regex
  const cleaned = value.replace(/[\u0000-\u001f\u007f-\u009f]/g, ' ').replace(/\s+/g, ' ').trim();
  if (cleaned === '') return undefined;
  return runeLength(cleaned) > CLIENT_NAME_MAX_LENGTH ? takeRunes(cleaned, CLIENT_NAME_MAX_LENGTH) : cleaned;
}

/** The name shown for a client that declared none. */
export const DEFAULT_CLIENT_NAME = 'AI app';

function secret(prefix: string): string {
  return `${prefix}${randomBytes(32).toString('base64url')}`;
}

/** A new one-time authorization code: it only goes into the redirect back to the AI app. */
export function newAuthorizationCode(): string {
  return secret(MCP_OAUTH_CODE_PREFIX);
}

function isSet(value: unknown): boolean {
  return value !== undefined && value !== null;
}

function millisOf(value: unknown): number {
  return value instanceof Timestamp ? value.toMillis() : 0;
}

/** Scopes of a request: the supported ones asked for (all of them when none), `ledger:read` always. */
function grantedScopes(requested: readonly string[] | undefined): string[] {
  const asked = (requested ?? []).filter((scope) => scope !== '');
  for (const scope of asked) {
    if (!(MCP_SCOPES as readonly string[]).includes(scope)) throw new InvalidScopeError('Unsupported scope.');
  }
  if (asked.length === 0) return [...MCP_SCOPES];
  return MCP_SCOPES.filter((scope) => scope === MCP_SCOPE_READ || asked.includes(scope));
}

function scopesOf(value: unknown): string[] {
  return Array.isArray(value) ? value.filter((scope): scope is string => typeof scope === 'string') : [MCP_SCOPE_READ];
}

function tokensOf(access: string, refresh: string, scopes: readonly string[]): OAuthTokens {
  return {
    access_token: access,
    token_type: 'Bearer',
    expires_in: ACCESS_TOKEN_LIFETIME_MS / 1000,
    refresh_token: refresh,
    scope: scopes.join(' '),
  };
}

/** What the provider needs from its host. */
export interface OAuthProviderDeps {
  readonly db: Firestore;
  /** The token pepper, read from the secret at request time. */
  readonly pepper: () => string;
}

/** The OAuth server of the `mcp` function on Firestore. */
export class FirestoreOAuthProvider implements OAuthServerProvider {
  readonly #db: Firestore;
  readonly #pepper: () => string;

  constructor(deps: OAuthProviderDeps) {
    this.#db = deps.db;
    this.#pepper = deps.pepper;
  }

  #hash(token: string): string {
    return hashMcpToken(token, this.#pepper());
  }

  /** The document of [collection] whose [field] holds the HMAC of [token], when the stored hash matches in constant time. */
  async #find(collection: string, field: string, token: string): Promise<DocumentSnapshot | undefined> {
    const hash = this.#hash(token);
    const found = await this.#db.collection(collection).where(field, '==', hash).limit(1).get();
    const doc = found.docs[0];
    const stored: unknown = doc?.get(field);
    return doc !== undefined && typeof stored === 'string' && sameHash(stored, hash) ? doc : undefined;
  }

  get clientsStore(): OAuthRegisteredClientsStore {
    const db = this.#db;
    return {
      async getClient(clientId: string): Promise<OAuthClientInformationFull | undefined> {
        if (clientId === '' || clientId.includes('/')) return undefined;
        const doc = await db.collection(MCP_OAUTH_CLIENTS_COLLECTION).doc(clientId).get();
        const info: unknown = doc.get('info');
        return doc.exists && typeof info === 'object' && info !== null
          ? (info as OAuthClientInformationFull)
          : undefined;
      },

      async registerClient(client): Promise<OAuthClientInformationFull> {
        const full = client as OAuthClientInformationFull;
        const uris = full.redirect_uris;
        if (uris.length === 0 || uris.length > MAX_REDIRECT_URIS || !uris.every((uri) => isAllowedRedirectUri(uri))) {
          throw new CustomOAuthError(
            'invalid_redirect_uri',
            'Redirect URIs must be https, or http to localhost or 127.0.0.1.',
          );
        }
        const clientId = full.client_id;
        // Only what the endpoints use is kept; the name is cleaned, since the client declares it.
        const kept: Record<string, unknown> = {
          client_id: clientId,
          client_id_issued_at: full.client_id_issued_at,
          client_secret: full.client_secret,
          client_secret_expires_at: full.client_secret_expires_at,
          redirect_uris: [...uris],
          token_endpoint_auth_method: full.token_endpoint_auth_method,
          grant_types: full.grant_types,
          response_types: full.response_types,
          client_name: cleanClientName(full.client_name),
          scope: full.scope,
        };
        const info = JSON.parse(JSON.stringify(kept)) as OAuthClientInformationFull;
        await db.collection(MCP_OAUTH_CLIENTS_COLLECTION).doc(clientId).set({
          client_id: clientId,
          info,
          created_at: FieldValue.serverTimestamp(),
          last_used_at: FieldValue.serverTimestamp(),
        });
        return info;
      },
    };
  }

  async authorize(client: OAuthClientInformationFull, params: AuthorizationParams, res: Response): Promise<void> {
    const config = await this.#db.collection(APP_CONFIG_PATH.collection).doc(APP_CONFIG_PATH.id).get();
    const webOrigin = parseWebOrigin(config.get('web_origin'));
    if (webOrigin === undefined) throw new ServerError('The sign-in page is not set up.');
    const scopes = grantedScopes(params.scopes);

    const requestId = randomBytes(24).toString('base64url');
    const nowMs = Date.now();
    await this.#db
      .collection(MCP_OAUTH_REQUESTS_COLLECTION)
      .doc(requestId)
      .set({
        id: requestId,
        client_id: client.client_id,
        client_name: cleanClientName(client.client_name) ?? DEFAULT_CLIENT_NAME,
        redirect_uri: params.redirectUri,
        code_challenge: params.codeChallenge,
        state: params.state ?? null,
        scopes,
        status: 'pending',
        created_at: Timestamp.fromMillis(nowMs),
        expires_at: Timestamp.fromMillis(nowMs + AUTHORIZATION_REQUEST_LIFETIME_MS),
        used_at: null,
      });
    await this.#db
      .collection(MCP_OAUTH_CLIENTS_COLLECTION)
      .doc(client.client_id)
      .set({ last_used_at: FieldValue.serverTimestamp() }, { merge: true });

    const target = new URL(MCP_AUTHORIZE_WEB_PATH, webOrigin);
    target.searchParams.set('request', requestId);
    res.redirect(302, target.href);
  }

  async challengeForAuthorizationCode(client: OAuthClientInformationFull, authorizationCode: string): Promise<string> {
    const code = await this.#find(MCP_OAUTH_CODES_COLLECTION, 'code_hash', authorizationCode);
    const challenge: unknown = code?.get('code_challenge');
    if (code === undefined || code.get('client_id') !== client.client_id || typeof challenge !== 'string') {
      throw new InvalidGrantError('The code is not valid.');
    }
    if (isSet(code.get('used_at'))) {
      // A code used twice: the first use made a grant, which may be in the wrong hands.
      await this.#revokeGrant(code.get('grant_id'));
      throw new InvalidGrantError('The code was already used.');
    }
    if (millisOf(code.get('expires_at')) <= Date.now()) throw new InvalidGrantError('The code has expired.');
    return challenge;
  }

  async exchangeAuthorizationCode(
    client: OAuthClientInformationFull,
    authorizationCode: string,
    _codeVerifier?: string,
    redirectUri?: string,
  ): Promise<OAuthTokens> {
    const hash = this.#hash(authorizationCode);
    const access = secret(MCP_OAUTH_ACCESS_PREFIX);
    const refresh = secret(MCP_OAUTH_REFRESH_PREFIX);
    const accessHash = this.#hash(access);
    const refreshHash = this.#hash(refresh);
    const db = this.#db;

    const outcome = await db.runTransaction(async (transaction) => {
      const found = await transaction.get(
        db.collection(MCP_OAUTH_CODES_COLLECTION).where('code_hash', '==', hash).limit(1),
      );
      const code = found.docs[0];
      if (code === undefined || code.get('client_id') !== client.client_id) return { kind: 'invalid' } as const;
      const stored: unknown = code.get('code_hash');
      if (typeof stored !== 'string' || !sameHash(stored, hash)) return { kind: 'invalid' } as const;
      if (isSet(code.get('used_at'))) return { kind: 'reused', grantId: code.get('grant_id') as unknown } as const;
      const nowMs = Date.now();
      if (millisOf(code.get('expires_at')) <= nowMs) return { kind: 'invalid' } as const;
      if (redirectUri !== code.get('redirect_uri')) return { kind: 'invalid' } as const;

      const uid: unknown = code.get('uid');
      const hid: unknown = code.get('hid');
      const membershipId: unknown = code.get('membership_id');
      if (typeof uid !== 'string' || typeof hid !== 'string' || typeof membershipId !== 'string') {
        return { kind: 'invalid' } as const;
      }
      // The member may have left in the minutes since they allowed it.
      const member = await transaction.get(db.collection('households').doc(hid).collection('members').doc(uid));
      if (member.get('status') !== 'active' || member.get('membership_id') !== membershipId) {
        return { kind: 'invalid' } as const;
      }

      const grantId = uuidv7();
      const scopes = scopesOf(code.get('scopes'));
      transaction.create(db.collection(MCP_OAUTH_GRANTS_COLLECTION).doc(grantId), {
        id: grantId,
        uid,
        hid,
        membership_id: membershipId,
        client_id: client.client_id,
        client_name: code.get('client_name') as unknown,
        scopes,
        created_at: Timestamp.fromMillis(nowMs),
        access_hash: accessHash,
        access_expires_at: Timestamp.fromMillis(nowMs + ACCESS_TOKEN_LIFETIME_MS),
        refresh_hash: refreshHash,
        refresh_expires_at: Timestamp.fromMillis(nowMs + REFRESH_TOKEN_LIFETIME_MS),
        prev_refresh_hash: null,
        last_used_at: null,
        revoked_at: null,
        server_updated_at: FieldValue.serverTimestamp(),
      });
      transaction.update(code.ref, { used_at: Timestamp.fromMillis(nowMs), grant_id: grantId });
      transaction.set(
        db.collection(MCP_OAUTH_CLIENTS_COLLECTION).doc(client.client_id),
        { last_used_at: FieldValue.serverTimestamp() },
        { merge: true },
      );
      return { kind: 'ok', scopes } as const;
    });

    if (outcome.kind === 'reused') {
      await this.#revokeGrant(outcome.grantId);
      throw new InvalidGrantError('The code was already used.');
    }
    if (outcome.kind === 'invalid') throw new InvalidGrantError('The code is not valid.');
    return tokensOf(access, refresh, outcome.scopes);
  }

  async exchangeRefreshToken(
    client: OAuthClientInformationFull,
    refreshToken: string,
    scopes?: string[],
  ): Promise<OAuthTokens> {
    const hash = this.#hash(refreshToken);
    const access = secret(MCP_OAUTH_ACCESS_PREFIX);
    const refresh = secret(MCP_OAUTH_REFRESH_PREFIX);
    const accessHash = this.#hash(access);
    const refreshHash = this.#hash(refresh);
    const db = this.#db;
    const grants = db.collection(MCP_OAUTH_GRANTS_COLLECTION);

    const outcome = await db.runTransaction(async (transaction) => {
      const current = (await transaction.get(grants.where('refresh_hash', '==', hash).limit(1))).docs[0];
      const previous =
        current === undefined
          ? (await transaction.get(grants.where('prev_refresh_hash', '==', hash).limit(1))).docs[0]
          : undefined;
      const grant = current ?? previous;
      if (grant === undefined || grant.get('client_id') !== client.client_id) return { kind: 'invalid' } as const;
      const stored: unknown = grant.get(current === undefined ? 'prev_refresh_hash' : 'refresh_hash');
      if (typeof stored !== 'string' || !sameHash(stored, hash)) return { kind: 'invalid' } as const;
      if (isSet(grant.get('revoked_at'))) return { kind: 'invalid' } as const;
      const nowMs = Date.now();

      if (current === undefined) {
        // An old refresh token again: someone holds a copy, so the whole grant ends.
        transaction.update(grant.ref, {
          revoked_at: Timestamp.fromMillis(nowMs),
          server_updated_at: FieldValue.serverTimestamp(),
        });
        return { kind: 'reused' } as const;
      }
      if (millisOf(grant.get('refresh_expires_at')) <= nowMs) return { kind: 'invalid' } as const;

      const held = scopesOf(grant.get('scopes'));
      let next = held;
      if (scopes !== undefined && scopes.length > 0) {
        if (!scopes.every((scope) => held.includes(scope))) return { kind: 'scope' } as const;
        next = held.filter((scope) => scope === MCP_SCOPE_READ || scopes.includes(scope));
      }
      transaction.update(grant.ref, {
        scopes: next,
        access_hash: accessHash,
        access_expires_at: Timestamp.fromMillis(nowMs + ACCESS_TOKEN_LIFETIME_MS),
        refresh_hash: refreshHash,
        refresh_expires_at: Timestamp.fromMillis(nowMs + REFRESH_TOKEN_LIFETIME_MS),
        prev_refresh_hash: hash,
        server_updated_at: FieldValue.serverTimestamp(),
      });
      transaction.set(
        db.collection(MCP_OAUTH_CLIENTS_COLLECTION).doc(client.client_id),
        { last_used_at: FieldValue.serverTimestamp() },
        { merge: true },
      );
      return { kind: 'ok', scopes: next } as const;
    });

    if (outcome.kind === 'scope') throw new InvalidScopeError('The scope is wider than the grant.');
    if (outcome.kind !== 'ok') throw new InvalidGrantError('The refresh token is not valid.');
    return tokensOf(access, refresh, outcome.scopes);
  }

  async verifyAccessToken(token: string): Promise<AuthInfo> {
    const grant = await this.#find(MCP_OAUTH_GRANTS_COLLECTION, 'access_hash', token);
    const expiresAt = millisOf(grant?.get('access_expires_at'));
    if (grant === undefined || isSet(grant.get('revoked_at')) || expiresAt <= Date.now()) {
      throw new InvalidTokenError('The token is not valid.');
    }
    return {
      token,
      clientId: grant.get('client_id') as string,
      scopes: scopesOf(grant.get('scopes')),
      expiresAt: Math.floor(expiresAt / 1000),
    };
  }

  async revokeToken(client: OAuthClientInformationFull, request: OAuthTokenRevocationRequest): Promise<void> {
    for (const field of ['access_hash', 'refresh_hash', 'prev_refresh_hash']) {
      const grant = await this.#find(MCP_OAUTH_GRANTS_COLLECTION, field, request.token);
      if (grant === undefined || grant.get('client_id') !== client.client_id) continue;
      await this.#revokeGrant(grant.id);
      return;
    }
  }

  /** Sets `revoked_at` on grant [grantId] unless it already is; nothing for an unknown id. */
  async #revokeGrant(grantId: unknown): Promise<void> {
    if (typeof grantId !== 'string' || grantId === '' || grantId.includes('/')) return;
    const ref: DocumentReference = this.#db.collection(MCP_OAUTH_GRANTS_COLLECTION).doc(grantId);
    await this.#db.runTransaction(async (transaction) => {
      const grant = await transaction.get(ref);
      if (!grant.exists || isSet(grant.get('revoked_at'))) return;
      transaction.update(ref, {
        revoked_at: FieldValue.serverTimestamp(),
        server_updated_at: FieldValue.serverTimestamp(),
      });
    });
  }
}
