// What the MCP token Commands share (Story 14.1, FR-58, AD-26): the
// `mcp_tokens` collection, the token format and its HMAC, and the revocation
// of the live tokens of a member or a household. Only the server touches the
// collection (firestore.rules).
import { createHmac } from 'node:crypto';

import type { DocumentReference, Firestore, Query } from 'firebase-admin/firestore';
import { FieldValue } from 'firebase-admin/firestore';
import { defineSecret } from 'firebase-functions/params';

import type { CommandWrites } from '../command/define_command.ts';

/** Root collection of the MCP access tokens. */
export const MCP_TOKENS_COLLECTION = 'mcp_tokens';

/** Root collections of the OAuth side (Story 14.5): clients, authorization requests, one-time codes, grants. */
export const MCP_OAUTH_CLIENTS_COLLECTION = 'mcp_oauth_clients';
export const MCP_OAUTH_REQUESTS_COLLECTION = 'mcp_oauth_requests';
export const MCP_OAUTH_CODES_COLLECTION = 'mcp_oauth_codes';
export const MCP_OAUTH_GRANTS_COLLECTION = 'mcp_oauth_grants';

/** Every personal access token starts with this. */
export const MCP_TOKEN_PREFIX = 'om_pat_';

/** Prefixes of the OAuth secrets (Story 14.5): access token, refresh token, authorization code. */
export const MCP_OAUTH_ACCESS_PREFIX = 'om_oat_';
export const MCP_OAUTH_REFRESH_PREFIX = 'om_ort_';
export const MCP_OAUTH_CODE_PREFIX = 'om_oac_';

/** The scopes of an OAuth grant: read the ledger, and propose changes to it. */
export const MCP_SCOPE_READ = 'ledger:read';
export const MCP_SCOPE_PROPOSE = 'ledger:propose';
export const MCP_SCOPES = [MCP_SCOPE_READ, MCP_SCOPE_PROPOSE] as const;

/** The secret (Secret Manager) mixed into every token HMAC. */
export const MCP_TOKEN_PEPPER = defineSecret('MCP_TOKEN_PEPPER');

/**
 * HMAC-SHA256 (hex) of [token] with [pepper]: the only form of a token that
 * is stored. Fails when [pepper] is empty, so a missing secret never gives
 * a weak hash.
 */
export function hashMcpToken(token: string, pepper: string): string {
  if (pepper === '') throw new Error('MCP token pepper is not set.');
  return createHmac('sha256', pepper).update(token).digest('hex');
}

/** Both kinds of connection of a member: personal tokens and OAuth grants (Story 14.5). */
const CONNECTION_COLLECTIONS = [MCP_TOKENS_COLLECTION, MCP_OAUTH_GRANTS_COLLECTION] as const;

/** The connections of [filter] in [collection], as a query: `revoked_at` is checked by the caller. */
function connectionsQuery(db: Firestore, filter: { uid?: string; hid?: string }, collection: string): Query {
  let query: Query = db.collection(collection);
  if (filter.uid !== undefined) query = query.where('uid', '==', filter.uid);
  if (filter.hid !== undefined) query = query.where('hid', '==', filter.hid);
  return query;
}

function isUnrevoked(revokedAt: unknown): boolean {
  return revokedAt === undefined || revokedAt === null;
}

/**
 * The references of the tokens and OAuth grants of [filter] that are not
 * revoked yet, read inside the Command's transaction: call it with the
 * Command's other reads, before the first write.
 */
export async function readUnrevokedTokens(
  db: Firestore,
  writes: CommandWrites,
  filter: { uid?: string; hid?: string },
): Promise<DocumentReference[]> {
  const refs: DocumentReference[] = [];
  for (const collection of CONNECTION_COLLECTIONS) {
    const snapshot = await writes.query(connectionsQuery(db, filter, collection));
    for (const doc of snapshot.docs) if (isUnrevoked(doc.get('revoked_at'))) refs.push(doc.ref);
  }
  return refs;
}

/** Sets `revoked_at` on [refs], inside the Command's transaction. */
export function revokeTokens(writes: CommandWrites, refs: readonly DocumentReference[]): void {
  for (const ref of refs) writes.update(ref, { revoked_at: FieldValue.serverTimestamp() });
}

/**
 * Revokes every live token and OAuth grant of household [hid] outside a
 * transaction, for the job that deletes a household. Safe to run again.
 */
export async function revokeHouseholdTokens(db: Firestore, hid: string): Promise<void> {
  for (const collection of CONNECTION_COLLECTIONS) {
    const snapshot = await connectionsQuery(db, { hid }, collection).get();
    const live = snapshot.docs.filter((doc) => isUnrevoked(doc.get('revoked_at')));
    for (let start = 0; start < live.length; start += 400) {
      const batch = db.batch();
      for (const doc of live.slice(start, start + 400)) {
        batch.update(doc.ref, {
          revoked_at: FieldValue.serverTimestamp(),
          server_updated_at: FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
  }
}
