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

/** Every personal access token starts with this. */
export const MCP_TOKEN_PREFIX = 'om_pat_';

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

/** The tokens of [filter], as a query: `revoked_at` is checked by the caller. */
function tokensQuery(db: Firestore, filter: { uid?: string; hid?: string }): Query {
  let query: Query = db.collection(MCP_TOKENS_COLLECTION);
  if (filter.uid !== undefined) query = query.where('uid', '==', filter.uid);
  if (filter.hid !== undefined) query = query.where('hid', '==', filter.hid);
  return query;
}

function isUnrevoked(revokedAt: unknown): boolean {
  return revokedAt === undefined || revokedAt === null;
}

/**
 * The references of the tokens of [filter] that are not revoked yet, read
 * inside the Command's transaction: call it with the Command's other reads,
 * before the first write.
 */
export async function readUnrevokedTokens(
  db: Firestore,
  writes: CommandWrites,
  filter: { uid?: string; hid?: string },
): Promise<DocumentReference[]> {
  const snapshot = await writes.query(tokensQuery(db, filter));
  return snapshot.docs.filter((doc) => isUnrevoked(doc.get('revoked_at'))).map((doc) => doc.ref);
}

/** Sets `revoked_at` on [refs], inside the Command's transaction. */
export function revokeTokens(writes: CommandWrites, refs: readonly DocumentReference[]): void {
  for (const ref of refs) writes.update(ref, { revoked_at: FieldValue.serverTimestamp() });
}

/**
 * Revokes every live token of household [hid] outside a transaction, for the
 * job that deletes a household. Safe to run again.
 */
export async function revokeHouseholdTokens(db: Firestore, hid: string): Promise<void> {
  const snapshot = await tokensQuery(db, { hid }).get();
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
