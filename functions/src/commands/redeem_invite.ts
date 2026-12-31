// `redeemInvite` (Story 2.4, FR-4, AD-5, AD-23): checks an invite code and,
// when asked, joins its household. One Command serves both steps of S4:
// - `join: false` checks the invite and answers its household name and role,
//   so the invited person sees where they are going before confirming;
// - `join: true` joins the household with the invite's role.
//
// The checks, in this order, all reads before any write:
// 1. The caller is blocked (`invite_attempts/{uid}.blocked_until` after now):
//    `resource-exhausted`.
// 2. The code is looked up with a collection-group query on `invites` inside
//    the transaction. No match, more than one match (two households picked
//    the same code), or a household that is missing or deleted: a wrong
//    code. The failed attempt is counted and committed ([refuse]), then
//    `not-found`.
// 3. The caller is already an `active` member of that household:
//    `already_member`, with their current role. Nothing is written and the
//    invite stays as it is.
// 4. The invite was used, revoked or expired (`created_at` + 7 days):
//    `failed-precondition` with `details.reason` `used`, `revoked` or
//    `expired`.
// 5. `join: false`: `invited`, nothing written.
// 6. `join: true`: writes `members/{uid}` (a new `membership_id`, the
//    invite's role; the old `display_name` is kept on a new join), a new
//    `memberships/{membership_id}` and the invite's `used_at` / `used_by`,
//    then `joined`. Two people using one invite at the same time: the
//    transaction lets one join; the other then finds it `used`. On a join
//    back (Story 6.6), the member's earlier `membership_id`s go into
//    `past_membership_ids` (the old list, then the last `membership_id`, no
//    repeats), so other members still see "Tài khoản riêng của <tên>" on old
//    transfers to or from `pf:{old membership_id}`. A first join writes no
//    such field.
//
// Wrong codes are counted per user in `invite_attempts/{uid}` (server only):
// `{uid, failed_count, window_started_at, blocked_until?}`. Only step 2
// counts. A window lasts [INVITE_ATTEMPT_WINDOW_MS]; the
// [INVITE_ATTEMPT_LIMIT]th wrong code in one window blocks the caller for
// [INVITE_BLOCK_MS] and starts the count again. [ASSUMPTION] limits.
//
// Time fields are server timestamps and never `null` (the app reads a `null`
// time as one still on its way). The audit row and the logs hold IDs only:
// never the code, the household name or a person's name (AD-15).
import { FieldValue, Timestamp, type DocumentData, type DocumentSnapshot } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/https';
import { v7 as uuidv7 } from 'uuid';

import { defineCommand, refuse } from '../command/define_command.ts';
import { readMemberPlanChange, writePlanChange } from '../plan/entitlement_apply.ts';
import { displayNameOf, HOUSEHOLDS_COLLECTION } from './create_household.ts';
import { storedMembershipId } from './end_membership.ts';
import { hasExactKeys, isPlainObject } from './request_checks.ts';

/** How long an invite can be used after `created_at` (7 days, [ASSUMPTION]). */
export const INVITE_LIFETIME_MS = 7 * 24 * 60 * 60 * 1000;

/** Wrong codes in one window that block the caller. */
export const INVITE_ATTEMPT_LIMIT = 5;

/** How long one window of wrong codes lasts (15 minutes). */
export const INVITE_ATTEMPT_WINDOW_MS = 15 * 60 * 1000;

/** How long a blocked caller waits (15 minutes). */
export const INVITE_BLOCK_MS = 15 * 60 * 1000;

/** Root collection of the wrong-code counters, one document per uid. */
export const INVITE_ATTEMPTS_COLLECTION = 'invite_attempts';

/** Sub-collection of a household holding its invites (Story 2.3). */
export const INVITES_COLLECTION = 'invites';

/** An invite code: 28 Crockford base32 characters in upper case. */
export const INVITE_CODE = /^[0-9A-HJKMNP-TV-Z]{28}$/;

/** The roles an invite can give. */
const INVITE_ROLES = ['editor', 'viewer'] as const;

const REQUEST_KEYS = ['code', 'join'];

/** A checked `redeemInvite` request. */
export interface RedeemInviteRequest {
  /** The invite code, a secret: never logged. */
  readonly code: string;
  /** Whether to join (`true`) or only check the invite (`false`). */
  readonly join: boolean;
}

/** What `redeemInvite` answers. */
export interface RedeemInviteResponse {
  readonly status: 'invited' | 'joined' | 'already_member';
  readonly household_id: string;
  readonly household_name: string;
  /** The invite's role; for `already_member`, the caller's current role. */
  readonly role: string;
}

/** Why an invite cannot be used, in `HttpsError.details.reason`. */
export type InviteRefusalReason = 'used' | 'revoked' | 'expired';

function invalid(): HttpsError {
  // A fixed message: the request data never goes back into the error.
  return new HttpsError('invalid-argument', 'Invalid invite request.');
}

/**
 * Checks a `redeemInvite` request: exactly `{code, join}`, `code` an invite
 * code ([INVITE_CODE]) and `join` a boolean. Throws `invalid-argument`
 * otherwise; such a call is not counted as a wrong code.
 */
export function parseRedeemInviteRequest(data: unknown): RedeemInviteRequest {
  if (!isPlainObject(data) || !hasExactKeys(data, REQUEST_KEYS)) throw invalid();
  const { code, join } = data;
  if (typeof code !== 'string' || !INVITE_CODE.test(code)) throw invalid();
  if (typeof join !== 'boolean') throw invalid();
  return { code, join };
}

/** Whether [value] is a `Timestamp` after [nowMs]. */
function isAfter(value: unknown, nowMs: number): boolean {
  return value instanceof Timestamp && value.toMillis() > nowMs;
}

/**
 * The next `invite_attempts/{uid}` document after one more wrong code at
 * [nowMs], from the current one [previous]: counted in the current window,
 * or in a new one when there is none or it is over. The
 * [INVITE_ATTEMPT_LIMIT]th wrong code sets `blocked_until` and starts the
 * count again; `blocked` tells it.
 */
export function nextAttempts(
  uid: string,
  previous: DocumentData | undefined,
  nowMs: number,
): { readonly data: DocumentData; readonly blocked: boolean } {
  const windowStart: unknown = previous?.window_started_at;
  const count: unknown = previous?.failed_count;
  const inWindow =
    windowStart instanceof Timestamp &&
    nowMs - windowStart.toMillis() < INVITE_ATTEMPT_WINDOW_MS &&
    typeof count === 'number' &&
    Number.isInteger(count) &&
    count >= 0;
  const failed = (inWindow ? count : 0) + 1;
  if (failed >= INVITE_ATTEMPT_LIMIT) {
    return {
      data: {
        uid,
        failed_count: 0,
        window_started_at: FieldValue.serverTimestamp(),
        blocked_until: Timestamp.fromMillis(nowMs + INVITE_BLOCK_MS),
      },
      blocked: true,
    };
  }
  return {
    data: {
      uid,
      failed_count: failed,
      window_started_at: inWindow ? windowStart : FieldValue.serverTimestamp(),
    },
    blocked: false,
  };
}

function tooManyAttempts(): HttpsError {
  return new HttpsError('resource-exhausted', 'Too many wrong invite codes. Try again later.');
}

function notFound(): HttpsError {
  return new HttpsError('not-found', 'Invite not found.');
}

function cannotUse(reason: InviteRefusalReason): HttpsError {
  return new HttpsError('failed-precondition', 'The invite cannot be used.', { reason });
}

/** Whether [field] of [snapshot] is set: present and not `null`. */
function isSet(snapshot: DocumentSnapshot, field: string): boolean {
  const value: unknown = snapshot.get(field);
  return value !== undefined && value !== null;
}

/**
 * The `past_membership_ids` of a member who joins again (Story 6.6): the
 * valid IDs of [previous] in order, then [lastMembershipId] always last,
 * without repeats. `undefined` when [lastMembershipId] is not a valid
 * `membership_id` (a first join), so no such field is written.
 */
export function pastMembershipIdsOf(previous: unknown, lastMembershipId: unknown): string[] | undefined {
  const last = storedMembershipId(lastMembershipId);
  if (last === undefined) return undefined;
  const ids: string[] = [];
  for (const value of Array.isArray(previous) ? (previous as unknown[]) : []) {
    const id = storedMembershipId(value);
    if (id !== undefined && id !== last && !ids.includes(id)) ids.push(id);
  }
  ids.push(last);
  return ids;
}

/** Checks an invite code and, with `join: true`, joins its household. */
export const redeemInvite = defineCommand<RedeemInviteRequest, RedeemInviteResponse>({
  name: 'redeemInvite',
  parse: parseRedeemInviteRequest,
  async handler({ auth, data, db, uid, writes, setHouseholdId }) {
    const nowMs = Date.now();
    const attemptsRef = db.collection(INVITE_ATTEMPTS_COLLECTION).doc(uid);
    const attempts = await writes.get(attemptsRef);

    // 1. Blocked.
    if (isAfter(attempts.get('blocked_until'), nowMs)) return refuse(tooManyAttempts());

    const wrongCode = () => {
      const next = nextAttempts(uid, attempts.data(), nowMs);
      writes.set(attemptsRef, next.data);
      return refuse(next.blocked ? tooManyAttempts() : notFound());
    };

    // 2. The invite and its household. `limit(2)` is enough to tell one
    // match from several.
    const matches = await writes.query(db.collectionGroup(INVITES_COLLECTION).where('code', '==', data.code).limit(2));
    if (matches.size !== 1) return wrongCode();
    const invite = matches.docs[0]!;
    const householdRef = invite.ref.parent.parent;
    if (
      householdRef === null ||
      householdRef.parent.id !== HOUSEHOLDS_COLLECTION ||
      householdRef.parent.parent !== null
    ) {
      return wrongCode();
    }
    const household = await writes.get(householdRef);
    const householdName: unknown = household.get('name');
    if (!household.exists || isSet(household, 'deleted_at') || typeof householdName !== 'string') {
      return wrongCode();
    }
    const role: unknown = invite.get('role');
    if (!(INVITE_ROLES as readonly unknown[]).includes(role)) return wrongCode();
    const hid = householdRef.id;
    setHouseholdId(hid);

    // 3. Already a member.
    const memberRef = householdRef.collection('members').doc(uid);
    const member = await writes.get(memberRef);
    const currentRole: unknown = member.get('role');
    if (member.exists && member.get('status') === 'active' && typeof currentRole === 'string') {
      return { status: 'already_member', household_id: hid, household_name: householdName, role: currentRole };
    }

    // 4. Used, revoked, expired.
    if (isSet(invite, 'used_at')) return refuse(cannotUse('used'));
    if (isSet(invite, 'revoked_at')) return refuse(cannotUse('revoked'));
    const createdAt: unknown = invite.get('created_at');
    if (!(createdAt instanceof Timestamp) || nowMs >= createdAt.toMillis() + INVITE_LIFETIME_MS) {
      return refuse(cannotUse('expired'));
    }

    const answer = { household_id: hid, household_name: householdName, role: role as string };

    // 5. Only a check.
    if (!data.join) return { status: 'invited', ...answer };

    // 6. Join. An editor can carry plan sources, so the joiner's unapplied
    // ones may apply here (Story 18.1, AD-33).
    const planNow = new Date();
    const planChange = await readMemberPlanChange({
      db,
      writes,
      now: planNow,
      uid,
      hid,
      eligibleAfter: role === 'editor',
      activeAfter: true,
    });
    const now = FieldValue.serverTimestamp();
    const membershipId = uuidv7();
    const oldName: unknown = member.get('display_name');
    const pastMembershipIds = pastMembershipIdsOf(member.get('past_membership_ids'), member.get('membership_id'));
    writes.set(memberRef, {
      uid,
      role,
      status: 'active',
      membership_id: membershipId,
      write_locked: false,
      is_child: false,
      display_name: typeof oldName === 'string' ? oldName : displayNameOf(auth),
      joined_at: now,
      ...(pastMembershipIds === undefined ? {} : { past_membership_ids: pastMembershipIds }),
    });
    writes.create(householdRef.collection('memberships').doc(membershipId), {
      id: membershipId,
      uid,
      status: 'active',
      created_at: now,
    });
    writes.update(invite.ref, { used_at: now, used_by: uid });
    writePlanChange(db, writes, planChange, planNow);
    return { status: 'joined', ...answer };
  },
});
