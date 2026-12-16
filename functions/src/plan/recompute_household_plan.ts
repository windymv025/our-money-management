// `recomputeHouseholdPlan(hid)` (Story 18.1, spine AD-33): writes
// `households/{hid}/server/plan`, the summary every active member reads, from
// the entitlement sources applied to the household (`applied_hid == hid`).
//
// It runs inside the transaction of the Command, webhook or job that changed
// a source or a member, in two steps because Firestore transactions need
// every read before the first write:
//
// 1. [readPlanReads] reads the sources applied to the household and, for each
//    owner, their member document. Call it before the first write.
// 2. [planFromReads] computes the Plan (pure, through `effectivePlan`), taking
//    into account what the Command is about to change ([PlanAdjustments]), and
//    [writeHouseholdPlan] writes it.
//
// [recomputeHouseholdPlan] does both for a caller that has nothing else to
// write. The document holds `tier`, `source`, `expires_at`, `sources` (the
// sources active now, short: `tier`, `source`, `expires_at`, `owner_uid`) and
// `server_updated_at`. The app runs `effectivePlan` over `sources` again, so
// an expiry takes effect before the hourly job runs. No names, no amounts.
import {
  Timestamp,
  type DocumentData,
  type DocumentReference,
  type DocumentSnapshot,
  type Firestore,
} from 'firebase-admin/firestore';

import type { CommandWrites } from '../command/define_command.ts';
import {
  effectivePlan,
  isSourceActive,
  type EffectivePlan,
  type PlanSourceInput,
  type PlanSourceKind,
  type SourceTier,
} from './effective_plan.ts';

/** Root collection of the entitlement sources (AD-33). */
export const ENTITLEMENTS_COLLECTION = 'entitlements';

/**
 * Admin notes on a plan source, keyed by the entitlement ID. Server only:
 * the owner reads their own `entitlements`, so the admin's free-text reason
 * lives here instead.
 */
export const ENTITLEMENT_NOTES_COLLECTION = 'entitlement_admin_notes';

/** Sub-collection of a household holding the server-written summaries. */
export const SERVER_COLLECTION = 'server';

/** The document of the household's Plan in [SERVER_COLLECTION]. */
export const PLAN_DOCUMENT = 'plan';

const HOUSEHOLDS_COLLECTION = 'households';

/** One source, with the ID and owner the summary needs. */
export interface PlanRow {
  readonly id: string;
  readonly ownerUid: string;
  readonly input: PlanSourceInput;
}

/** What [readPlanReads] found for one household. */
export interface PlanReads {
  readonly hid: string;
  /** Every source with `applied_hid == hid`. */
  readonly entitlements: readonly DocumentSnapshot[];
  /** The owners with an active member document in the household. */
  readonly activeOwners: ReadonlySet<string>;
}

/** Changes the Command makes, which the reads do not show yet. */
export interface PlanAdjustments {
  /** Sources that leave the household. */
  readonly excludeIds?: ReadonlySet<string>;
  /** Members that stop being active. */
  readonly inactiveUids?: ReadonlySet<string>;
  /** Sources that join the household (their owner counts as active). */
  readonly added?: readonly PlanRow[];
}

/** The reference of `households/{hid}/server/plan`. */
export function planDocumentRef(db: Firestore, hid: string): DocumentReference {
  return db.collection(HOUSEHOLDS_COLLECTION).doc(hid).collection(SERVER_COLLECTION).doc(PLAN_DOCUMENT);
}

function dateOf(value: unknown): Date | null {
  return value instanceof Timestamp ? value.toDate() : null;
}

function isTier(value: unknown): value is SourceTier {
  return value === 'premium' || value === 'ai_ultra_plus';
}

function isKind(value: unknown): value is PlanSourceKind {
  return value === 'store' || value === 'grant' || value === 'promo';
}

/**
 * The row of an entitlement document, or `undefined` when its `tier`,
 * `source` or `owner_uid` is not valid (such a source gives no Plan).
 */
export function planRowOf(snapshot: DocumentSnapshot, ownerActive: boolean): PlanRow | undefined {
  const tier: unknown = snapshot.get('tier');
  const source: unknown = snapshot.get('source');
  const ownerUid: unknown = snapshot.get('owner_uid');
  if (!isTier(tier) || !isKind(source) || typeof ownerUid !== 'string') return undefined;
  return {
    id: snapshot.id,
    ownerUid,
    input: {
      source,
      tier,
      startsAt: dateOf(snapshot.get('starts_at')),
      expiresAt: dateOf(snapshot.get('expires_at')),
      revokedAt: dateOf(snapshot.get('revoked_at')),
      ownerActive,
    },
  };
}

/** Reads the sources applied to [hid] and their owners' member documents. */
export async function readPlanReads(db: Firestore, writes: CommandWrites, hid: string): Promise<PlanReads> {
  const applied = await writes.query(db.collection(ENTITLEMENTS_COLLECTION).where('applied_hid', '==', hid));
  const owners = new Set<string>();
  for (const doc of applied.docs) {
    const owner: unknown = doc.get('owner_uid');
    if (typeof owner === 'string') owners.add(owner);
  }
  const activeOwners = new Set<string>();
  const members = db.collection(HOUSEHOLDS_COLLECTION).doc(hid).collection('members');
  for (const owner of owners) {
    const member = await writes.get(members.doc(owner));
    if (member.exists && member.get('status') === 'active') activeOwners.add(owner);
  }
  return { hid, entitlements: applied.docs, activeOwners };
}

/** The Plan of a household at a moment, and the active sources behind it. */
export interface ComputedPlan {
  readonly plan: EffectivePlan;
  readonly active: readonly PlanRow[];
}

/** Computes the Plan from [reads] with [adjustments] applied; pure. */
export function planFromReads(reads: PlanReads, now: Date, adjustments: PlanAdjustments = {}): ComputedPlan {
  const rows: PlanRow[] = [];
  for (const doc of reads.entitlements) {
    if (adjustments.excludeIds?.has(doc.id) ?? false) continue;
    const owner: unknown = doc.get('owner_uid');
    const ownerActive =
      typeof owner === 'string' && reads.activeOwners.has(owner) && !(adjustments.inactiveUids?.has(owner) ?? false);
    const row = planRowOf(doc, ownerActive);
    if (row !== undefined) rows.push(row);
  }
  for (const added of adjustments.added ?? []) {
    if (!rows.some((row) => row.id === added.id)) rows.push(added);
  }
  return {
    plan: effectivePlan(
      rows.map((row) => row.input),
      now,
    ),
    active: rows.filter((row) => isSourceActive(row.input, now)),
  };
}

function timestampOf(date: Date | null): Timestamp | null {
  return date === null ? null : Timestamp.fromDate(date);
}

/** The data of `server/plan` for [computed], without `server_updated_at`. */
export function planDocumentData(computed: ComputedPlan): DocumentData {
  const { plan, active } = computed;
  return {
    tier: plan.tier,
    source: plan.source,
    expires_at: timestampOf(plan.expiresAt),
    sources: active.map((row) => ({
      tier: row.input.tier,
      source: row.input.source,
      expires_at: timestampOf(row.input.expiresAt),
      owner_uid: row.ownerUid,
    })),
  };
}

/** Writes `server/plan` of [hid]; the Command adds `server_updated_at`. */
export function writeHouseholdPlan(db: Firestore, writes: CommandWrites, hid: string, computed: ComputedPlan): void {
  writes.set(planDocumentRef(db, hid), planDocumentData(computed));
}

/**
 * Reads, computes and writes the Plan of [hid] in one go, for a caller with
 * no other read to make after it.
 */
export async function recomputeHouseholdPlan(
  db: Firestore,
  writes: CommandWrites,
  hid: string,
  now: Date,
  adjustments: PlanAdjustments = {},
): Promise<ComputedPlan> {
  const reads = await readPlanReads(db, writes, hid);
  const computed = planFromReads(reads, now, adjustments);
  writeHouseholdPlan(db, writes, hid, computed);
  return computed;
}
