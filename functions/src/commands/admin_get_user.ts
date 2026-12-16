// `adminGetUser` (Story 18.5, FR-71, AD-34): everything S58 shows about one
// user. It reads only Admin Auth, `users/{uid}`, `admin_user_meta/{uid}`,
// the user's `entitlements`, their open `fraud_flags`, the last 20
// `audit_log` rows about them, and the `members` documents that give each
// household's short ID, the user's role and the member count. It never reads
// a household's name, a ledger collection or a private zone.
import { getAuth } from 'firebase-admin/auth';
import { Timestamp, type DocumentSnapshot } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/https';

import { MAX_AUDIT_ROWS, parseGetUserRequest, shortId } from '../admin/users.ts';
import { AUDIT_LOG_COLLECTION } from '../command/audit_log.ts';
import { defineCommand } from '../command/define_command.ts';
import { isSourceActive } from '../plan/effective_plan.ts';
import { ENTITLEMENT_NOTES_COLLECTION, ENTITLEMENTS_COLLECTION, planRowOf } from '../plan/recompute_household_plan.ts';
import { ADMIN_USER_META_COLLECTION } from './aggregate_admin_stats.ts';
import { HOUSEHOLDS_COLLECTION } from './create_household.ts';
import { lastActiveOf, planSummaryOf, type AdminPlanSummary } from './admin_search_users.ts';
import { FRAUD_FLAGS_COLLECTION } from './revenuecat_webhook.ts';

/** One household of the user: a short ID, their role and the member count. */
export interface AdminUserHousehold {
  readonly id: string;
  readonly role: string;
  readonly member_count: number;
}

/** One Plan source of the user. */
export interface AdminUserSource {
  readonly id: string;
  readonly source: string;
  readonly tier: string;
  readonly starts_at: string | null;
  readonly expires_at: string | null;
  readonly revoked_at: string | null;
  /** `active`, `expired` or `revoked`. */
  readonly state: string;
  readonly applied_hid: string | null;
  readonly reason: string | null;
}

/** One open fraud flag. */
export interface AdminUserFlag {
  readonly id: string;
  readonly kind: string;
  readonly created_at: string | null;
}

/** One audit row about the user. */
export interface AdminUserAuditRow {
  readonly action: string;
  readonly actor_uid: string | null;
  readonly reason: string | null;
  readonly result: string;
  readonly at: string | null;
}

/** What `adminGetUser` returns. */
export interface AdminGetUserResponse {
  readonly uid: string;
  readonly email: string;
  readonly created_at: string | null;
  readonly last_active_on: string | null;
  readonly active_days_30: number;
  readonly platforms: readonly string[];
  readonly disabled: boolean;
  readonly redeem_blocked: boolean;
  readonly plan: AdminPlanSummary;
  readonly households: readonly AdminUserHousehold[];
  readonly sources: readonly AdminUserSource[];
  readonly fraud_flags: readonly AdminUserFlag[];
  readonly audit: readonly AdminUserAuditRow[];
}

function isoOf(value: unknown): string | null {
  return value instanceof Timestamp ? value.toDate().toISOString() : null;
}

function stringOr(value: unknown): string | null {
  return typeof value === 'string' ? value : null;
}

function sourceOf(doc: DocumentSnapshot, note: DocumentSnapshot, now: Date): AdminUserSource | undefined {
  const row = planRowOf(doc, true);
  if (row === undefined) return undefined;
  let state = 'active';
  if (row.input.revokedAt !== null) state = 'revoked';
  else if (!isSourceActive(row.input, now)) state = 'expired';
  return {
    id: doc.id,
    source: row.input.source,
    tier: row.input.tier,
    starts_at: isoOf(doc.get('starts_at')),
    expires_at: isoOf(doc.get('expires_at')),
    revoked_at: isoOf(doc.get('revoked_at')),
    state,
    applied_hid: stringOr(doc.get('applied_hid')),
    reason: stringOr(note.get('reason')),
  };
}

export const adminGetUser = defineCommand<{ readonly uid: string }, AdminGetUserResponse>({
  name: 'adminGetUser',
  requireAdmin: true,
  parse: parseGetUserRequest,
  async handler({ data, db, writes, setAdminAudit }) {
    // A view changes nothing, so it is not "about" the user: it stays out of their audit list.
    setAdminAudit({ target: 'users', reason: 'view' });
    let user;
    try {
      user = await getAuth().getUser(data.uid);
    } catch {
      throw new HttpsError('not-found', 'User not found.');
    }
    const now = new Date();
    const profile = await writes.get(db.collection('users').doc(data.uid));
    const meta = await writes.get(db.collection(ADMIN_USER_META_COLLECTION).doc(data.uid));
    const plan = await planSummaryOf(db, writes, data.uid, now);

    const entitlements = await writes.query(db.collection(ENTITLEMENTS_COLLECTION).where('owner_uid', '==', data.uid));
    const notes = await Promise.all(
      entitlements.docs.map((doc) => writes.get(db.collection(ENTITLEMENT_NOTES_COLLECTION).doc(doc.id))),
    );
    const sources = entitlements.docs
      .flatMap((doc, index) => {
        const source = sourceOf(doc, notes[index] as DocumentSnapshot, now);
        return source === undefined ? [] : [source];
      })
      .sort((a, b) => (b.starts_at ?? '').localeCompare(a.starts_at ?? ''));

    const households: AdminUserHousehold[] = [];
    const memberships = await writes.query(db.collectionGroup('members').where('uid', '==', data.uid));
    for (const member of memberships.docs) {
      const household = member.ref.parent.parent;
      if (
        member.id !== data.uid ||
        household === null ||
        household.parent.id !== HOUSEHOLDS_COLLECTION ||
        household.parent.parent !== null ||
        member.get('status') !== 'active'
      ) {
        continue;
      }
      const members = await writes.query(household.collection('members').where('status', '==', 'active'));
      households.push({
        id: shortId(household.id),
        role: stringOr(member.get('role')) ?? 'viewer',
        member_count: members.size,
      });
    }

    const flags = await writes.query(
      db.collection(FRAUD_FLAGS_COLLECTION).where('uid', '==', data.uid).where('status', '==', 'open'),
    );
    const audit = await writes.query(
      db
        .collection(AUDIT_LOG_COLLECTION)
        .where('target', '==', data.uid)
        .orderBy('server_time', 'desc')
        .limit(MAX_AUDIT_ROWS),
    );

    const days: unknown = meta.get('active_days_30');
    const platforms: unknown = meta.get('platforms');
    return {
      uid: user.uid,
      email: user.email ?? '',
      created_at: ((created) => (Number.isNaN(created.getTime()) ? null : created.toISOString()))(
        new Date(user.metadata.creationTime),
      ),
      last_active_on: lastActiveOf(profile.data()),
      active_days_30: typeof days === 'number' ? days : 0,
      platforms: Array.isArray(platforms) ? platforms.filter((p): p is string => typeof p === 'string') : [],
      disabled: user.disabled,
      redeem_blocked: meta.get('redeem_blocked') === true,
      plan,
      households,
      sources,
      fraud_flags: flags.docs.map((doc) => ({
        id: doc.id,
        kind: stringOr(doc.get('kind')) ?? 'unknown',
        created_at: isoOf(doc.get('created_at')),
      })),
      audit: audit.docs.map((doc) => ({
        action: stringOr(doc.get('action')) ?? stringOr(doc.get('command')) ?? 'unknown',
        actor_uid: stringOr(doc.get('actor_uid')),
        reason: stringOr(doc.get('reason')),
        result: stringOr(doc.get('result')) ?? 'succeeded',
        at: isoOf(doc.get('server_time')),
      })),
    };
  },
});
