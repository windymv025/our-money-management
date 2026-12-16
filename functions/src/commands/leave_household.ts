// `leaveHousehold` (Story 2.7, FR-6, AD-3, AD-5, AD-23): a member leaves
// the household on their own.
//
// The checks, in this order, all reads before any write, in one
// transaction:
// 1. The caller is an active member of the live household
//    (`requireHouseholdPermission` with `read_book`, which every active role
//    has, a locked editor and a viewer included), otherwise
//    `permission-denied`.
// 2. The caller is the owner: `failed-precondition`, whether or not anyone
//    else is in the household. The owner hands the household over first
//    (`transferOwnership`); an owner alone deletes it instead (Epic 5).
//
// Then [endMembership] (end_membership.ts) ends the caller's membership:
// `members/{uid}` gets `status: 'left'` and `ended_at`, their
// `memberships/{membership_id}` the same, and their private zone
// `private/{membership_id}` is deleted for good, so joining again with a
// new invite never brings it back. `role`, `display_name` and
// `membership_id` stay. `defineCommand` adds `server_updated_at` to every
// write.
//
// Every refusal throws, so nothing but the `failed` audit row is written.
// The audit row and the logs hold IDs only, never a name (AD-15).
import { HttpsError } from 'firebase-functions/https';

import { defineCommand } from '../command/define_command.ts';
import { requireHouseholdPermission } from '../command/household_access.ts';
import { runRunningPurgeJobs } from '../nutrition/purge_profile.ts';
import { readMemberPlanChange, writePlanChange } from '../plan/entitlement_apply.ts';
import { endMembership, storedMembershipId } from './end_membership.ts';
import { ownerCannotLeave } from './member_checks.ts';
import { hasExactKeys, isPlainObject, UUID_V7 } from './request_checks.ts';

const REQUEST_KEYS = ['household_id'];

/** A checked `leaveHousehold` request. */
export interface LeaveHouseholdRequest {
  readonly householdId: string;
}

function invalid(): HttpsError {
  // A fixed message: the request data never goes back into the error.
  return new HttpsError('invalid-argument', 'Invalid leave request.');
}

/**
 * Checks a `leaveHousehold` request: exactly `{household_id}`, a lowercase
 * UUID v7. Throws `invalid-argument` otherwise.
 */
export function parseLeaveHouseholdRequest(data: unknown): LeaveHouseholdRequest {
  if (!isPlainObject(data) || !hasExactKeys(data, REQUEST_KEYS)) throw invalid();
  const { household_id: householdId } = data;
  if (typeof householdId !== 'string' || !UUID_V7.test(householdId)) throw invalid();
  return { householdId };
}

/** Takes the caller out of a household. */
export const leaveHousehold = defineCommand<LeaveHouseholdRequest, Record<string, never>>({
  name: 'leaveHousehold',
  parse: parseLeaveHouseholdRequest,
  async handler({ data, db, uid, writes, setHouseholdId }) {
    setHouseholdId(data.householdId);
    const caller = await requireHouseholdPermission({
      db,
      writes,
      uid,
      householdId: data.householdId,
      permission: 'read_book',
    });
    if (caller.role === 'owner') throw ownerCannotLeave();

    // The caller's plan sources stop applying here (Story 18.1, AD-33).
    const now = new Date();
    const planChange = await readMemberPlanChange({
      db,
      writes,
      now,
      uid,
      hid: data.householdId,
      eligibleAfter: false,
      activeAfter: false,
    });
    await endMembership({
      db,
      writes,
      householdId: data.householdId,
      uid,
      membershipId: storedMembershipId(caller.membershipId),
      status: 'left',
    });
    writePlanChange(db, writes, planChange, now);
    return {};
  },
  afterCommit: ({ db, data }) => runRunningPurgeJobs(db, data.householdId),
});
