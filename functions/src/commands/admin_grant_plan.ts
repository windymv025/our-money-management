// `adminGrantPlan` (Story 18.5, FR-69, FR-71, AD-33, AD-34): the admin gives a
// user Premium. It creates a `grant` source for the user (`expires_at` null
// for a lifetime grant), applies it when the user has exactly one household
// where they are the Chủ hộ or an Người ghi, and recomputes that household's
// `server/plan` in the same transaction. Needs a recent sign-in. The audit
// row holds the user's uid as `target`, the new source's ID in `target_ids`
// and the reason.
import { Timestamp } from 'firebase-admin/firestore';
import { getAuth } from 'firebase-admin/auth';
import { HttpsError } from 'firebase-functions/https';
import { v7 as uuidv7 } from 'uuid';

import { grantExpiry, parseGrantPlanRequest, type GrantPlanRequest } from '../admin/users.ts';
import { defineCommand } from '../command/define_command.ts';
import {
  emptyPlanChange,
  readEligibleHouseholds,
  touchHousehold,
  writePlanChange,
} from '../plan/entitlement_apply.ts';
import { ENTITLEMENT_NOTES_COLLECTION, ENTITLEMENTS_COLLECTION } from '../plan/recompute_household_plan.ts';

/** What `adminGrantPlan` returns: the new source's ID, and whether it was applied. */
export interface GrantPlanResponse {
  readonly entitlement_id: string;
  readonly applied: boolean;
}

export const adminGrantPlan = defineCommand<GrantPlanRequest, GrantPlanResponse>({
  name: 'adminGrantPlan',
  requireAdmin: true,
  requireRecentAuthMinutes: 15,
  parse: parseGrantPlanRequest,
  async handler({ data, uid, db, writes, setAdminAudit }) {
    setAdminAudit({ target: data.uid, reason: data.reason });
    try {
      await getAuth().getUser(data.uid);
    } catch {
      throw new HttpsError('not-found', 'User not found.');
    }

    const now = new Date();
    const expiresAt = grantExpiry(data.duration, now);
    const id = uuidv7();
    const eligible = await readEligibleHouseholds(db, writes, data.uid);
    const [target] = eligible.size === 1 ? [...eligible] : [];

    const change = emptyPlanChange();
    if (target !== undefined) {
      const touch = await touchHousehold(db, writes, change, target);
      touch.added.push({
        id,
        ownerUid: data.uid,
        input: {
          source: 'grant',
          tier: 'premium',
          startsAt: now,
          expiresAt,
          revokedAt: null,
          ownerActive: true,
        },
      });
    }

    writes.create(db.collection(ENTITLEMENTS_COLLECTION).doc(id), {
      owner_uid: data.uid,
      source: 'grant',
      tier: 'premium',
      applied_hid: target ?? null,
      starts_at: Timestamp.fromDate(now),
      expires_at: expiresAt === null ? null : Timestamp.fromDate(expiresAt),
      revoked_at: null,
      revoked_by: null,
      reason: null,
      store_ref: null,
      promo_batch_id: null,
      created_by: uid,
      created_at: Timestamp.fromDate(now),
    });
    writes.create(db.collection(ENTITLEMENT_NOTES_COLLECTION).doc(id), { reason: data.reason });
    writePlanChange(db, writes, change, now);
    return { entitlement_id: id, applied: target !== undefined };
  },
});
