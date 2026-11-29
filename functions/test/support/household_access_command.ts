// A Command used only by the tests of `requireHouseholdPermission` (Story
// 2.2); it is never exported from src/index.ts. It checks that the caller has
// one permission in one household and writes nothing but its audit row.
import { HttpsError } from 'firebase-functions/https';

import { defineCommand } from '../../src/command/define_command.ts';
import { requireHouseholdPermission, type HouseholdCaller } from '../../src/command/household_access.ts';
import { hasExactKeys, isPlainObject } from '../../src/commands/request_checks.ts';

/** A checked `checkHouseholdPermission` request. */
export interface CheckHouseholdPermissionRequest {
  readonly householdId: string;
  readonly permission: string;
}

/** What `checkHouseholdPermission` returns: the caller as the check saw them. */
export interface CheckHouseholdPermissionResponse {
  readonly role: HouseholdCaller['role'];
  readonly write_locked: boolean;
  readonly membership_id: string;
}

/** An ID that can go into the audit row. */
const ID = /^[A-Za-z0-9_-]{1,128}$/;

function parseCheck(data: unknown): CheckHouseholdPermissionRequest {
  if (!isPlainObject(data) || !hasExactKeys(data, ['household_id', 'permission'])) {
    throw new HttpsError('invalid-argument', 'Invalid permission check.');
  }
  const { household_id: householdId, permission } = data;
  if (typeof householdId !== 'string' || !ID.test(householdId) || typeof permission !== 'string') {
    throw new HttpsError('invalid-argument', 'Invalid permission check.');
  }
  return { householdId, permission };
}

export const checkHouseholdPermission = defineCommand<
  CheckHouseholdPermissionRequest,
  CheckHouseholdPermissionResponse
>({
  name: 'checkHouseholdPermission',
  parse: parseCheck,
  async handler({ data, db, uid, writes, setHouseholdId }) {
    setHouseholdId(data.householdId);
    const caller = await requireHouseholdPermission({
      db,
      writes,
      uid,
      householdId: data.householdId,
      permission: data.permission,
    });
    return { role: caller.role, write_locked: caller.writeLocked, membership_id: caller.membershipId };
  },
});
