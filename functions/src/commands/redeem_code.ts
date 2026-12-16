// `redeemCode` (Story 18.6, FR-69, AD-33): a signed-in user enters a promo
// code and gets Premium for the months of its batch. App Check is checked in
// the handler (`appCheckInHandler`), so a failure can be counted for the fraud
// rules of Story 18.7. Every attempt, failed ones too (not those refused as
// `rate_limited`), is written to `promo_attempts`. In one transaction the
// success increments `uses` and `redeemed`, creates the redemption and the
// `promo` source, applies it (the household named, or the only eligible one)
// and recomputes `server/plan`.
//
// Failures are `failed-precondition` with `details: {kind}` and a fixed
// message: they never tell whether another code exists. The raw code is read
// from the request, hashed, and never written anywhere. The audit row holds
// IDs only.
import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/https';
import { v7 as uuidv7 } from 'uuid';

import { appCheckFailuresFlag, redeemBurstFlag, sharedDeviceFlag, SHARED_DEVICE_DAYS } from '../admin/fraud.ts';
import { addMonths } from '../admin/users.ts';
import { defineCommand, refuse, type CommandRefusal } from '../command/define_command.ts';
import {
  emptyPlanChange,
  readEligibleHouseholds,
  touchHousehold,
  writePlanChange,
} from '../plan/entitlement_apply.ts';
import { ENTITLEMENTS_COLLECTION } from '../plan/recompute_household_plan.ts';
import {
  deviceHashOf,
  hmacCode,
  isRedeemExpired,
  isWellFormedCode,
  normalizeCode,
  parseRedeemRequest,
  PROMO_ATTEMPTS_COLLECTION,
  PROMO_BATCHES_COLLECTION,
  PROMO_CODES_COLLECTION,
  PROMO_REDEMPTIONS_COLLECTION,
  rateLimitDecision,
  type RedeemRequest,
} from '../promo/codes.ts';
import { PROMO_CODE_PEPPER } from '../promo/pepper.ts';
import { ADMIN_USER_META_COLLECTION } from './aggregate_admin_stats.ts';
import { readOpenFlagKinds, writeFraudFlags } from './fraud_flags.ts';

/** What `redeemCode` returns. */
export interface RedeemCodeResponse {
  /** The household the Premium applies to; `null` when the user must choose one. */
  readonly applied_household_id: string | null;
  readonly months: number;
}

/** The fixed failure kinds of a redeem. */
export type RedeemFailureKind =
  | 'invalid'
  | 'expired'
  | 'used_up'
  | 'already_redeemed'
  | 'blocked'
  | 'rate_limited';

const MESSAGES: Readonly<Record<RedeemFailureKind, string>> = {
  invalid: 'The code is not valid.',
  expired: 'The code has expired.',
  used_up: 'The code has no uses left.',
  already_redeemed: 'You already redeemed a code of this batch.',
  blocked: 'This account cannot redeem codes.',
  rate_limited: 'Too many attempts. Try again later.',
};

function failure(kind: RedeemFailureKind): CommandRefusal {
  return refuse(new HttpsError('failed-precondition', MESSAGES[kind], { kind }));
}

function timesOf(docs: readonly { get(field: string): unknown }[], kind: 'redeem' | 'app_check_failed'): Date[] {
  return docs.flatMap((doc) => {
    const at = doc.get('at');
    return at instanceof Timestamp && doc.get('kind') === kind ? [at.toDate()] : [];
  });
}

export const redeemCode = defineCommand<RedeemRequest, RedeemCodeResponse>({
  name: 'redeemCode',
  appCheckInHandler: true,
  secrets: [PROMO_CODE_PEPPER],
  parse: parseRedeemRequest,
  async handler({ data, uid, db, writes, appCheckValid, setHouseholdId }) {
    const now = new Date();
    const pepper = PROMO_CODE_PEPPER.value();
    const deviceHash = deviceHashOf(pepper, data.deviceId);
    const attempts = db.collection(PROMO_ATTEMPTS_COLLECTION);

    const attempt = (kind: 'redeem' | 'app_check_failed'): void => {
      writes.create(attempts.doc(uuidv7()), {
        uid,
        device_hash: deviceHash,
        kind,
        at: Timestamp.fromDate(now),
      });
    };

    // Reads first (a transaction cannot read after it wrote): the attempts of
    // this uid and of this device in the last day, the flags the uid has open
    // and the redeems from this device (for `shared_device`).
    const dayAgo = Timestamp.fromMillis(now.getTime() - 86_400_000);
    const byUid = await writes.query(
      attempts.where('uid', '==', uid).where('at', '>=', dayAgo).orderBy('at', 'desc').limit(100),
    );
    const openKinds = await readOpenFlagKinds(db, writes, uid);

    if (!appCheckValid) {
      const failures = [...timesOf(byUid.docs, 'app_check_failed'), now];
      attempt('app_check_failed');
      writeFraudFlags(db, writes, [appCheckFailuresFlag(uid, failures, now)], openKinds, now);
      return refuse(new HttpsError('permission-denied', 'App Check failed.', { kind: 'app_check' }));
    }

    // Rate limits: attempts of this uid in the last hour and of this device in the last day.
    const byDevice = await writes.query(
      attempts.where('device_hash', '==', deviceHash).where('at', '>=', dayAgo).orderBy('at', 'desc').limit(50),
    );
    const uidTimes = timesOf(byUid.docs, 'redeem');
    if (rateLimitDecision({ uidTimes, deviceTimes: timesOf(byDevice.docs, 'redeem') }, now)) {
      return failure('rate_limited');
    }
    const burst = redeemBurstFlag(uid, [...uidTimes, now], now);
    const deviceRedemptions = await writes.query(
      db
        .collection(PROMO_REDEMPTIONS_COLLECTION)
        .where('device_hash', '==', deviceHash)
        .where('redeemed_at', '>=', Timestamp.fromMillis(now.getTime() - SHARED_DEVICE_DAYS * 86_400_000))
        .limit(100),
    );

    const meta = await writes.get(db.collection(ADMIN_USER_META_COLLECTION).doc(uid));
    const normalized = normalizeCode(data.code);
    const wellFormed = isWellFormedCode(normalized);
    const codeRef = db.collection(PROMO_CODES_COLLECTION).doc(wellFormed ? hmacCode(pepper, normalized) : 'none');
    const code = wellFormed ? await writes.get(codeRef) : undefined;
    const batchId: unknown = code?.exists === true ? code.get('batch_id') : undefined;
    const batchRef =
      typeof batchId === 'string' ? db.collection(PROMO_BATCHES_COLLECTION).doc(batchId) : undefined;
    const batch = batchRef === undefined ? undefined : await writes.get(batchRef);
    // One redemption per user and batch: its ID is fixed, so two parallel calls
    // with different codes of the batch cannot both create it.
    const redemptionRef =
      batchRef === undefined ? undefined : db.collection(PROMO_REDEMPTIONS_COLLECTION).doc(`${uid}_${batchRef.id}`);
    const prior = redemptionRef === undefined ? undefined : await writes.get(redemptionRef);

    const isSet = (value: unknown): boolean => value !== undefined && value !== null;
    let kind: RedeemFailureKind | undefined;
    if (meta.get('redeem_blocked') === true) {
      kind = 'blocked';
    } else if (
      code?.exists !== true ||
      batch?.exists !== true ||
      isSet(code.get('disabled_at')) ||
      isSet(batch.get('disabled_at'))
    ) {
      kind = 'invalid';
    } else if (isRedeemExpired(String(batch.get('redeem_by')), now)) {
      kind = 'expired';
    } else if (Number(code.get('uses')) >= Number(code.get('max_uses'))) {
      kind = 'used_up';
    } else if (prior?.exists === true) {
      kind = 'already_redeemed';
    }
    if (kind !== undefined) {
      attempt('redeem');
      writeFraudFlags(db, writes, [burst], openKinds, now);
      return failure(kind);
    }
    if (code === undefined || batch === undefined || batchRef === undefined) return failure('invalid');

    const months = Number(batch.get('months'));
    const eligible = await readEligibleHouseholds(db, writes, uid);
    const target =
      data.householdId !== null
        ? eligible.has(data.householdId)
          ? data.householdId
          : undefined
        : eligible.size === 1
          ? [...eligible][0]
          : undefined;
    const change = emptyPlanChange();
    const entitlementId = uuidv7();
    const expiresAt = addMonths(now, months);
    if (target !== undefined) {
      const touch = await touchHousehold(db, writes, change, target);
      touch.added.push({
        id: entitlementId,
        ownerUid: uid,
        input: {
          source: 'promo',
          tier: 'premium',
          startsAt: now,
          expiresAt,
          revokedAt: null,
          ownerActive: true,
        },
      });
      setHouseholdId(target);
    }

    attempt('redeem');
    const accounts = deviceRedemptions.docs.flatMap((doc) => {
      const at: unknown = doc.get('redeemed_at');
      const redeemer: unknown = doc.get('uid');
      return at instanceof Timestamp && typeof redeemer === 'string' ? [{ uid: redeemer, at: at.toDate() }] : [];
    });
    writeFraudFlags(
      db,
      writes,
      [burst, sharedDeviceFlag(uid, deviceHash, [...accounts, { uid, at: now }], now)],
      openKinds,
      now,
    );
    writes.update(codeRef, { uses: Number(code.get('uses')) + 1 });
    writes.update(batchRef, { redeemed: Number(batch.get('redeemed')) + 1 });
    writes.create(redemptionRef ?? db.collection(PROMO_REDEMPTIONS_COLLECTION).doc(uuidv7()), {
      uid,
      batch_id: batchRef.id,
      code_hmac: codeRef.id,
      device_hash: deviceHash,
      redeemed_at: Timestamp.fromDate(now),
      entitlement_id: entitlementId,
    });
    writes.create(db.collection(ENTITLEMENTS_COLLECTION).doc(entitlementId), {
      owner_uid: uid,
      source: 'promo',
      tier: 'premium',
      applied_hid: target ?? null,
      starts_at: Timestamp.fromDate(now),
      expires_at: Timestamp.fromDate(expiresAt),
      revoked_at: null,
      revoked_by: null,
      reason: null,
      store_ref: null,
      promo_batch_id: batchRef.id,
      created_by: uid,
      created_at: Timestamp.fromDate(now),
    });
    writePlanChange(db, writes, change, now);
    return { applied_household_id: target ?? null, months };
  },
});
