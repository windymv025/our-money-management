// Moving entitlement sources between households, and keeping the household
// Plan summaries right when that happens (Story 18.1, spine AD-33).
//
// A source belongs to its owner and applies to one household where the owner
// is the Chủ hộ or an Người ghi (a locked one too). The member Commands
// (`leaveHousehold`, `removeMember`, `changeRole`, `redeemInvite`,
// `transferOwnership`, `deleteHousehold`, `deleteAccount`) and
// `applyEntitlement` all change which sources apply where, and each such
// change is a [PlanChange]:
//
// 1. A `read...PlanChange` function reads what it needs. Call it with the
//    Command's other reads, before the first write.
// 2. [writePlanChange] writes the `applied_hid` updates and recomputes
//    `server/plan` of every household the change touches, once each, even
//    when several changes (several members of a deleted household) touch the
//    same one. Call it after the Command's own reads.
//
// Rules of the changes: a source whose owner stops being eligible in its
// household (left, removed, viewer now, account deleted) becomes unapplied;
// when the owner then has exactly one eligible household, their unapplied,
// open sources apply to it automatically. No source is ever deleted.
import type { DocumentReference, DocumentSnapshot, Firestore } from 'firebase-admin/firestore';

import type { CommandWrites } from '../command/define_command.ts';
import {
  ENTITLEMENTS_COLLECTION,
  planFromReads,
  planRowOf,
  readPlanReads,
  writeHouseholdPlan,
  type PlanReads,
  type PlanRow,
} from './recompute_household_plan.ts';

const HOUSEHOLDS_COLLECTION = 'households';

/** What changes for one household's Plan summary. */
interface Touch {
  readonly reads: PlanReads;
  readonly excludeIds: Set<string>;
  readonly inactiveUids: Set<string>;
  readonly added: PlanRow[];
  /** Whether `server/plan` is written (not for a household being deleted). */
  readonly write: boolean;
}

/** A read, planned change of sources and household Plans. */
export interface PlanChange {
  /** The new `applied_hid` per entitlement ID. */
  readonly updates: Map<string, { readonly ref: DocumentReference; readonly appliedHid: string | null }>;
  readonly touches: Map<string, Touch>;
}

/** A change that does nothing. */
export function emptyPlanChange(): PlanChange {
  return { updates: new Map(), touches: new Map() };
}

/** Joins [changes] into one, so each household is recomputed once. */
export function mergePlanChanges(changes: readonly PlanChange[]): PlanChange {
  const merged = emptyPlanChange();
  for (const change of changes) {
    for (const [id, update] of change.updates) merged.updates.set(id, update);
    for (const [hid, touch] of change.touches) {
      const existing = merged.touches.get(hid);
      if (existing === undefined) {
        merged.touches.set(hid, {
          reads: touch.reads,
          excludeIds: new Set(touch.excludeIds),
          inactiveUids: new Set(touch.inactiveUids),
          added: [...touch.added],
          write: touch.write,
        });
        continue;
      }
      for (const id of touch.excludeIds) existing.excludeIds.add(id);
      for (const uid of touch.inactiveUids) existing.inactiveUids.add(uid);
      for (const row of touch.added) if (!existing.added.some((one) => one.id === row.id)) existing.added.push(row);
      merged.touches.set(hid, { ...existing, write: existing.write && touch.write });
    }
  }
  return merged;
}

/** Whether a source can still give a Plan: not revoked and not expired. */
export function isOpenSource(source: DocumentSnapshot, now: Date): boolean {
  const revoked: unknown = source.get('revoked_at');
  if (revoked !== undefined && revoked !== null) return false;
  const expires: unknown = source.get('expires_at');
  if (expires === undefined || expires === null) return true;
  const millis = (expires as { toMillis?: () => number }).toMillis?.();
  return typeof millis === 'number' && millis > now.getTime();
}

function appliedHidOf(source: DocumentSnapshot): string | null {
  const value: unknown = source.get('applied_hid');
  return typeof value === 'string' ? value : null;
}

/**
 * The households where [uid] is an active Chủ hộ or Người ghi of a live
 * household, [except] left out. Reads; call before the first write.
 */
export async function readEligibleHouseholds(
  db: Firestore,
  writes: CommandWrites,
  uid: string,
  except?: string,
): Promise<Set<string>> {
  const found = await writes.query(db.collectionGroup('members').where('uid', '==', uid));
  const eligible = new Set<string>();
  for (const member of found.docs) {
    const household = member.ref.parent.parent;
    if (
      member.id !== uid ||
      household === null ||
      household.parent.id !== HOUSEHOLDS_COLLECTION ||
      household.parent.parent !== null ||
      household.id === except
    ) {
      continue;
    }
    const role: unknown = member.get('role');
    if (member.get('status') !== 'active' || (role !== 'owner' && role !== 'editor')) continue;
    const snapshot = await writes.get(household);
    const deletedAt: unknown = snapshot.get('deleted_at');
    if (!snapshot.exists || (deletedAt !== undefined && deletedAt !== null)) continue;
    eligible.add(household.id);
  }
  return eligible;
}

/** Adds the household [hid] to [change], reading its sources once. */
export async function touchHousehold(
  db: Firestore,
  writes: CommandWrites,
  change: PlanChange,
  hid: string,
  write = true,
): Promise<Touch> {
  const existing = change.touches.get(hid);
  if (existing !== undefined) return existing;
  const touch: Touch = {
    reads: await readPlanReads(db, writes, hid),
    excludeIds: new Set(),
    inactiveUids: new Set(),
    added: [],
    write,
  };
  change.touches.set(hid, touch);
  return touch;
}

/** What [readMemberPlanChange] needs. */
export interface MemberPlanChangeInput {
  readonly db: Firestore;
  readonly writes: CommandWrites;
  readonly now: Date;
  /** The member whose standing in [hid] changes. */
  readonly uid: string;
  readonly hid: string;
  /** Whether [uid] is an active Chủ hộ or Người ghi of [hid] afterwards. */
  readonly eligibleAfter: boolean;
  /** Whether [uid] is an active member of [hid] afterwards (a viewer is). */
  readonly activeAfter: boolean;
  /** The household is being deleted: its summary is not written. */
  readonly householdDeleted?: boolean;
}

/**
 * Reads what a change of [MemberPlanChangeInput.uid]'s standing in a
 * household does to sources: sources applied to the household stop applying
 * when the member is no longer eligible; when the member then (or newly) has
 * exactly one eligible household, their open, unapplied sources apply there.
 * Does nothing, with one read, for a member without sources.
 */
export async function readMemberPlanChange(input: MemberPlanChangeInput): Promise<PlanChange> {
  const { db, writes, now, uid, hid, eligibleAfter, activeAfter } = input;
  const change = emptyPlanChange();
  const mine = await writes.query(db.collection(ENTITLEMENTS_COLLECTION).where('owner_uid', '==', uid));
  if (mine.empty) return change;

  const leaving = eligibleAfter ? [] : mine.docs.filter((doc) => appliedHidOf(doc) === hid);
  const leavingIds = new Set(leaving.map((doc) => doc.id));
  const candidates = mine.docs.filter(
    (doc) => (appliedHidOf(doc) === null || leavingIds.has(doc.id)) && isOpenSource(doc, now),
  );
  if (leaving.length === 0 && candidates.length === 0) return change;

  let target: string | undefined;
  if (candidates.length > 0) {
    const eligible = await readEligibleHouseholds(db, writes, uid, hid);
    if (eligibleAfter) eligible.add(hid);
    if (eligible.size === 1) [target] = [...eligible];
  }

  if (leaving.length > 0 || target === hid) {
    const touch = await touchHousehold(db, writes, change, hid, input.householdDeleted !== true);
    for (const id of leavingIds) touch.excludeIds.add(id);
    if (!activeAfter) touch.inactiveUids.add(uid);
  }
  if (target !== undefined) {
    const touch = await touchHousehold(db, writes, change, target);
    for (const doc of candidates) {
      const row = planRowOf(doc, true);
      if (row !== undefined && appliedHidOf(doc) !== target) touch.added.push(row);
      if (appliedHidOf(doc) !== target) change.updates.set(doc.id, { ref: doc.ref, appliedHid: target });
    }
  }
  for (const doc of leaving) {
    if (!change.updates.has(doc.id)) change.updates.set(doc.id, { ref: doc.ref, appliedHid: null });
  }
  return change;
}


/**
 * Reads the change of a deleted account: every source of [uid] becomes
 * unapplied, never auto-applied. The summaries of [liveHids] (households the
 * account leaves but that live on) are recomputed without the account.
 */
export async function readAccountPlanChange(
  db: Firestore,
  writes: CommandWrites,
  uid: string,
  liveHids: ReadonlySet<string>,
): Promise<PlanChange> {
  const change = emptyPlanChange();
  const mine = await writes.query(db.collection(ENTITLEMENTS_COLLECTION).where('owner_uid', '==', uid));
  for (const doc of mine.docs) {
    const applied = appliedHidOf(doc);
    if (applied === null) continue;
    change.updates.set(doc.id, { ref: doc.ref, appliedHid: null });
    if (!liveHids.has(applied)) continue;
    const touch = await touchHousehold(db, writes, change, applied);
    touch.excludeIds.add(doc.id);
    touch.inactiveUids.add(uid);
  }
  return change;
}

/**
 * Reads the change of deleting household [hid]: the sources of its active
 * members [memberUids] become unapplied, and apply to another household when
 * their owner has exactly one left. The household's own summary is not
 * written, as the household goes away.
 */
export async function readHouseholdDeletionPlanChange(
  db: Firestore,
  writes: CommandWrites,
  hid: string,
  memberUids: readonly string[],
  now: Date,
): Promise<PlanChange> {
  const changes: PlanChange[] = [];
  for (const uid of memberUids) {
    changes.push(
      await readMemberPlanChange({
        db,
        writes,
        now,
        uid,
        hid,
        eligibleAfter: false,
        activeAfter: false,
        householdDeleted: true,
      }),
    );
  }
  return mergePlanChanges(changes);
}

/**
 * Writes [change]: the `applied_hid` of each moved source, then `server/plan`
 * of each touched household. Call it after every read of the Command.
 */
export function writePlanChange(db: Firestore, writes: CommandWrites, change: PlanChange, now: Date): void {
  for (const { ref, appliedHid } of change.updates.values()) {
    writes.update(ref, { applied_hid: appliedHid });
  }
  for (const [hid, touch] of change.touches) {
    if (!touch.write) continue;
    writeHouseholdPlan(
      db,
      writes,
      hid,
      planFromReads(touch.reads, now, {
        excludeIds: touch.excludeIds,
        inactiveUids: touch.inactiveUids,
        added: touch.added,
      }),
    );
  }
}
