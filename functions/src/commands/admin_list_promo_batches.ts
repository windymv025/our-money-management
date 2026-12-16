// `adminListPromoBatches` (Story 18.6, AD-34): what S59 shows. The 50 newest
// batches with their redemption count and, when `batch_id` names one, its 100
// newest redemptions with the redeemer's email. A view: it needs no recent
// sign-in and writes only its audit row. It never returns a code.
import { getAuth } from 'firebase-admin/auth';
import { Timestamp, type DocumentSnapshot } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/https';

import { defineCommand } from '../command/define_command.ts';
import {
  parseListBatchesRequest,
  PROMO_BATCHES_COLLECTION,
  PROMO_REDEMPTIONS_COLLECTION,
} from '../promo/codes.ts';

/** The most batches returned. */
export const MAX_LISTED_BATCHES = 50;

/** The most redemptions returned for one batch. */
export const MAX_LISTED_REDEMPTIONS = 100;

/** One batch as S59 lists it. */
export interface PromoBatchRow {
  readonly id: string;
  readonly prefix: string;
  readonly code_count: number;
  readonly months: number;
  readonly redeem_by: string;
  readonly max_uses: number;
  readonly redeemed: number;
  readonly created_at: string | null;
  readonly disabled_at: string | null;
}

/** One redemption of the named batch. */
export interface PromoRedemptionRow {
  readonly email: string;
  readonly redeemed_at: string | null;
}

/** What `adminListPromoBatches` returns. */
export interface ListPromoBatchesResponse {
  readonly batches: readonly PromoBatchRow[];
  readonly redemptions: readonly PromoRedemptionRow[];
}

function isoOf(value: unknown): string | null {
  return value instanceof Timestamp ? value.toDate().toISOString() : null;
}

function numberOr(value: unknown, fallback: number): number {
  return typeof value === 'number' ? value : fallback;
}

function batchRowOf(doc: DocumentSnapshot): PromoBatchRow {
  const prefix: unknown = doc.get('prefix');
  const redeemBy: unknown = doc.get('redeem_by');
  return {
    id: doc.id,
    prefix: typeof prefix === 'string' ? prefix : '',
    code_count: numberOr(doc.get('code_count'), 0),
    months: numberOr(doc.get('months'), 0),
    redeem_by: typeof redeemBy === 'string' ? redeemBy : '',
    max_uses: numberOr(doc.get('max_uses'), 1),
    redeemed: numberOr(doc.get('redeemed'), 0),
    created_at: isoOf(doc.get('created_at')),
    disabled_at: isoOf(doc.get('disabled_at')),
  };
}

export const adminListPromoBatches = defineCommand<
  { readonly batchId: string | null },
  ListPromoBatchesResponse
>({
  name: 'adminListPromoBatches',
  requireAdmin: true,
  parse: parseListBatchesRequest,
  async handler({ data, db, writes, setAdminAudit }) {
    setAdminAudit({ target: data.batchId ?? PROMO_BATCHES_COLLECTION, reason: 'view' });
    const batches = await writes.query(
      db.collection(PROMO_BATCHES_COLLECTION).orderBy('created_at', 'desc').limit(MAX_LISTED_BATCHES),
    );
    let redemptions: PromoRedemptionRow[] = [];
    if (data.batchId !== null) {
      const batch = await writes.get(db.collection(PROMO_BATCHES_COLLECTION).doc(data.batchId));
      if (!batch.exists) throw new HttpsError('not-found', 'Batch not found.');
      const found = await writes.query(
        db
          .collection(PROMO_REDEMPTIONS_COLLECTION)
          .where('batch_id', '==', data.batchId)
          .orderBy('redeemed_at', 'desc')
          .limit(MAX_LISTED_REDEMPTIONS),
      );
      const uids = [...new Set(found.docs.flatMap((doc) => {
        const uid: unknown = doc.get('uid');
        return typeof uid === 'string' ? [uid] : [];
      }))];
      const emails = new Map<string, string>();
      if (uids.length > 0) {
        const users = await getAuth().getUsers(uids.map((uid) => ({ uid })));
        for (const user of users.users) emails.set(user.uid, user.email ?? '');
      }
      redemptions = found.docs.map((doc) => {
        const uid: unknown = doc.get('uid');
        return {
          email: typeof uid === 'string' ? (emails.get(uid) ?? '') : '',
          redeemed_at: isoOf(doc.get('redeemed_at')),
        };
      });
    }
    return { batches: batches.docs.map(batchRowOf), redemptions };
  },
});
