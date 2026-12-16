// `deleteAccount` (Story 5.4, FR-31, CR-1, AD-5, AD-15, AD-23, AD-24): the
// user deletes their own account and its data, as a job that a second call
// continues. Also the path of withdrawing consent to the core purpose.
//
// The request is exactly `{new_owners}`: an object (maybe empty, at most
// [MAX_NEW_OWNERS] keys) from a `household_id` (UUID v7) to the uid of the
// member who becomes the owner of that household.
//
// In the Command's transaction, all reads before any write:
// 1. `users/{uid}` already carries the `deleted_at` tombstone: when
//    `jobs/delete_account:{uid}` exists the call continues the job (no
//    recent sign-in needed, nothing written); otherwise
//    `permission-denied`.
// 2. Otherwise the caller must have signed in within the last
//    300 seconds (`signedInRecently`, `auth.token.auth_time`), else
//    `unauthenticated`, nothing written.
// 3. Reads every member document of the caller (collection group `members`,
//    only `households/{hid}/members/{uid}`); for each household:
//    `households/{hid}` (a household that is gone is skipped; one already
//    deleted is skipped too, but its ID joins the job's households, so
//    a `deleteHousehold` job that stopped is finished after the commit),
//    and, where the caller is `active`, every `members/*` of the household
//    and the caller's `memberships/{membership_id}`.
// 3b. Reads every live `mcp_tokens` document of the caller (Story 14.1); they
//    all get `revoked_at` with the tombstone.
// 4. For each household where the caller is `active`:
//    - nobody else is active: the household is deleted as `deleteHousehold`
//      deletes it (`writeHouseholdDeletion`, its job run after the commit);
//    - others are active and the caller is the owner: the owner becomes
//      `new_owners[hid]` when given (an active member other than the
//      caller, not a child, an editor or a viewer; otherwise
//      `failed-precondition`, nothing written), or else [chooseNewOwner]:
//      the editor who joined first, or else the member who joined first,
//      never a child; nobody fits: `failed-precondition`. It is written as
//      `transferOwnership` writes it (`role: 'owner'`, `owner_uid`);
//    - others are active (owner or not): the caller's member document gets
//      `status: 'left'`, `ended_at`, `display_name: 'Thành viên cũ'` (AD-23)
//      and, for the old owner, `role: 'editor'`; `memberships/
//      {membership_id}` (when it exists) gets `status` and `ended_at`; the
//      private zone `private/{membership_id}` goes into the job, to be
//      deleted after the commit (it may hold more than one transaction can
//      write; nobody can read it once the membership ended, AD-3).
//    A household the caller left or was removed from earlier, still alive:
//    only `display_name: 'Thành viên cũ'`.
//    A key of `new_owners` that is not a household the caller owns with
//    other active members: `failed-precondition`, nothing written.
// 5. Writes `users/{uid}` as `{deleted_at}` (a `set` without merge drops
//    every setting; the template adds `server_updated_at`), and the job
//    `jobs/delete_account:{uid}` with the households to delete and the
//    private zones, `status: 'running'`.
//
// After the commit, [runAccountDeletion] runs the job (`afterCommit`); each
// step can run again: revokes the refresh tokens, deletes each private zone
// (`recursiveDelete`), runs `runHouseholdDeletion` for each household, deletes
// every sub-collection of `users/{uid}` (the tombstone document stays, with
// only `deleted_at` and `server_updated_at`, so the rules and the other
// Commands keep refusing the uid while its ID tokens are still valid),
// deletes `invite_attempts/{uid}`, deletes the Auth account (a user already
// gone counts as done, for both Auth calls), and last marks the job `done`
// and drops its lists. Nothing else runs it: no trigger, no scheduler.
//
// `consents/*` (the proof of consent, AD-24) and `audit_log` stay. The audit
// row (no household ID: the Command spans several), the logs and the job
// hold IDs only, never a name, an email or an amount (AD-15).
import { getAuth } from "firebase-admin/auth";
import {
  FieldValue,
  Timestamp,
  type DocumentReference,
  type DocumentSnapshot,
  type Firestore,
} from "firebase-admin/firestore";
import { HttpsError } from "firebase-functions/https";

import { defineCommand } from "../command/define_command.ts";
import { readAccountPlanChange, writePlanChange } from "../plan/entitlement_apply.ts";
import { HOUSEHOLDS_COLLECTION } from "./create_household.ts";
import { readUnrevokedTokens, revokeTokens } from "./mcp_token_store.ts";
import {
  JOBS_COLLECTION,
  runHouseholdDeletion,
  signedInRecently,
  writeHouseholdDeletion,
} from "./delete_household.ts";
import {
  MEMBERSHIPS_COLLECTION,
  PRIVATE_COLLECTION,
  storedMembershipId,
  USERS_COLLECTION,
} from "./end_membership.ts";
import {
  readLinkedProfileRefs,
  runProfilePurge,
  writePurgeTombstones,
} from "../nutrition/purge_profile.ts";
import { INVITE_ATTEMPTS_COLLECTION } from "./redeem_invite.ts";
import {
  hasExactKeys,
  isMemberUid,
  isPlainObject,
  UUID_V7,
} from "./request_checks.ts";

const REQUEST_KEYS = ["new_owners"];

/** Most households a request may name in `new_owners`. */
export const MAX_NEW_OWNERS = 100;

/** `kind` of the job this Command writes. */
export const DELETE_ACCOUNT_JOB_KIND = "delete_account";

/** Timeout of the Command: the hard deletes run in the same call. */
export const DELETE_ACCOUNT_TIMEOUT_SECONDS = 540;

/** The `display_name` a deleted account leaves in its households (AD-23). */
export const FORMER_MEMBER_NAME = "Thành viên cũ";

/** A checked `deleteAccount` request. */
export interface DeleteAccountRequest {
  /** The new owner chosen per household ID. */
  readonly newOwners: ReadonlyMap<string, string>;
}

function invalid(): HttpsError {
  // A fixed message: the request data never goes back into the error.
  return new HttpsError("invalid-argument", "Invalid delete request.");
}

function denied(): HttpsError {
  return new HttpsError("permission-denied", "Not allowed.");
}

function signInAgain(): HttpsError {
  return new HttpsError("unauthenticated", "Sign in again to continue.");
}

function cannotChooseOwner(): HttpsError {
  return new HttpsError("failed-precondition", "Cannot choose this owner.");
}

/**
 * Checks a `deleteAccount` request: exactly `{new_owners}`, a plain object
 * of at most [MAX_NEW_OWNERS] keys, each a lowercase UUID v7, each value a
 * member uid. Throws `invalid-argument` otherwise.
 */
export function parseDeleteAccountRequest(data: unknown): DeleteAccountRequest {
  if (!isPlainObject(data) || !hasExactKeys(data, REQUEST_KEYS))
    throw invalid();
  const { new_owners: newOwners } = data;
  if (!isPlainObject(newOwners)) throw invalid();
  const entries = Object.entries(newOwners);
  if (entries.length > MAX_NEW_OWNERS) throw invalid();
  const checked = new Map<string, string>();
  for (const [householdId, memberUid] of entries) {
    if (!UUID_V7.test(householdId) || !isMemberUid(memberUid)) throw invalid();
    checked.set(householdId, memberUid);
  }
  return { newOwners: checked };
}

/** The job document of the account of [uid]. */
export function deleteAccountJobRef(
  db: Firestore,
  uid: string,
): DocumentReference {
  return db
    .collection(JOBS_COLLECTION)
    .doc(`${DELETE_ACCOUNT_JOB_KIND}:${uid}`);
}

/** One active member who could become the owner, for [chooseNewOwner]. */
export interface OwnerCandidate {
  readonly uid: string;
  readonly role: unknown;
  readonly isChild: boolean;
  /** `joined_at` in milliseconds; `undefined` when missing. */
  readonly joinedAtMillis: number | undefined;
}

/** Whether [candidate] may become the owner: an editor or a viewer, not a child. */
export function mayOwn(candidate: OwnerCandidate): boolean {
  return (
    !candidate.isChild &&
    (candidate.role === "editor" || candidate.role === "viewer")
  );
}

/**
 * The owner chosen when the caller chose none: among [candidates] who
 * [mayOwn], the editor who joined first, or else the member who joined
 * first; ties by uid, a missing `joined_at` last. `undefined` when nobody
 * may own the household.
 */
export function chooseNewOwner(
  candidates: readonly OwnerCandidate[],
): string | undefined {
  const eligible = candidates.filter(mayOwn);
  const editors = eligible.filter((candidate) => candidate.role === "editor");
  const pool = editors.length > 0 ? editors : eligible;
  const sorted = [...pool].sort((a, b) => {
    const left = a.joinedAtMillis ?? Number.POSITIVE_INFINITY;
    const right = b.joinedAtMillis ?? Number.POSITIVE_INFINITY;
    if (left !== right) return left < right ? -1 : 1;
    return a.uid < b.uid ? -1 : a.uid > b.uid ? 1 : 0;
  });
  return sorted[0]?.uid;
}

function candidateOf(member: DocumentSnapshot): OwnerCandidate {
  const joinedAt: unknown = member.get("joined_at");
  return {
    uid: member.id,
    role: member.get("role") as unknown,
    isChild: member.get("is_child") === true,
    joinedAtMillis:
      joinedAt instanceof Timestamp ? joinedAt.toMillis() : undefined,
  };
}

function isTombstone(value: unknown): boolean {
  return value !== undefined && value !== null;
}

/** One household of the caller, as read in the transaction. */
interface CallerHousehold {
  readonly ref: DocumentReference;
  readonly member: DocumentSnapshot;
  /** For an active membership: every member document of the household. */
  readonly members?: readonly DocumentSnapshot[];
  readonly membershipId?: string | undefined;
  readonly membership?: DocumentSnapshot | undefined;
  /** The nutrition profiles linked to the caller's membership (Story 23.4). */
  readonly profileIds?: readonly string[];
}

/** Deletes the caller's account and its data. */
export const deleteAccount = defineCommand<
  DeleteAccountRequest,
  Record<string, never>
>({
  name: "deleteAccount",
  parse: parseDeleteAccountRequest,
  timeoutSeconds: DELETE_ACCOUNT_TIMEOUT_SECONDS,
  allowsDeletedCaller: true,
  async handler({ auth, data, db, uid, writes }) {
    const userRef = db.collection(USERS_COLLECTION).doc(uid);
    const jobRef = deleteAccountJobRef(db, uid);

    const user = await writes.get(userRef);
    if (isTombstone(user.get("deleted_at"))) {
      // Already deleted: the call continues the job, if there is one.
      const job = await writes.get(jobRef);
      if (job.exists) return {};
      throw denied();
    }
    if (!signedInRecently(auth)) throw signInAgain();

    const found = await writes.query(
      db.collectionGroup("members").where("uid", "==", uid),
    );
    const households: CallerHousehold[] = [];
    // Households of the caller already being deleted: their job may have
    // stopped, and `deleteHousehold` refuses the caller once this commits.
    const stillDeleting: string[] = [];
    const seen = new Set<string>();
    for (const member of found.docs) {
      const householdRef = member.ref.parent.parent;
      // Only `households/{hid}/members/{uid}`.
      if (
        member.id !== uid ||
        householdRef === null ||
        householdRef.parent.id !== HOUSEHOLDS_COLLECTION ||
        householdRef.parent.parent !== null ||
        seen.has(householdRef.id)
      ) {
        continue;
      }
      seen.add(householdRef.id);
      const household = await writes.get(householdRef);
      if (!household.exists) continue;
      if (isTombstone(household.get("deleted_at"))) {
        stillDeleting.push(householdRef.id);
        continue;
      }
      if (member.get("status") !== "active") {
        households.push({ ref: householdRef, member });
        continue;
      }
      const members = await writes.query(householdRef.collection("members"));
      const membershipId = storedMembershipId(member.get("membership_id"));
      const membership =
        membershipId === undefined
          ? undefined
          : await writes.get(
              householdRef.collection(MEMBERSHIPS_COLLECTION).doc(membershipId),
            );
      const profileRefs =
        membershipId === undefined
          ? []
          : await readLinkedProfileRefs(
              db,
              writes,
              householdRef.id,
              membershipId,
            );
      households.push({
        ref: householdRef,
        member,
        members: members.docs,
        membershipId,
        membership,
        profileIds: profileRefs.map((ref) => ref.id),
      });
    }

    // Every AI connection of the caller ends with the account (Story 14.1).
    const tokenRefs = await readUnrevokedTokens(db, writes, { uid });

    // Every read is done: decide everything before the first write, so a
    // refusal writes nothing.
    const deleted: { readonly hid: string; readonly memberUids: string[] }[] =
      [];
    const newOwners: {
      readonly ref: DocumentReference;
      readonly owner: string;
    }[] = [];
    const leaving: CallerHousehold[] = [];
    const former: CallerHousehold[] = [];
    const ownedWithOthers = new Set<string>();
    for (const household of households) {
      const members = household.members;
      if (members === undefined) {
        former.push(household);
        continue;
      }
      const others = members.filter(
        (member) => member.id !== uid && member.get("status") === "active",
      );
      if (others.length === 0) {
        deleted.push({
          hid: household.ref.id,
          memberUids: members.map((member) => member.id),
        });
        continue;
      }
      leaving.push(household);
      if (household.member.get("role") !== "owner") continue;
      ownedWithOthers.add(household.ref.id);
      const chosen = data.newOwners.get(household.ref.id);
      const candidates = others.map(candidateOf);
      let owner: string | undefined;
      if (chosen === undefined) {
        owner = chooseNewOwner(candidates);
      } else {
        const candidate = candidates.find((one) => one.uid === chosen);
        owner =
          candidate !== undefined && mayOwn(candidate)
            ? candidate.uid
            : undefined;
      }
      if (owner === undefined) throw cannotChooseOwner();
      newOwners.push({ ref: household.ref, owner });
    }
    for (const householdId of data.newOwners.keys()) {
      if (!ownedWithOthers.has(householdId)) throw cannotChooseOwner();
    }

    // The caller's plan sources become unapplied, never auto-applied, and
    // the households that live on are recomputed without them (Story 18.1).
    const planNow = new Date();
    const planChange = await readAccountPlanChange(
      db,
      writes,
      uid,
      new Set(leaving.map((household) => household.ref.id)),
    );

    const now = FieldValue.serverTimestamp();
    for (const { hid, memberUids } of deleted) {
      writeHouseholdDeletion({ db, writes, householdId: hid, memberUids, uid });
    }
    for (const { ref, owner } of newOwners) {
      writes.update(ref.collection("members").doc(owner), { role: "owner" });
      writes.update(ref, { owner_uid: owner });
    }
    const privateZones: { household_id: string; membership_id: string }[] = [];
    for (const household of leaving) {
      const wasOwner = household.member.get("role") === "owner";
      writes.update(household.member.ref, {
        status: "left",
        ended_at: now,
        display_name: FORMER_MEMBER_NAME,
        ...(wasOwner ? { role: "editor" } : {}),
      });
      if (household.membership?.exists === true) {
        writes.update(household.membership.ref, {
          status: "left",
          ended_at: now,
        });
      }
      if (household.membershipId !== undefined) {
        privateZones.push({
          household_id: household.ref.id,
          membership_id: household.membershipId,
        });
      }
    }
    const nutritionProfiles: { household_id: string; profile_id: string }[] =
      [];
    for (const household of leaving) {
      const profileIds = household.profileIds ?? [];
      writePurgeTombstones(db, writes, household.ref.id, uid, profileIds);
      for (const profileId of profileIds) {
        nutritionProfiles.push({
          household_id: household.ref.id,
          profile_id: profileId,
        });
      }
    }
    for (const household of former) {
      writes.update(household.member.ref, { display_name: FORMER_MEMBER_NAME });
    }
    writes.set(userRef, { deleted_at: now });
    writePlanChange(db, writes, planChange, planNow);
    revokeTokens(writes, tokenRefs);
    writes.set(jobRef, {
      kind: DELETE_ACCOUNT_JOB_KIND,
      uid,
      household_ids: [...deleted.map(({ hid }) => hid), ...stillDeleting],
      private_zones: privateZones,
      nutrition_profiles: nutritionProfiles,
      status: "running",
      created_at: now,
    });
    return {};
  },
  afterCommit: ({ db, uid }) => runAccountDeletion(db, uid),
});

/** Whether [error] is the Auth answer for a user that does not exist. */
function isUserNotFound(error: unknown): boolean {
  return (error as { code?: unknown } | null)?.code === "auth/user-not-found";
}

/** Runs [action], counting a user already gone as done. */
async function ignoringMissingUser(
  action: () => Promise<unknown>,
): Promise<void> {
  try {
    await action();
  } catch (error) {
    if (!isUserNotFound(error)) throw error;
  }
}

function privateZonesOf(
  value: unknown,
): { householdId: string; membershipId: string }[] {
  if (!Array.isArray(value)) return [];
  const zones: { householdId: string; membershipId: string }[] = [];
  for (const zone of value as unknown[]) {
    if (!isPlainObject(zone)) continue;
    const { household_id: householdId, membership_id: membershipId } = zone;
    if (
      typeof householdId === "string" &&
      UUID_V7.test(householdId) &&
      isMemberUid(membershipId)
    ) {
      zones.push({ householdId, membershipId });
    }
  }
  return zones;
}

/**
 * Runs the job that deletes the account of [uid], as described at the top
 * of this file. Does nothing when the job is missing or `done`. Safe to run
 * again after an interruption: every step deletes what is left.
 */
export async function runAccountDeletion(
  db: Firestore,
  uid: string,
): Promise<void> {
  const jobRef = deleteAccountJobRef(db, uid);
  const job = await jobRef.get();
  if (!job.exists || job.get("status") === "done") return;

  const auth = getAuth();
  await ignoringMissingUser(() => auth.revokeRefreshTokens(uid));

  const households = db.collection(HOUSEHOLDS_COLLECTION);
  for (const { householdId, membershipId } of privateZonesOf(
    job.get("private_zones"),
  )) {
    await db.recursiveDelete(
      households
        .doc(householdId)
        .collection(PRIVATE_COLLECTION)
        .doc(membershipId),
    );
  }

  const profiles: unknown = job.get("nutrition_profiles");
  if (Array.isArray(profiles)) {
    for (const entry of profiles as unknown[]) {
      if (!isPlainObject(entry)) continue;
      const { household_id: householdId, profile_id: profileId } = entry;
      if (
        typeof householdId === "string" &&
        UUID_V7.test(householdId) &&
        typeof profileId === "string" &&
        UUID_V7.test(profileId)
      ) {
        await runProfilePurge(db, householdId, profileId);
      }
    }
  }

  const householdIds: unknown = job.get("household_ids");
  if (Array.isArray(householdIds)) {
    for (const householdId of householdIds as unknown[]) {
      if (typeof householdId === "string" && UUID_V7.test(householdId)) {
        await runHouseholdDeletion(db, householdId);
      }
    }
  }

  const userRef = db.collection(USERS_COLLECTION).doc(uid);
  for (const collection of await userRef.listCollections()) {
    await db.recursiveDelete(collection);
  }
  await db.collection(INVITE_ATTEMPTS_COLLECTION).doc(uid).delete();

  await ignoringMissingUser(() => auth.deleteUser(uid));

  const now = FieldValue.serverTimestamp();
  await jobRef.update({
    status: "done",
    finished_at: now,
    server_updated_at: now,
    household_ids: FieldValue.delete(),
    private_zones: FieldValue.delete(),
    nutrition_profiles: FieldValue.delete(),
  });
}
