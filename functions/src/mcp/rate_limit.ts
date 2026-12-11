// Per-token rate limit of the MCP endpoint (Story 14.2): a fixed window of one
// minute, counted on the token's own document. It also stamps `last_used_at`.
import { FieldValue, type Firestore } from 'firebase-admin/firestore';

import { MCP_OAUTH_GRANTS_COLLECTION, MCP_TOKENS_COLLECTION } from '../commands/mcp_token_store.ts';

/**
 * Counts one call of [tokenId] (a personal token, or an OAuth grant when
 * [source] is `oauth`) and returns whether it is within [limit] for
 * the current minute. Calls over the limit are not counted again.
 */
export async function takeRateLimitSlot(
  db: Firestore,
  tokenId: string,
  limit: number,
  nowMs: number = Date.now(),
  source: 'token' | 'oauth' = 'token',
): Promise<boolean> {
  const ref = db.collection(source === 'oauth' ? MCP_OAUTH_GRANTS_COLLECTION : MCP_TOKENS_COLLECTION).doc(tokenId);
  const window = Math.floor(nowMs / 60_000);
  return db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(ref);
    if (!snapshot.exists) return false;
    const sameWindow = snapshot.get('rate_window') === window;
    const count = sameWindow ? ((snapshot.get('rate_count') as number | undefined) ?? 0) : 0;
    if (count >= limit) return false;
    transaction.update(ref, {
      rate_window: window,
      rate_count: count + 1,
      last_used_at: FieldValue.serverTimestamp(),
    });
    return true;
  });
}
