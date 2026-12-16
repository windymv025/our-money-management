// `adminRevokeEntitlement` (Story 18.5, FR-69, FR-71, AD-33, AD-34): the admin
// revokes a `grant` or `promo` source. The source is never deleted: it gets
// `revoked_at`, `revoked_by` and `reason`, and the household it applies to
// has `server/plan` recomputed in the same transaction, so it falls back to
// its other sources or to Free. A `store` source cannot be revoked here (the
// store owns it; refunds arrive by webhook): `failed-precondition`, as for a
// source that is already revoked. Needs a recent sign-in.
import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/https';

import { parseRevokeRequest } from '../admin/users.ts';
import { defineCommand } from '../command/define_command.ts';
import { emptyPlanChange, touchHousehold, writePlanChange } from '../plan/entitlement_apply.ts';
import { ENTITLEMENT_NOTES_COLLECTION, ENTITLEMENTS_COLLECTION } from '../plan/recompute_household_plan.ts';
import { HOUSEHOLDS_COLLECTION } from './create_household.ts';
import { UUID_V7 } from './request_checks.ts';

/** A checked `adminRevokeEntitlement` request. */
export interface RevokeEntitlementRequest {
  readonly entitlementId: string;
  readonly reason: string;
}

export const adminRevokeEntitlement = defineCommand<RevokeEntitlementRequest, Record<string, never>>({
  name: 'adminRevokeEntitlement',
  requireAdmin: true,
  requireRecentAuthMinutes: 15,
  parse: parseRevokeRequest,
  async handler({ data, uid, db, writes, setAdminAudit }) {
    setAdminAudit({ reason: data.reason });
    const ref = db.collection(ENTITLEMENTS_COLLECTION).doc(data.entitlementId);
    const source = await writes.get(ref);
    if (!source.exists) throw new HttpsError('not-found', 'Plan source not found.');
    const owner: unknown = source.get('owner_uid');
    if (typeof owner === 'string') setAdminAudit({ target: owner, reason: data.reason });
    if (source.get('source') === 'store') {
      throw new HttpsError('failed-precondition', 'A store source cannot be revoked here.');
    }
    const revoked: unknown = source.get('revoked_at');
    if (revoked !== undefined && revoked !== null) {
      throw new HttpsError('failed-precondition', 'This plan source is already revoked.');
    }

    const now = new Date();
    const change = emptyPlanChange();
    const applied: unknown = source.get('applied_hid');
    if (typeof applied === 'string' && UUID_V7.test(applied)) {
      const household = await writes.get(db.collection(HOUSEHOLDS_COLLECTION).doc(applied));
      if (household.exists) {
        const touch = await touchHousehold(db, writes, change, applied);
        touch.excludeIds.add(source.id);
      }
    }

    writes.update(ref, { revoked_at: Timestamp.fromDate(now), revoked_by: uid });
    writes.set(db.collection(ENTITLEMENT_NOTES_COLLECTION).doc(ref.id), { reason: data.reason }, { merge: true });
    writePlanChange(db, writes, change, now);
    return {};
  },
});
