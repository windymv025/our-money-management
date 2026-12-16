// `deleteHousehold` (Story 5.3, FR-31, AD-5, AD-6, AD-15): the owner deletes
// a household for good, as a job that a second call continues.
//
// In the Command's transaction, all reads before any write:
// 1. A live household (`deleted_at` unset): the caller must be its owner
//    (`requireHouseholdPermission` with `manage_members`), signed in within
//    the last [RECENT_SIGN_IN_SECONDS] (`auth.token.auth_time`), otherwise
//    `permission-denied` or `unauthenticated`. Then every `members/*` is
//    read, and the tombstones are written: `households/{hid}.deleted_at`,
//    `members/{uid}.household_deleted_at` on every member document (the
//    devices of the other members read their own member document through
//    the collection-group rule, so they learn of the deletion), and the job
//    `jobs/delete_household:{hid}` with `status: 'running'`.
// 2. A household already deleted, or gone: the call continues the job when
//    the caller started it (no recent sign-in needed, nothing written);
//    anyone else gets `permission-denied`, as for any household they cannot
//    use.
//
// After the commit, [runHouseholdDeletion] hard-deletes the household
// (`afterCommit`): the note suggestions of every member for this household,
// then the whole `households/{hid}` tree with `recursiveDelete` (members,
// memberships, settings, the book, invites and every private zone, even one
// without its own document), and last marks the job `done`. The job stays
// `running` until everything is gone, so a call after an interruption picks
// it up again. Nothing else runs it: no trigger, no scheduler (AD-5).
//
// The audit row, the logs and the job hold IDs only, never a name or an
// amount (AD-15). `audit_log`, `consents` and `users/{uid}` stay.
import { FieldValue, type DocumentReference, type Firestore } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/https';

import { defineCommand, type CommandAuth, type CommandWrites } from '../command/define_command.ts';
import { requireHouseholdPermission } from '../command/household_access.ts';
import { readHouseholdDeletionPlanChange, writePlanChange } from '../plan/entitlement_apply.ts';
import { HOUSEHOLDS_COLLECTION } from './create_household.ts';
import { NOTE_SUGGESTIONS_COLLECTION, USERS_COLLECTION } from './end_membership.ts';
import { revokeHouseholdTokens } from './mcp_token_store.ts';
import { hasExactKeys, isMemberUid, isPlainObject, UUID_V7 } from './request_checks.ts';

const REQUEST_KEYS = ['household_id'];

/** Root collection of the server jobs; only the server reads or writes it. */
export const JOBS_COLLECTION = 'jobs';

/** `kind` of the job this Command writes. */
export const DELETE_HOUSEHOLD_JOB_KIND = 'delete_household';

/** How recent the caller's sign-in must be, in seconds (AD-5). */
export const RECENT_SIGN_IN_SECONDS = 300;

/** Timeout of the Command: the hard delete runs in the same call. */
export const DELETE_HOUSEHOLD_TIMEOUT_SECONDS = 540;

/** A checked `deleteHousehold` request. */
export interface DeleteHouseholdRequest {
  readonly householdId: string;
}

function invalid(): HttpsError {
  // A fixed message: the request data never goes back into the error.
  return new HttpsError('invalid-argument', 'Invalid delete request.');
}

/** The same refusal as `requireHouseholdPermission`, so a caller learns nothing more. */
function denied(): HttpsError {
  return new HttpsError('permission-denied', 'Not allowed in this household.');
}

function signInAgain(): HttpsError {
  return new HttpsError('unauthenticated', 'Sign in again to continue.');
}

/**
 * Checks a `deleteHousehold` request: exactly `{household_id}`, a lowercase
 * UUID v7. Throws `invalid-argument` otherwise.
 */
export function parseDeleteHouseholdRequest(data: unknown): DeleteHouseholdRequest {
  if (!isPlainObject(data) || !hasExactKeys(data, REQUEST_KEYS)) throw invalid();
  const { household_id: householdId } = data;
  if (typeof householdId !== 'string' || !UUID_V7.test(householdId)) throw invalid();
  return { householdId };
}

/** The job document of household [householdId]. */
export function deleteHouseholdJobRef(db: Firestore, householdId: string): DocumentReference {
  return db.collection(JOBS_COLLECTION).doc(`${DELETE_HOUSEHOLD_JOB_KIND}:${householdId}`);
}

/**
 * Whether [auth] signed in at most [RECENT_SIGN_IN_SECONDS] before
 * [nowMillis]. A missing or malformed `auth_time` is not recent.
 */
export function signedInRecently(auth: CommandAuth, nowMillis: number = Date.now()): boolean {
  const authTime: unknown = (auth.token as { auth_time?: unknown }).auth_time;
  if (typeof authTime !== 'number' || !Number.isFinite(authTime)) return false;
  return nowMillis / 1000 - authTime <= RECENT_SIGN_IN_SECONDS;
}

/** Deletes a household and all its data. */
export const deleteHousehold = defineCommand<DeleteHouseholdRequest, Record<string, never>>({
  name: 'deleteHousehold',
  parse: parseDeleteHouseholdRequest,
  timeoutSeconds: DELETE_HOUSEHOLD_TIMEOUT_SECONDS,
  async handler({ auth, data, db, uid, writes, setHouseholdId }) {
    const hid = data.householdId;
    setHouseholdId(hid);
    const householdRef = db.collection(HOUSEHOLDS_COLLECTION).doc(hid);
    const jobRef = deleteHouseholdJobRef(db, hid);

    const household = await writes.get(householdRef);
    const deletedAt: unknown = household.get('deleted_at');
    if (!household.exists || (deletedAt !== undefined && deletedAt !== null)) {
      // Already deleted: only the caller who started the job continues it.
      const job = await writes.get(jobRef);
      if (job.exists && job.get('uid') === uid) return {};
      throw denied();
    }

    await requireHouseholdPermission({ db, writes, uid, householdId: hid, permission: 'manage_members' });
    if (!signedInRecently(auth)) throw signInAgain();

    const members = await writes.query(householdRef.collection('members'));

    // The plan sources of its members stop applying here, and apply to a
    // household they have left when it is their only one (Story 18.1, AD-33).
    const now = new Date();
    const planChange = await readHouseholdDeletionPlanChange(
      db,
      writes,
      hid,
      members.docs.filter((member) => member.get('status') === 'active').map((member) => member.id),
      now,
    );

    // Every read is done: the tombstones and the job follow.
    writeHouseholdDeletion({
      db,
      writes,
      householdId: hid,
      memberUids: members.docs.map((member) => member.id),
      uid,
    });
    writePlanChange(db, writes, planChange, now);
    return {};
  },
  afterCommit: ({ db, data }) => runHouseholdDeletion(db, data.householdId),
});

/** What [writeHouseholdDeletion] needs. */
export interface HouseholdDeletion {
  readonly db: Firestore;
  readonly writes: CommandWrites;
  readonly householdId: string;
  /** The uid of every member document of the household, whatever its status. */
  readonly memberUids: readonly string[];
  /** The caller, who alone may continue the job. */
  readonly uid: string;
}

/**
 * Writes the tombstones of household [HouseholdDeletion.householdId] and its
 * job, inside the Command's transaction, after every read:
 * `households/{hid}.deleted_at`, `household_deleted_at` on every member
 * document of [HouseholdDeletion.memberUids], and
 * `jobs/delete_household:{hid}` with `status: 'running'`, which
 * [runHouseholdDeletion] then runs after the commit. Shared by
 * `deleteHousehold` and `deleteAccount` (a household the caller is the
 * only active member of, Story 5.4).
 */
export function writeHouseholdDeletion(deletion: HouseholdDeletion): void {
  const { db, writes, householdId, memberUids, uid } = deletion;
  const householdRef = db.collection(HOUSEHOLDS_COLLECTION).doc(householdId);
  const now = FieldValue.serverTimestamp();
  writes.update(householdRef, { deleted_at: now });
  for (const memberUid of memberUids) {
    writes.update(householdRef.collection('members').doc(memberUid), { household_deleted_at: now });
  }
  writes.set(deleteHouseholdJobRef(db, householdId), {
    kind: DELETE_HOUSEHOLD_JOB_KIND,
    household_id: householdId,
    uid,
    member_uids: [...memberUids],
    status: 'running',
    created_at: now,
  });
}

/**
 * Runs the job that hard-deletes household [householdId], as described at
 * the top of this file. Does nothing when the job is missing or `done`.
 * Safe to run again after an interruption: every step deletes what is left.
 */
export async function runHouseholdDeletion(db: Firestore, householdId: string): Promise<void> {
  const jobRef = deleteHouseholdJobRef(db, householdId);
  const job = await jobRef.get();
  if (!job.exists || job.get('status') === 'done') return;

  const memberUids: unknown = job.get('member_uids');
  const uids = Array.isArray(memberUids) ? memberUids.filter(isMemberUid) : [];
  for (const uid of uids) {
    const suggestions = await db
      .collection(USERS_COLLECTION)
      .doc(uid)
      .collection(NOTE_SUGGESTIONS_COLLECTION)
      .where('household_id', '==', householdId)
      .get();
    await deleteAll(db, suggestions.docs.map((doc) => doc.ref));
  }

  // The AI connections of the household end with it (Story 14.1, AD-26).
  await revokeHouseholdTokens(db, householdId);

  await db.recursiveDelete(db.collection(HOUSEHOLDS_COLLECTION).doc(householdId));

  const now = FieldValue.serverTimestamp();
  await jobRef.update({
    status: 'done',
    finished_at: now,
    server_updated_at: now,
    member_uids: FieldValue.delete(),
  });
}

/** Largest batch Firestore takes. */
const BATCH_LIMIT = 500;

async function deleteAll(db: Firestore, refs: readonly DocumentReference[]): Promise<void> {
  for (let start = 0; start < refs.length; start += BATCH_LIMIT) {
    const batch = db.batch();
    for (const ref of refs.slice(start, start + BATCH_LIMIT)) batch.delete(ref);
    await batch.commit();
  }
}
