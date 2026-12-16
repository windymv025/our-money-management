// `adminResolveFraudFlag` (Story 18.7, AD-34): the admin dismisses a flag
// (`dismissed`) or marks it handled (`resolved`), with a note. It changes only
// the flag (`status`, `resolved_by`, `resolved_at`, `resolution_note`); it
// never revokes, locks or blocks anything. Needs a recent sign-in. The audit
// row holds the flag ID as `target` and the note as `reason`.
import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/https';

import { parseResolveRequest, type ResolveFlagRequest } from '../admin/fraud.ts';
import { defineCommand } from '../command/define_command.ts';
import { FRAUD_FLAGS_COLLECTION } from './revenuecat_webhook.ts';

export const adminResolveFraudFlag = defineCommand<ResolveFlagRequest, Record<string, never>>({
  name: 'adminResolveFraudFlag',
  requireAdmin: true,
  requireRecentAuthMinutes: 15,
  parse: parseResolveRequest,
  async handler({ data, uid, db, writes, setAdminAudit }) {
    setAdminAudit({ target: data.id, reason: data.note });
    const ref = db.collection(FRAUD_FLAGS_COLLECTION).doc(data.id);
    const flag = await writes.get(ref);
    if (!flag.exists) throw new HttpsError('not-found', 'Flag not found.');
    if (flag.get('status') !== 'open') throw new HttpsError('failed-precondition', 'The flag is already resolved.');
    writes.update(ref, {
      status: data.status,
      resolved_by: uid,
      resolved_at: Timestamp.now(),
      resolution_note: data.note,
    });
    return {};
  },
});
