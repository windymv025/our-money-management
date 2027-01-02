// Ends one membership of a household (Story 2.7, FR-6, AD-3, AD-23), for
// `removeMember` and `leaveHousehold`, inside the Command's transaction:
//
// 1. Reads, before any write: `memberships/{membership_id}` and every
//    document of the private zone `private/{membership_id}/{c}` for each
//    `c` in [PRIVATE_ZONE_COLLECTIONS], then `private/{membership_id}`
//    itself; then the note suggestions of the member for this household,
//    `users/{uid}/note_suggestions` where `household_id` is the household
//    (Story 3.15). The queries run in the transaction, so the documents they
//    find are locked until it commits.
// 2. Writes: `members/{uid}` gets `status` and `ended_at`; `memberships/
//    {membership_id}` gets the same when it exists (an older household may
//    lack it); every private-zone document is deleted, then the zone's own
//    document; every note suggestion found is deleted. The private zone of
//    any other membership, the suggestions of other households and those of
//    other users are never touched.
//
// The private zone is deleted at once, without a tombstone first (the
// exception to AD-5 that the Story 2.7 spec records): only the holder of
// `membership_id` reads it, and only while it is `active` (AD-3). In the
// same commit it stops being active, so no device could ever read a
// tombstone there. Other devices learn of the end from `members/{uid}`
// (`status`, `ended_at`, `server_updated_at`), which stays. Deleting in the
// same transaction never leaves an orphaned private zone behind.
//
// Every live `mcp_tokens` document of the member for the household gets
// `revoked_at` in the same commit (Story 14.1, AD-26).
//
// The nutrition profiles linked to the membership get a tombstone and a job
// (`purge_nutrition`) in the same commit; the caller's `afterCommit` runs the
// jobs (nutrition/purge_profile.ts, Story 23.4).
//
// The note suggestions are deleted at once too (the same exception): they
// hold the notes of the household's transactions, which the member may no
// longer see, and only that member reads them. A device still offline may
// write a few of them back after the commit; the app never shows them, as
// it reads the suggestions of the open household only.
import { FieldValue, type DocumentReference, type Firestore } from 'firebase-admin/firestore';

import type { CommandWrites } from '../command/define_command.ts';
import { HOUSEHOLDS_COLLECTION } from './create_household.ts';
import { readLinkedProfileRefs, writePurgeTombstones } from '../nutrition/purge_profile.ts';
import { readUnrevokedTokens, revokeTokens } from './mcp_token_store.ts';
import { isMemberUid } from './request_checks.ts';

/** Root collection of the per-user documents. */
export const USERS_COLLECTION = 'users';

/** Sub-collection of `users/{uid}` holding the note suggestions (AD-3). */
export const NOTE_SUGGESTIONS_COLLECTION = 'note_suggestions';

/** The status an ended membership gets. */
export type EndedStatus = 'left' | 'removed';

/** Sub-collection of a household holding the private zones (AD-3). */
export const PRIVATE_COLLECTION = 'private';

/** Sub-collection of a household holding one document per membership. */
export const MEMBERSHIPS_COLLECTION = 'memberships';

/** The collections of one private zone (spine, "Đường dẫn Firestore"). */
export const PRIVATE_ZONE_COLLECTIONS = [
  'accounts',
  'account_groups',
  'transactions',
  'transfer_sides',
  'attachments',
  'history',
  'recurring_rules',
  'templates',
  'proposals',
] as const;

/**
 * The `membership_id` stored in a member document, when it can name a
 * document (1 to 128 characters without `/`); `undefined` otherwise.
 */
export function storedMembershipId(value: unknown): string | undefined {
  return isMemberUid(value) ? value : undefined;
}

/** What [endMembership] needs. */
export interface EndMembership {
  readonly db: Firestore;
  readonly writes: CommandWrites;
  readonly householdId: string;
  /** The member whose membership ends. */
  readonly uid: string;
  /** Their `membership_id`, or `undefined` when the member has none. */
  readonly membershipId: string | undefined;
  readonly status: EndedStatus;
}

/**
 * Ends the membership of [EndMembership.uid] with [EndMembership.status]
 * and deletes its private zone and the member's note suggestions for the
 * household, as described at the top of this file. Call
 * it after the Command's own reads: it reads first, then writes, so no read
 * may follow it.
 */
export async function endMembership(end: EndMembership): Promise<void> {
  const { db, writes, householdId, uid, membershipId, status } = end;
  const householdRef = db.collection(HOUSEHOLDS_COLLECTION).doc(householdId);
  const memberRef = householdRef.collection('members').doc(uid);

  let membershipRef: DocumentReference | undefined;
  const privateDocs: DocumentReference[] = [];
  let zoneRef: DocumentReference | undefined;
  if (membershipId !== undefined) {
    const membership = await writes.get(householdRef.collection(MEMBERSHIPS_COLLECTION).doc(membershipId));
    if (membership.exists) membershipRef = membership.ref;
    const zone = householdRef.collection(PRIVATE_COLLECTION).doc(membershipId);
    for (const name of PRIVATE_ZONE_COLLECTIONS) {
      const snapshot = await writes.query(zone.collection(name));
      for (const doc of snapshot.docs) privateDocs.push(doc.ref);
    }
    if ((await writes.get(zone)).exists) zoneRef = zone;
  }
  const suggestions = await writes.query(
    db
      .collection(USERS_COLLECTION)
      .doc(uid)
      .collection(NOTE_SUGGESTIONS_COLLECTION)
      .where('household_id', '==', householdId),
  );

  // The AI connections of this membership end with it (Story 14.1, AD-26).
  const tokens = await readUnrevokedTokens(db, writes, { uid, hid: householdId });

  // The nutrition profiles linked to this membership are purged with it
  // (Story 23.4): tombstone and job here, the hard delete after the commit.
  const profileRefs =
    membershipId === undefined ? [] : await readLinkedProfileRefs(db, writes, householdId, membershipId);

  // Every read is done: the writes follow.
  const ended = { status, ended_at: FieldValue.serverTimestamp() };
  writes.update(memberRef, ended);
  if (membershipRef !== undefined) writes.update(membershipRef, ended);
  for (const ref of privateDocs) writes.delete(ref);
  if (zoneRef !== undefined) writes.delete(zoneRef);
  for (const doc of suggestions.docs) writes.delete(doc.ref);
  revokeTokens(writes, tokens);
  writePurgeTombstones(
    db,
    writes,
    householdId,
    uid,
    profileRefs.map((ref) => ref.id),
  );
}
