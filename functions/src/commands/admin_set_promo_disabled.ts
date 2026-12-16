// `adminSetPromoDisabled` (Story 18.6, AD-34): disables a whole batch or one
// code (`disabled_at`). Premium already redeemed is never revoked. A target
// that is already disabled stays as it is and the call still succeeds. Needs a
// recent sign-in. The audit row holds the batch ID or the code's HMAC (an ID,
// never the code) as `target`, and the reason.
import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/https';

import { defineCommand } from '../command/define_command.ts';
import {
  hmacCode,
  isWellFormedCode,
  normalizeCode,
  parseSetPromoDisabledRequest,
  PROMO_BATCHES_COLLECTION,
  PROMO_CODES_COLLECTION,
  type SetPromoDisabledRequest,
} from '../promo/codes.ts';
import { PROMO_CODE_PEPPER } from '../promo/pepper.ts';

export const adminSetPromoDisabled = defineCommand<SetPromoDisabledRequest, Record<string, never>>({
  name: 'adminSetPromoDisabled',
  requireAdmin: true,
  requireRecentAuthMinutes: 15,
  secrets: [PROMO_CODE_PEPPER],
  parse: parseSetPromoDisabledRequest,
  async handler({ data, db, writes, setAdminAudit }) {
    let ref;
    if (data.batchId !== null) {
      ref = db.collection(PROMO_BATCHES_COLLECTION).doc(data.batchId);
    } else {
      const normalized = normalizeCode(data.code ?? '');
      if (!isWellFormedCode(normalized)) throw new HttpsError('not-found', 'Not found.');
      ref = db.collection(PROMO_CODES_COLLECTION).doc(hmacCode(PROMO_CODE_PEPPER.value(), normalized));
    }
    setAdminAudit({ target: ref.id, reason: data.reason });
    const snapshot = await writes.get(ref);
    if (!snapshot.exists) throw new HttpsError('not-found', 'Not found.');
    const disabledAt: unknown = snapshot.get('disabled_at');
    if (disabledAt !== undefined && disabledAt !== null) return {};
    writes.update(ref, { disabled_at: Timestamp.now() });
    return {};
  },
});
