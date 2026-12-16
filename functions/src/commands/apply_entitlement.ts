// `applyEntitlement` (Story 18.1, FR-33, FR-34, AD-5, AD-33): the owner of a
// Plan source (a store purchase, a gift or a promo code) applies it to one
// household.
//
// The checks, in this order, all reads before any write, in one transaction:
// 1. The caller has `buy_plan` in the household (`requireHouseholdPermission`:
//    the Chủ hộ or an Người ghi, a locked one too; a viewer does not),
//    otherwise `permission-denied`.
// 2. The source exists and its `owner_uid` is the caller, otherwise
//    `permission-denied` (the same answer, so nobody learns which IDs exist).
// 3. The source is not revoked and not expired: `failed-precondition`.
//
// Then `applied_hid` becomes the household, and `server/plan` is recomputed
// for the household that gives the source up (when there was one) and the one
// that receives it, in the same transaction. Applying a source to the
// household it already applies to changes nothing. The audit row and the logs
// hold IDs only.
import { HttpsError } from 'firebase-functions/https';

import { defineCommand } from '../command/define_command.ts';
import { requireHouseholdPermission } from '../command/household_access.ts';
import {
  emptyPlanChange,
  isOpenSource,
  touchHousehold,
  writePlanChange,
} from '../plan/entitlement_apply.ts';
import { ENTITLEMENTS_COLLECTION, planRowOf } from '../plan/recompute_household_plan.ts';
import { HOUSEHOLDS_COLLECTION } from './create_household.ts';
import { hasExactKeys, isPlainObject, UUID_V7 } from './request_checks.ts';

const REQUEST_KEYS = ['entitlement_id', 'household_id'];

/** A checked `applyEntitlement` request. */
export interface ApplyEntitlementRequest {
  readonly entitlementId: string;
  readonly householdId: string;
}

function invalid(): HttpsError {
  // A fixed message: the request data never goes back into the error.
  return new HttpsError('invalid-argument', 'Invalid plan request.');
}

function denied(): HttpsError {
  return new HttpsError('permission-denied', 'Not allowed.');
}

/**
 * Checks an `applyEntitlement` request: exactly `{entitlement_id,
 * household_id}`, both lowercase UUID v7. Throws `invalid-argument` otherwise.
 */
export function parseApplyEntitlementRequest(data: unknown): ApplyEntitlementRequest {
  if (!isPlainObject(data) || !hasExactKeys(data, REQUEST_KEYS)) throw invalid();
  const { entitlement_id: entitlementId, household_id: householdId } = data;
  if (typeof entitlementId !== 'string' || !UUID_V7.test(entitlementId)) throw invalid();
  if (typeof householdId !== 'string' || !UUID_V7.test(householdId)) throw invalid();
  return { entitlementId, householdId };
}

/** Applies one of the caller's sources to one of their households. */
export const applyEntitlement = defineCommand<ApplyEntitlementRequest, Record<string, never>>({
  name: 'applyEntitlement',
  parse: parseApplyEntitlementRequest,
  async handler({ data, db, uid, writes, setHouseholdId }) {
    const hid = data.householdId;
    setHouseholdId(hid);
    await requireHouseholdPermission({ db, writes, uid, householdId: hid, permission: 'buy_plan' });

    const sourceRef = db.collection(ENTITLEMENTS_COLLECTION).doc(data.entitlementId);
    const source = await writes.get(sourceRef);
    if (!source.exists || source.get('owner_uid') !== uid) throw denied();
    const now = new Date();
    if (!isOpenSource(source, now)) {
      throw new HttpsError('failed-precondition', 'This plan source is no longer valid.');
    }
    const row = planRowOf(source, true);
    if (row === undefined) throw new HttpsError('failed-precondition', 'This plan source is no longer valid.');

    const appliedTo: unknown = source.get('applied_hid');
    if (appliedTo === hid) return {};

    const change = emptyPlanChange();
    if (typeof appliedTo === 'string' && UUID_V7.test(appliedTo)) {
      const old = await writes.get(db.collection(HOUSEHOLDS_COLLECTION).doc(appliedTo));
      if (old.exists) {
        const touch = await touchHousehold(db, writes, change, appliedTo);
        touch.excludeIds.add(source.id);
      }
    }
    const target = await touchHousehold(db, writes, change, hid);
    target.added.push(row);
    change.updates.set(source.id, { ref: sourceRef, appliedHid: hid });

    writePlanChange(db, writes, change, now);
    return {};
  },
});
