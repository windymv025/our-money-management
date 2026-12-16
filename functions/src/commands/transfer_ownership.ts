// `transferOwnership` (Story 2.6, FR-6, AD-5, AD-23): the owner hands the
// household over to another member, who becomes the owner; the old owner
// becomes an editor (Người ghi) [ASSUMPTION].
//
// The checks, in this order, all reads before any write, in one
// transaction:
// 1. The caller has `manage_members` in the household
//    (`requireHouseholdPermission`, which reads `households/{hid}` and the
//    caller's `members/{uid}`), otherwise `permission-denied`.
// 2. The target is the caller: `failed-precondition`.
// 3. `members/{member_uid}` is missing or not `active`: `not-found`.
// 4. The target is not an editor or a viewer: `failed-precondition`.
//
// Then, in the same transaction: the caller's `role` becomes `editor`, the
// target's `owner`, and `households/{hid}.owner_uid` the target's uid
// (`defineCommand` adds `server_updated_at` to all three).
//
// Two transfers by the same owner at the same time (A to B, A to C) never
// make two owners: both read `members/{A}`, so the transaction that commits
// second runs again, finds A an editor and is refused with
// `permission-denied`.
//
// Every refusal throws, so nothing but the `failed` audit row is written.
// The audit row and the logs hold IDs only, never a name (AD-15).
import { HttpsError } from 'firebase-functions/https';

import { defineCommand } from '../command/define_command.ts';
import { requireHouseholdPermission } from '../command/household_access.ts';
import { readMemberPlanChange, writePlanChange } from '../plan/entitlement_apply.ts';
import { HOUSEHOLDS_COLLECTION } from './create_household.ts';
import { cannotChangeMember, memberNotFound } from './member_checks.ts';
import { hasExactKeys, isMemberUid, isPlainObject, UUID_V7 } from './request_checks.ts';

const REQUEST_KEYS = ['household_id', 'member_uid'];

/** A checked `transferOwnership` request. */
export interface TransferOwnershipRequest {
  readonly householdId: string;
  readonly memberUid: string;
}

function invalid(): HttpsError {
  // A fixed message: the request data never goes back into the error.
  return new HttpsError('invalid-argument', 'Invalid ownership transfer request.');
}

/**
 * Checks a `transferOwnership` request: exactly `{household_id,
 * member_uid}`, `household_id` a lowercase UUID v7 and `member_uid` 1 to 128
 * characters without `/`. Throws `invalid-argument` otherwise.
 */
export function parseTransferOwnershipRequest(data: unknown): TransferOwnershipRequest {
  if (!isPlainObject(data) || !hasExactKeys(data, REQUEST_KEYS)) throw invalid();
  const { household_id: householdId, member_uid: memberUid } = data;
  if (typeof householdId !== 'string' || !UUID_V7.test(householdId)) throw invalid();
  if (!isMemberUid(memberUid)) throw invalid();
  return { householdId, memberUid };
}

/** Hands the caller's household over to another member. */
export const transferOwnership = defineCommand<TransferOwnershipRequest, Record<string, never>>({
  name: 'transferOwnership',
  parse: parseTransferOwnershipRequest,
  async handler({ data, db, uid, writes, setHouseholdId }) {
    setHouseholdId(data.householdId);
    await requireHouseholdPermission({
      db,
      writes,
      uid,
      householdId: data.householdId,
      permission: 'manage_members',
    });
    if (data.memberUid === uid) throw cannotChangeMember();

    const householdRef = db.collection(HOUSEHOLDS_COLLECTION).doc(data.householdId);
    const membersRef = householdRef.collection('members');
    const targetRef = membersRef.doc(data.memberUid);
    // The last read: every write comes after it.
    const target = await writes.get(targetRef);
    if (!target.exists || target.get('status') !== 'active') throw memberNotFound();
    const targetRole: unknown = target.get('role');
    if (targetRole !== 'editor' && targetRole !== 'viewer') throw cannotChangeMember();

    // A viewer who becomes the owner can now carry a plan source (Story 18.1, AD-33).
    const now = new Date();
    const planChange = await readMemberPlanChange({
      db,
      writes,
      now,
      uid: data.memberUid,
      hid: data.householdId,
      eligibleAfter: true,
      activeAfter: true,
    });
    writes.update(membersRef.doc(uid), { role: 'editor' });
    writes.update(targetRef, { role: 'owner' });
    writes.update(householdRef, { owner_uid: data.memberUid });
    writePlanChange(db, writes, planChange, now);
    return {};
  },
});
