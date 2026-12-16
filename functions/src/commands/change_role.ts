// `changeRole` (Story 2.6, FR-6, AD-5, AD-23): the owner changes the role of
// another member between editor (Người ghi) and viewer (Người xem).
//
// The checks, in this order, all reads before any write, in one
// transaction:
// 1. The caller has `manage_members` in the household
//    (`requireHouseholdPermission`), otherwise `permission-denied`.
// 2. The target is the caller: `failed-precondition`.
// 3. `members/{member_uid}` is missing or not `active`: `not-found`.
// 4. The target is the owner: `failed-precondition` (ownership moves only
//    with `transferOwnership`).
// 5. The target has that role already: success, `members` is not written.
//    Otherwise only `role` changes (`defineCommand` adds
//    `server_updated_at`).
//
// Every refusal throws, so nothing but the `failed` audit row is written.
// The audit row and the logs hold IDs only, never a name (AD-15).
import { HttpsError } from 'firebase-functions/https';

import { defineCommand } from '../command/define_command.ts';
import { requireHouseholdPermission } from '../command/household_access.ts';
import { readMemberPlanChange, writePlanChange } from '../plan/entitlement_apply.ts';
import { HOUSEHOLDS_COLLECTION } from './create_household.ts';
import { cannotChangeMember, memberNotFound } from './member_checks.ts';
import { hasExactKeys, isMemberUid, isOneOf, isPlainObject, UUID_V7 } from './request_checks.ts';

/** The roles `changeRole` can give: never `owner`. */
export const CHANGEABLE_ROLES = ['editor', 'viewer'] as const;

export type ChangeableRole = (typeof CHANGEABLE_ROLES)[number];

const REQUEST_KEYS = ['household_id', 'member_uid', 'role'];

/** A checked `changeRole` request. */
export interface ChangeRoleRequest {
  readonly householdId: string;
  readonly memberUid: string;
  readonly role: ChangeableRole;
}

function invalid(): HttpsError {
  // A fixed message: the request data never goes back into the error.
  return new HttpsError('invalid-argument', 'Invalid role change request.');
}

/**
 * Checks a `changeRole` request: exactly `{household_id, member_uid, role}`,
 * `household_id` a lowercase UUID v7, `member_uid` 1 to 128 characters
 * without `/`, `role` `editor` or `viewer`. Throws `invalid-argument`
 * otherwise.
 */
export function parseChangeRoleRequest(data: unknown): ChangeRoleRequest {
  if (!isPlainObject(data) || !hasExactKeys(data, REQUEST_KEYS)) throw invalid();
  const { household_id: householdId, member_uid: memberUid, role } = data;
  if (typeof householdId !== 'string' || !UUID_V7.test(householdId)) throw invalid();
  if (!isMemberUid(memberUid)) throw invalid();
  if (!isOneOf(CHANGEABLE_ROLES, role)) throw invalid();
  return { householdId, memberUid, role };
}

/** Changes the role of another member of the caller's household. */
export const changeRole = defineCommand<ChangeRoleRequest, Record<string, never>>({
  name: 'changeRole',
  parse: parseChangeRoleRequest,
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
    const currentRole: unknown = member.get('role');
    if (currentRole === 'owner') throw cannotChangeMember();

    if (currentRole !== data.role) {
      // An editor can carry a plan source, a viewer cannot (Story 18.1, AD-33).
      const now = new Date();
      const planChange = await readMemberPlanChange({
        db,
        writes,
        now,
        uid: data.memberUid,
        hid: data.householdId,
        eligibleAfter: data.role === 'editor',
        activeAfter: true,
      });
      writes.update(memberRef, { role: data.role });
      writePlanChange(db, writes, planChange, now);
    }
    return {};
  },
});
