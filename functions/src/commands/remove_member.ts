// `removeMember` (Story 2.7, FR-6, AD-3, AD-5, AD-23): the owner removes
// another member from the household.
//
// The checks, in this order, all reads before any write, in one
// transaction:
// 1. The caller has `manage_members` in the household
//    (`requireHouseholdPermission`), otherwise `permission-denied`.
// 2. The target is the caller: `failed-precondition`.
// 3. `members/{member_uid}` is missing or not `active`: `not-found`.
// 4. The target is the owner: `failed-precondition`.
//
// Then [endMembership] (end_membership.ts) ends the target's membership:
// `members/{member_uid}` gets `status: 'removed'` and `ended_at`, their
// `memberships/{membership_id}` the same, and their private zone
// `private/{membership_id}` is deleted for good. `role`, `display_name` and
// `membership_id` stay, so the transactions they recorded still show who
// made them; the member document is never deleted. `defineCommand` adds
// `server_updated_at` to every write.
//
// A removal and the target leaving at the same time: both read
// `members/{member_uid}`, so the transaction that commits second runs again
// and finds the membership ended (`not-found` here, `permission-denied` for
// `leaveHousehold`).
//
// Every refusal throws, so nothing but the `failed` audit row is written.
// The audit row and the logs hold IDs only, never a name (AD-15).
import { HttpsError } from 'firebase-functions/https';

import { defineCommand } from '../command/define_command.ts';
import { requireHouseholdPermission } from '../command/household_access.ts';
import { runRunningPurgeJobs } from '../nutrition/purge_profile.ts';
import { HOUSEHOLDS_COLLECTION } from './create_household.ts';
import { readMemberPlanChange, writePlanChange } from '../plan/entitlement_apply.ts';
import { endMembership, storedMembershipId } from './end_membership.ts';
import { cannotChangeMember, memberNotFound } from './member_checks.ts';
import { hasExactKeys, isMemberUid, isPlainObject, UUID_V7 } from './request_checks.ts';

const REQUEST_KEYS = ['household_id', 'member_uid'];

/** A checked `removeMember` request. */
export interface RemoveMemberRequest {
  readonly householdId: string;
  readonly memberUid: string;
}

function invalid(): HttpsError {
  // A fixed message: the request data never goes back into the error.
  return new HttpsError('invalid-argument', 'Invalid member removal request.');
}

/**
 * Checks a `removeMember` request: exactly `{household_id, member_uid}`,
 * `household_id` a lowercase UUID v7 and `member_uid` 1 to 128 characters
 * without `/`. Throws `invalid-argument` otherwise.
 */
export function parseRemoveMemberRequest(data: unknown): RemoveMemberRequest {
  if (!isPlainObject(data) || !hasExactKeys(data, REQUEST_KEYS)) throw invalid();
  const { household_id: householdId, member_uid: memberUid } = data;
  if (typeof householdId !== 'string' || !UUID_V7.test(householdId)) throw invalid();
  if (!isMemberUid(memberUid)) throw invalid();
  return { householdId, memberUid };
}

/** Removes another member from the caller's household. */
export const removeMember = defineCommand<RemoveMemberRequest, Record<string, never>>({
  name: 'removeMember',
  parse: parseRemoveMemberRequest,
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

    const memberRef = db
      .collection(HOUSEHOLDS_COLLECTION)
      .doc(data.householdId)
      .collection('members')
      .doc(data.memberUid);
    const member = await writes.get(memberRef);
    if (!member.exists || member.get('status') !== 'active') throw memberNotFound();
    if (member.get('role') === 'owner') throw cannotChangeMember();

    // The member's plan sources stop applying here (Story 18.1, AD-33).
    const now = new Date();
    const planChange = await readMemberPlanChange({
      db,
      writes,
      now,
      uid: data.memberUid,
      hid: data.householdId,
      eligibleAfter: false,
      activeAfter: false,
    });
    await endMembership({
      db,
      writes,
      householdId: data.householdId,
      uid: data.memberUid,
      membershipId: storedMembershipId(member.get('membership_id')),
      status: 'removed',
    });
    writePlanChange(db, writes, planChange, now);
    return {};
  },
  afterCommit: ({ db, data }) => runRunningPurgeJobs(db, data.householdId),
});
