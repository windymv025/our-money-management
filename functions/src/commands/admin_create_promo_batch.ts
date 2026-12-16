// `adminCreatePromoBatch` (Story 18.6, FR-69, AD-33, AD-34): the admin makes a
// batch of promo codes. The batch document and the audit row (target = batch
// ID, reason) are written in the transaction; the codes follow once it has
// committed (`afterCommit`, a BulkWriter), as up to 10,000 of them are too
// many for one transaction. Only the HMAC of a code is stored; the raw codes
// go back to the admin in this one response and nowhere else. If writing the
// codes fails, the batch stays and the admin disables it.
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/https';
import { v7 as uuidv7 } from 'uuid';

import { defineCommand } from '../command/define_command.ts';
import {
  BATCH_DURATIONS,
  generateCode,
  hmacCode,
  isPastDay,
  normalizeCode,
  parseCreateBatchRequest,
  PROMO_BATCHES_COLLECTION,
  PROMO_CODES_COLLECTION,
  type CreateBatchRequest,
} from '../promo/codes.ts';
import { PROMO_CODE_PEPPER } from '../promo/pepper.ts';

/** What `adminCreatePromoBatch` returns: the batch ID and every raw code, once. */
export interface CreatePromoBatchResponse {
  readonly batch_id: string;
  readonly codes: readonly string[];
}

export const adminCreatePromoBatch = defineCommand<CreateBatchRequest, CreatePromoBatchResponse>({
  name: 'adminCreatePromoBatch',
  requireAdmin: true,
  requireRecentAuthMinutes: 15,
  timeoutSeconds: 300,
  secrets: [PROMO_CODE_PEPPER],
  parse: parseCreateBatchRequest,
  handler({ data, uid, db, writes, setAdminAudit }) {
    const now = new Date();
    const batchId = uuidv7();
    setAdminAudit({ target: batchId, reason: data.reason });
    if (isPastDay(data.redeemBy, now)) {
      throw new HttpsError('invalid-argument', 'Invalid admin request.');
    }
    const codes = new Set<string>();
    while (codes.size < data.count) codes.add(generateCode(data.prefix));

    writes.create(db.collection(PROMO_BATCHES_COLLECTION).doc(batchId), {
      prefix: data.prefix,
      code_count: data.count,
      months: BATCH_DURATIONS[data.duration],
      redeem_by: data.redeemBy,
      max_uses: data.maxUses,
      redeemed: 0,
      created_by: uid,
      created_at: Timestamp.fromDate(now),
      disabled_at: null,
    });
    return Promise.resolve({ batch_id: batchId, codes: [...codes] });
  },
  async afterCommit({ db, data, result }) {
    const pepper = PROMO_CODE_PEPPER.value();
    const createdAt = Timestamp.now();
    const writer = db.bulkWriter();
    let failed = false;
    writer.onWriteError(() => {
      failed = true;
      return false;
    });
    for (const code of result.codes) {
      const ref = db.collection(PROMO_CODES_COLLECTION).doc(hmacCode(pepper, normalizeCode(code)));
      writer
        .create(ref, {
          batch_id: result.batch_id,
          uses: 0,
          max_uses: data.maxUses,
          disabled_at: null,
          created_at: createdAt,
          server_updated_at: FieldValue.serverTimestamp(),
        })
        .catch(() => {
          failed = true;
        });
    }
    await writer.close();
    if (failed) throw new HttpsError('internal', 'Internal error.');
  },
});
