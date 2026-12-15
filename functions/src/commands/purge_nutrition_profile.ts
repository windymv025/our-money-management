// `purgeNutritionProfile` (Story 23.4, FR-31, AD-5, AD-35): deletes a
// nutrition profile and every plan item and weight of it for good, as a job
// that a second call continues.
//
// In the Command's transaction, all reads before any write:
// 1. The caller is an active member of the live household
//    (`requireHouseholdPermission` with `read_book`), otherwise
//    `permission-denied`.
// 2. The profile is missing: when its purge job is still `running` the call
//    continues it (nothing written); otherwise `not-found`.
// 3. The caller is the owner (`manage_members`) or the profile is linked to
//    their `membership_id`; anyone else gets `permission-denied`.
// 4. A profile already carrying `deleted_at` with a running job is not
//    written again. Otherwise the tombstone and the job are written
//    (purge_profile.ts).
//
// After the commit the hard delete runs (`afterCommit`). The audit row, the
// logs and the job hold IDs only (AD-15).
import { HttpsError } from 'firebase-functions/https';

import { defineCommand } from '../command/define_command.ts';
import { accessOf, hasPermission, requireHouseholdPermission } from '../command/household_access.ts';
import {
  NUTRITION_PROFILES_COLLECTION,
  purgeJobRef,
  runProfilePurge,
  writePurgeTombstones,
} from '../nutrition/purge_profile.ts';
import { HOUSEHOLDS_COLLECTION } from './create_household.ts';
import { hasExactKeys, isPlainObject, UUID_V7 } from './request_checks.ts';

const REQUEST_KEYS = ['household_id', 'profile_id'];

/** Timeout of the Command: the hard delete runs in the same call. */
export const PURGE_NUTRITION_PROFILE_TIMEOUT_SECONDS = 300;

/** A checked `purgeNutritionProfile` request. */
export interface PurgeNutritionProfileRequest {
  readonly householdId: string;
  readonly profileId: string;
}

function invalid(): HttpsError {
  // A fixed message: the request data never goes back into the error.
  return new HttpsError('invalid-argument', 'Invalid profile purge request.');
}

/**
 * Checks a request: exactly `{household_id, profile_id}`, both lowercase UUID
 * v7. Throws `invalid-argument` otherwise.
 */
export function parsePurgeNutritionProfileRequest(data: unknown): PurgeNutritionProfileRequest {
  if (!isPlainObject(data) || !hasExactKeys(data, REQUEST_KEYS)) throw invalid();
  const { household_id: householdId, profile_id: profileId } = data;
  if (typeof householdId !== 'string' || !UUID_V7.test(householdId)) throw invalid();
  if (typeof profileId !== 'string' || !UUID_V7.test(profileId)) throw invalid();
  return { householdId, profileId };
}

/** Deletes a nutrition profile and its data for good. */
export const purgeNutritionProfile = defineCommand<PurgeNutritionProfileRequest, Record<string, never>>({
  name: 'purgeNutritionProfile',
  parse: parsePurgeNutritionProfileRequest,
  timeoutSeconds: PURGE_NUTRITION_PROFILE_TIMEOUT_SECONDS,
  async handler({ data, db, uid, writes, setHouseholdId }) {
    const { householdId, profileId } = data;
    setHouseholdId(householdId);
    const caller = await requireHouseholdPermission({
      db,
      writes,
      uid,
      householdId,
      permission: 'read_book',
    });
    const profileRef = db
      .collection(HOUSEHOLDS_COLLECTION)
      .doc(householdId)
      .collection(NUTRITION_PROFILES_COLLECTION)
      .doc(profileId);
    const profile = await writes.get(profileRef);
    const job = await writes.get(purgeJobRef(db, householdId, profileId));
    const jobRunning = job.exists && job.get('status') === 'running';
    const isOwner = hasPermission(accessOf(caller.role, caller.writeLocked), 'manage_members');
    if (!profile.exists) {
      if (!jobRunning) throw new HttpsError('not-found', 'Profile not found.');
      // Only the owner or whoever started the job continues it.
      if (!isOwner && job.get('uid') !== uid) {
        throw new HttpsError('permission-denied', 'Not allowed in this household.');
      }
      return {};
    }

    if (!isOwner && profile.get('membership_id') !== caller.membershipId) {
      throw new HttpsError('permission-denied', 'Not allowed in this household.');
    }

    const deletedAt: unknown = profile.get('deleted_at');
    const tombstoned = deletedAt !== undefined && deletedAt !== null;
    if (tombstoned && jobRunning) return {};
    writePurgeTombstones(db, writes, householdId, uid, [profileId]);
    return {};
  },
  afterCommit: ({ db, data }) => runProfilePurge(db, data.householdId, data.profileId),
});
