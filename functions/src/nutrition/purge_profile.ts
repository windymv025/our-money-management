// The shared core of "delete a nutrition profile for good" (Story 23.4,
// AD-5, AD-35, FR-31), used by `purgeNutritionProfile`, `removeMember`,
// `leaveHousehold` and `deleteAccount`.
//
// Inside a Command's transaction, after every read: [readLinkedProfileRefs]
// finds the profiles linked to a membership, and [writePurgeTombstones]
// writes `deleted_at` on each profile and the job
// `jobs/purge_nutrition:{hid}:{profile_id}` with `status: 'running'`.
//
// After the commit, [runProfilePurge] hard-deletes, in batches of at most
// 500, every `nutrition_plan_items` and `nutrition_weights` document with
// that `profile_id`, then the profile, and last marks the job `done`. Each
// step deletes what is left, so a second call continues an interrupted job.
// [runRunningPurgeJobs] runs every `running` job of a household.
//
// The jobs hold IDs only: no profile name, no number, no food name (AD-15).
import { FieldValue, type DocumentReference, type Firestore } from 'firebase-admin/firestore';

import type { CommandWrites } from '../command/define_command.ts';
import { HOUSEHOLDS_COLLECTION } from '../commands/create_household.ts';

// The same collection as `JOBS_COLLECTION` of delete_household.ts, repeated
// here so this file does not import a module that imports it back.
const JOBS_COLLECTION = 'jobs';

/** `kind` of the purge jobs. */
export const PURGE_NUTRITION_JOB_KIND = 'purge_nutrition';

/** Household collection of the nutrition profiles. */
export const NUTRITION_PROFILES_COLLECTION = 'nutrition_profiles';

/** Household collection of the meal plan items. */
export const NUTRITION_PLAN_ITEMS_COLLECTION = 'nutrition_plan_items';

/** Household collection of the weight entries. */
export const NUTRITION_WEIGHTS_COLLECTION = 'nutrition_weights';

/** Largest batch Firestore takes. */
const BATCH_LIMIT = 500;

/** The job document that purges profile [profileId] of household [householdId]. */
export function purgeJobRef(db: Firestore, householdId: string, profileId: string): DocumentReference {
  return db.collection(JOBS_COLLECTION).doc(`${PURGE_NUTRITION_JOB_KIND}:${householdId}:${profileId}`);
}

/**
 * The profiles of household [householdId] linked to [membershipId], deleted
 * ones included, read through the Command's transaction. Call it before the
 * first write.
 */
export async function readLinkedProfileRefs(
  db: Firestore,
  writes: CommandWrites,
  householdId: string,
  membershipId: string,
): Promise<DocumentReference[]> {
  const found = await writes.query(
    db
      .collection(HOUSEHOLDS_COLLECTION)
      .doc(householdId)
      .collection(NUTRITION_PROFILES_COLLECTION)
      .where('membership_id', '==', membershipId),
  );
  return found.docs.map((doc) => doc.ref);
}

/**
 * Writes the tombstone of each profile in [profileIds] and its job, inside
 * the Command's transaction, after every read. [uid] is the caller.
 */
export function writePurgeTombstones(
  db: Firestore,
  writes: CommandWrites,
  householdId: string,
  uid: string,
  profileIds: readonly string[],
): void {
  const now = FieldValue.serverTimestamp();
  const profiles = db.collection(HOUSEHOLDS_COLLECTION).doc(householdId).collection(NUTRITION_PROFILES_COLLECTION);
  for (const profileId of profileIds) {
    writes.update(profiles.doc(profileId), { deleted_at: now });
    writes.set(purgeJobRef(db, householdId, profileId), {
      kind: PURGE_NUTRITION_JOB_KIND,
      household_id: householdId,
      profile_id: profileId,
      uid,
      status: 'running',
      created_at: now,
    });
  }
}

async function deleteWhereProfile(
  db: Firestore,
  collectionName: string,
  householdId: string,
  profileId: string,
): Promise<void> {
  const collection = db.collection(HOUSEHOLDS_COLLECTION).doc(householdId).collection(collectionName);
  for (;;) {
    const found = await collection.where('profile_id', '==', profileId).limit(BATCH_LIMIT).get();
    if (found.empty) return;
    const batch = db.batch();
    for (const doc of found.docs) batch.delete(doc.ref);
    await batch.commit();
  }
}

/**
 * Hard-deletes profile [profileId] of household [householdId] with its plan
 * items and weights, and marks its job `done`. Safe to run again.
 */
export async function runProfilePurge(db: Firestore, householdId: string, profileId: string): Promise<void> {
  await deleteWhereProfile(db, NUTRITION_PLAN_ITEMS_COLLECTION, householdId, profileId);
  await deleteWhereProfile(db, NUTRITION_WEIGHTS_COLLECTION, householdId, profileId);
  await db
    .collection(HOUSEHOLDS_COLLECTION)
    .doc(householdId)
    .collection(NUTRITION_PROFILES_COLLECTION)
    .doc(profileId)
    .delete();
  const now = FieldValue.serverTimestamp();
  await purgeJobRef(db, householdId, profileId).set(
    { status: 'done', finished_at: now, server_updated_at: now },
    { merge: true },
  );
}

/** Runs every `running` purge job of household [householdId]. */
export async function runRunningPurgeJobs(db: Firestore, householdId: string): Promise<void> {
  const running = await db
    .collection(JOBS_COLLECTION)
    .where('kind', '==', PURGE_NUTRITION_JOB_KIND)
    .where('household_id', '==', householdId)
    .where('status', '==', 'running')
    .get();
  for (const job of running.docs) {
    const profileId: unknown = job.get('profile_id');
    if (typeof profileId === 'string') await runProfilePurge(db, householdId, profileId);
  }
}
