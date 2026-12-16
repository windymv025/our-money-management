// `revenueCatWebhook` (Story 18.2, FR-33, FR-69, AD-5, AD-33): RevenueCat
// calls it for every purchase, renewal, expiry, cancellation, refund and
// transfer, and it keeps one `store` entitlement source per purchase and the
// household Plan right. An HTTP function, an exception to "everything is a
// callable Command" like `mcp`.
//
// 1. The `Authorization` header must equal the Secret Manager secret
//    `REVENUECAT_WEBHOOK_SECRET`, compared in constant time; otherwise 401
//    and nothing is written.
// 2. One transaction per event: `revenuecat_events/{event.id}` is created
//    first-come, so a repeated or parallel event does nothing twice.
// 3. Events about an unknown user or product are answered 200 and stored as
//    `ignored`, so RevenueCat does not retry them.
//
// The source is identified by `store_ref` (the original transaction ID).
// OurMoney never revokes a purchase itself: only a refund from the store
// does (`revoked_at`, `reason: store_refund`). Logs and audit rows hold IDs
// and the event type only, never a price, receipt or transaction.
import { createHash, timingSafeEqual } from 'node:crypto';
import type { IncomingMessage, ServerResponse } from 'node:http';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp, type DocumentSnapshot, type Firestore } from 'firebase-admin/firestore';
import { defineSecret } from 'firebase-functions/params';
import { onRequest } from 'firebase-functions/https';
import { v7 as uuidv7 } from 'uuid';

import { AUDIT_LOG_COLLECTION, auditLogDocument, isSafeId } from '../command/audit_log.ts';
import { COMMAND_REGION, type CommandWrites } from '../command/define_command.ts';
import { commandLog } from '../command/logger.ts';
import {
  emptyPlanChange,
  readEligibleHouseholds,
  touchHousehold,
  writePlanChange,
  type PlanChange,
} from '../plan/entitlement_apply.ts';
import { ENTITLEMENTS_COLLECTION, type PlanRow } from '../plan/recompute_household_plan.ts';
import type { SourceTier } from '../plan/effective_plan.ts';
import { isActingType, parseRevenueCatEvent, type RevenueCatEvent } from '../plan/revenuecat_event.ts';
import { jobWrites } from './expire_entitlements.ts';

/** The Secret Manager secret RevenueCat sends in the `Authorization` header. */
export const REVENUECAT_WEBHOOK_SECRET = defineSecret('REVENUECAT_WEBHOOK_SECRET');

/** Root collection of the handled events (server only). */
export const REVENUECAT_EVENTS_COLLECTION = 'revenuecat_events';

/** Root collection of the fraud flags (Story 18.7 reads them; server only). */
export const FRAUD_FLAGS_COLLECTION = 'fraud_flags';

/** Name used in the audit rows and logs. */
export const REVENUECAT_WEBHOOK = 'revenueCatWebhook';

/** A refund of a source active for at least this long raises `refund_after_use` [ASSUMPTION]. */
export const REFUND_AFTER_USE_DAYS = 3;

const DAY_MILLIS = 24 * 60 * 60 * 1000;
const HOUSEHOLDS_COLLECTION = 'households';

/** What happened to one event. */
export type EventOutcome = 'processed' | 'ignored' | 'duplicate';

/** Whether [uid] is a real user of the project. */
export type UserExists = (uid: string) => Promise<boolean>;

/** Checks Firebase Auth; any error other than "no such user" is thrown so RevenueCat retries. */
export async function authUserExists(uid: string): Promise<boolean> {
  if (!isSafeId(uid)) return false;
  const app = getApps().find((candidate) => candidate.name === '[DEFAULT]') ?? initializeApp();
  try {
    await getAuth(app).getUser(uid);
    return true;
  } catch (error) {
    if ((error as { code?: unknown }).code === 'auth/user-not-found') return false;
    throw error;
  }
}

function isRevoked(source: DocumentSnapshot): boolean {
  const revoked: unknown = source.get('revoked_at');
  return revoked !== undefined && revoked !== null;
}

function appliedHidOf(source: DocumentSnapshot): string | null {
  const value: unknown = source.get('applied_hid');
  return typeof value === 'string' && value.length > 0 ? value : null;
}

function rowOf(id: string, ownerUid: string, tier: SourceTier, startsAt: Date, expiresAt: Date | null): PlanRow {
  return { id, ownerUid, input: { source: 'store', tier, startsAt, expiresAt, revokedAt: null, ownerActive: true } };
}

/** The household [hid] if it is a live household, else `undefined`. */
async function liveHousehold(writes: CommandWrites, db: Firestore, hid: string): Promise<string | undefined> {
  const snapshot = await writes.get(db.collection(HOUSEHOLDS_COLLECTION).doc(hid));
  const deletedAt: unknown = snapshot.get('deleted_at');
  return snapshot.exists && (deletedAt === undefined || deletedAt === null) ? hid : undefined;
}

/** Everything one event decides, built by the reads and applied by the writes. */
interface Decision {
  readonly change: PlanChange;
  readonly ownerUid: string;
  readonly entitlementId: string;
  readonly write: () => void;
  readonly flagRefund?: { readonly activeDays: number };
}

/**
 * Handles one event in one transaction. [userExists] is asked about the
 * users the event names before the transaction starts.
 */
export async function processRevenueCatEvent(
  db: Firestore,
  event: RevenueCatEvent,
  now: Date,
  userExists: UserExists,
): Promise<EventOutcome> {
  const acting = isActingType(event.type);
  const activating = ['INITIAL_PURCHASE', 'RENEWAL', 'PRODUCT_CHANGE', 'UNCANCELLATION'].includes(event.type);
  let known = acting;
  if (acting && activating) known = event.appUserId !== undefined && (await userExists(event.appUserId));
  if (acting && event.type === 'TRANSFER') known = event.transferTo !== undefined && (await userExists(event.transferTo));

  return db.runTransaction(async (transaction) => {
    const writes = jobWrites(transaction);
    const eventRef = db.collection(REVENUECAT_EVENTS_COLLECTION).doc(event.id);
    if ((await writes.get(eventRef)).exists) return 'duplicate';

    const decision = known ? await decide(db, writes, event, now) : undefined;
    let fraudFlagExists = true;
    if (decision?.flagRefund !== undefined) {
      const open = await writes.query(
        db
          .collection(FRAUD_FLAGS_COLLECTION)
          .where('kind', '==', 'refund_after_use')
          .where('uid', '==', decision.ownerUid)
          .where('status', '==', 'open'),
      );
      fraudFlagExists = !open.empty;
    }

    // Every read is done; the writes follow.
    writes.create(eventRef, {
      type: event.type,
      status: decision === undefined ? 'ignored' : 'processed',
      entitlement_id: decision?.entitlementId ?? null,
    });
    if (decision === undefined) return 'ignored';
    decision.write();
    writePlanChange(db, writes, decision.change, now);
    if (decision.flagRefund !== undefined && !fraudFlagExists) {
      writes.create(db.collection(FRAUD_FLAGS_COLLECTION).doc(uuidv7()), {
        kind: 'refund_after_use',
        uid: decision.ownerUid,
        evidence: { entitlement_id: decision.entitlementId, active_days: decision.flagRefund.activeDays },
        status: 'open',
        created_at: Timestamp.fromDate(now),
      });
    }
    writes.create(
      db.collection(AUDIT_LOG_COLLECTION).doc(uuidv7()),
      auditLogDocument({
        command: REVENUECAT_WEBHOOK,
        uid: decision.ownerUid,
        targetIds: [decision.entitlementId, event.id],
        result: 'succeeded',
      }),
    );
    return 'processed';
  });
}

/** Reads what [event] needs and returns what to write; `undefined` when the event changes nothing. */
async function decide(
  db: Firestore,
  writes: CommandWrites,
  event: RevenueCatEvent,
  now: Date,
): Promise<Decision | undefined> {
  // A TRANSFER names users, not a purchase: it moves every store source of the old user.
  if (event.type === 'TRANSFER') return transfer(db, writes, event);
  const found =
    event.storeRef === undefined
      ? undefined
      : await writes.query(
          db.collection(ENTITLEMENTS_COLLECTION).where('store_ref', '==', event.storeRef).where('source', '==', 'store'),
        );
  const existing = found?.docs[0];
  const eventMillis = event.eventAt?.getTime();
  if (existing !== undefined) {
    const last: unknown = existing.get('last_event_ms');
    if (typeof last === 'number' && eventMillis !== undefined && last > eventMillis) return undefined;
  }
  const lastEventMs = eventMillis ?? now.getTime();
  const change = emptyPlanChange();

  if (['INITIAL_PURCHASE', 'RENEWAL', 'PRODUCT_CHANGE', 'UNCANCELLATION'].includes(event.type)) {
    return activate(db, writes, event, now, existing, change, lastEventMs);
  }
  if (existing === undefined || isRevoked(existing)) return undefined;
  const ref = existing.ref;
  const ownerUid = String(existing.get('owner_uid'));
  const applied = appliedHidOf(existing);
  const tier: unknown = existing.get('tier');
  const startsAt = (existing.get('starts_at') as Timestamp | undefined)?.toDate() ?? now;
  const base = { change, ownerUid, entitlementId: existing.id };

  if (event.type === 'CANCELLATION' && !event.refund) {
    return { ...base, write: () => writes.update(ref, { will_renew: false, last_event_ms: lastEventMs }) };
  }

  if (event.type === 'EXPIRATION') {
    const expiresAt = event.expiresAt ?? event.eventAt ?? now;
    await touchApplied(db, writes, change, applied, existing.id, () =>
      tier === 'premium' || tier === 'ai_ultra_plus' ? rowOf(existing.id, ownerUid, tier, startsAt, expiresAt) : undefined,
    );
    return {
      ...base,
      write: () =>
        writes.update(ref, { expires_at: Timestamp.fromDate(expiresAt), will_renew: false, last_event_ms: lastEventMs }),
    };
  }

  if (event.refund) {
    await touchApplied(db, writes, change, applied, existing.id, undefined);
    const activeDays = Math.floor((now.getTime() - startsAt.getTime()) / DAY_MILLIS);
    return {
      ...base,
      write: () =>
        writes.update(ref, {
          revoked_at: Timestamp.fromDate(now),
          revoked_by: 'revenuecat',
          reason: 'store_refund',
          will_renew: false,
          last_event_ms: lastEventMs,
        }),
      ...(activeDays >= REFUND_AFTER_USE_DAYS ? { flagRefund: { activeDays } } : {}),
    };
  }
  return undefined;
}

/** TRANSFER: the store sources of the old user move to the new user, unapplied. */
async function transfer(db: Firestore, writes: CommandWrites, event: RevenueCatEvent): Promise<Decision | undefined> {
  const { transferFrom: from, transferTo: to } = event;
  if (from === undefined || to === undefined || from === to) return undefined;
  const found = await writes.query(
    db.collection(ENTITLEMENTS_COLLECTION).where('owner_uid', '==', from).where('source', '==', 'store'),
  );
  // A source already touched by a later event is left alone (an out-of-order or replayed TRANSFER).
  const eventMillis = event.eventAt?.getTime();
  const moving = found.docs.filter((doc) => {
    const last: unknown = doc.get('last_event_ms');
    return !isRevoked(doc) && !(typeof last === 'number' && eventMillis !== undefined && last > eventMillis);
  });
  const first = moving[0];
  if (first === undefined) return undefined;
  const change = emptyPlanChange();
  for (const doc of moving) await touchApplied(db, writes, change, appliedHidOf(doc), doc.id, undefined);
  const lastEventMs = event.eventAt?.getTime() ?? Date.now();
  return {
    change,
    ownerUid: to,
    entitlementId: first.id,
    write: () => {
      for (const doc of moving) {
        writes.update(doc.ref, { owner_uid: to, applied_hid: null, last_event_ms: lastEventMs });
      }
    },
  };
}

/** Touches the household a source applies to (if it lives), leaving the source out or replacing it by [replacement]. */
async function touchApplied(
  db: Firestore,
  writes: CommandWrites,
  change: PlanChange,
  applied: string | null,
  id: string,
  replacement: (() => PlanRow | undefined) | undefined,
): Promise<void> {
  if (applied === null || (await liveHousehold(writes, db, applied)) === undefined) return;
  const touch = await touchHousehold(db, writes, change, applied);
  touch.excludeIds.add(id);
  const row = replacement?.();
  if (row !== undefined) touch.added.push(row);
}

async function activate(
  db: Firestore,
  writes: CommandWrites,
  event: RevenueCatEvent,
  now: Date,
  existing: DocumentSnapshot | undefined,
  change: PlanChange,
  lastEventMs: number,
): Promise<Decision | undefined> {
  const { tier, expiresAt } = event;
  if (tier === undefined || event.storeRef === undefined || expiresAt === undefined) return undefined;
  if (existing !== undefined && isRevoked(existing)) return undefined;
  const ownerUid = existing === undefined ? event.appUserId : String(existing.get('owner_uid'));
  // An event for a purchase that now belongs to another user (after a TRANSFER) is stale.
  if (ownerUid === undefined || (existing !== undefined && event.appUserId !== ownerUid)) return undefined;
  const id = existing?.id ?? uuidv7();
  const startsAt = (existing?.get('starts_at') as Timestamp | undefined)?.toDate() ?? event.purchasedAt ?? now;
  const row = rowOf(id, ownerUid, tier, startsAt, expiresAt);
  const applied = existing === undefined ? null : appliedHidOf(existing);

  let target = applied;
  if (applied !== null && (await liveHousehold(writes, db, applied)) === undefined) target = null;
  if (target === null) {
    const eligible = await readEligibleHouseholds(db, writes, ownerUid);
    if (eligible.size === 1) target = [...eligible][0] ?? null;
  }
  if (target !== null) {
    const touch = await touchHousehold(db, writes, change, target);
    touch.excludeIds.add(id);
    touch.added.push(row);
  }

  const ref = db.collection(ENTITLEMENTS_COLLECTION).doc(id);
  const shared = {
    tier,
    expires_at: Timestamp.fromDate(expiresAt),
    will_renew: true,
    last_event_ms: lastEventMs,
  };
  return {
    change,
    ownerUid,
    entitlementId: id,
    write: () => {
      if (existing === undefined) {
        writes.create(ref, {
          ...shared,
          owner_uid: ownerUid,
          source: 'store',
          applied_hid: target,
          starts_at: Timestamp.fromDate(startsAt),
          revoked_at: null,
          revoked_by: null,
          reason: null,
          store_ref: event.storeRef,
          promo_batch_id: null,
          created_by: 'revenuecat',
          created_at: Timestamp.fromDate(now),
        });
      } else {
        writes.update(ref, target === applied ? shared : { ...shared, applied_hid: target });
      }
    },
  };
}

/** What the HTTP handler needs; tests pass their own. */
export interface WebhookDeps {
  readonly db: Firestore;
  readonly secret: () => string;
  readonly now?: () => Date;
  readonly userExists?: UserExists;
}

/** A request with the body the platform already parsed. */
export type WebhookRequest = IncomingMessage & { body?: unknown };

function sha256(value: string): Buffer {
  return createHash('sha256').update(value).digest();
}

/** Constant-time comparison of the header with the secret; false for an empty secret. */
export function secretMatches(header: string | undefined, secret: string): boolean {
  if (secret.length === 0 || header === undefined) return false;
  return timingSafeEqual(sha256(header), sha256(secret));
}

function reply(res: ServerResponse, status: number): void {
  res.writeHead(status).end();
}

/** Answers one webhook call. */
export async function handleRevenueCatRequest(
  req: WebhookRequest,
  res: ServerResponse,
  deps: WebhookDeps,
): Promise<void> {
  if (req.method !== 'POST') return reply(res, 405);
  const header = req.headers.authorization;
  if (!secretMatches(typeof header === 'string' ? header : undefined, deps.secret())) {
    commandLog.write({ severity: 'WARNING', message: 'webhook_rejected', command: REVENUECAT_WEBHOOK });
    return reply(res, 401);
  }
  const event = parseRevenueCatEvent(req.body);
  if (event === undefined) return reply(res, 400);

  try {
    const outcome = await processRevenueCatEvent(
      deps.db,
      event,
      deps.now?.() ?? new Date(),
      deps.userExists ?? authUserExists,
    );
    if (outcome !== 'duplicate') {
      commandLog.write({
        severity: 'INFO',
        message: outcome === 'processed' ? 'webhook_processed' : 'webhook_ignored',
        command: REVENUECAT_WEBHOOK,
        event_type: event.type,
        event_id: event.id,
      });
    }
    return reply(res, 200);
  } catch (error) {
    commandLog.write({
      severity: 'ERROR',
      message: 'command_failed',
      command: REVENUECAT_WEBHOOK,
      event_type: event.type,
      event_id: event.id,
      error_type: error instanceof Error ? error.name : 'unknown',
    });
    // RevenueCat retries a 5xx.
    return reply(res, 500);
  }
}

/** The HTTP function; exported from `src/index.ts`. */
export const revenueCatWebhook = onRequest(
  { region: COMMAND_REGION, secrets: [REVENUECAT_WEBHOOK_SECRET], cors: false },
  async (req, res) => {
    const app = getApps().find((candidate) => candidate.name === '[DEFAULT]') ?? initializeApp();
    await handleRevenueCatRequest(req, res, {
      db: getFirestore(app),
      secret: () => REVENUECAT_WEBHOOK_SECRET.value(),
    });
  },
);
