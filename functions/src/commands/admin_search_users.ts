// `adminSearchUsers` (Story 18.5, FR-71, AD-34): finds users by email, an exact
// match or a prefix (case does not matter, 3 characters at least), at most 20.
// Admin Auth cannot search by prefix, so the Command walks `listUsers` page by
// page and stops once it has 20; only an admin calls it, and a household's
// size makes that enough. It reads Auth, `users/{uid}.last_active_on` and the
// user's `entitlements`, nothing else; it never lists everybody.
import { getAuth } from 'firebase-admin/auth';
import type { DocumentData, Firestore } from 'firebase-admin/firestore';

import { emailMatches, MAX_SEARCH_RESULTS, parseSearchRequest } from '../admin/users.ts';
import { defineCommand, type CommandWrites } from '../command/define_command.ts';
import { effectivePlan } from '../plan/effective_plan.ts';
import { ENTITLEMENTS_COLLECTION, planRowOf } from '../plan/recompute_household_plan.ts';

/** One search result. */
export interface AdminUserHit {
  readonly uid: string;
  readonly email: string;
  readonly created_at: string | null;
  readonly last_active_on: string | null;
  readonly plan: AdminPlanSummary;
}

/** The Plan a user has from their own sources: tier and winning source. */
export interface AdminPlanSummary {
  readonly tier: string;
  readonly source: string | null;
}

/** What `adminSearchUsers` returns. */
export interface AdminSearchUsersResponse {
  readonly users: readonly AdminUserHit[];
}

/** The Plan [uid]'s sources give at [now], as a summary. Reads. */
export async function planSummaryOf(
  db: Firestore,
  writes: CommandWrites,
  uid: string,
  now: Date,
): Promise<AdminPlanSummary> {
  const found = await writes.query(db.collection(ENTITLEMENTS_COLLECTION).where('owner_uid', '==', uid));
  const rows = found.docs.flatMap((doc) => {
    const row = planRowOf(doc, true);
    return row === undefined ? [] : [row.input];
  });
  const plan = effectivePlan(rows, now);
  return { tier: plan.tier, source: plan.source };
}

/** The `last_active_on` day of a `users` document, or `null`. */
export function lastActiveOf(data: DocumentData | undefined): string | null {
  const value: unknown = data?.last_active_on;
  return typeof value === 'string' ? value : null;
}

export const adminSearchUsers = defineCommand<{ readonly query: string }, AdminSearchUsersResponse>({
  name: 'adminSearchUsers',
  requireAdmin: true,
  parse: parseSearchRequest,
  async handler({ data, db, writes, setAdminAudit }) {
    setAdminAudit({ target: 'users', reason: 'search' });
    const auth = getAuth();
    const matches = [];
    let pageToken: string | undefined;
    do {
      const page = await auth.listUsers(1000, pageToken);
      for (const user of page.users) {
        if (emailMatches(user.email, data.query)) matches.push(user);
        if (matches.length >= MAX_SEARCH_RESULTS) break;
      }
      pageToken = matches.length >= MAX_SEARCH_RESULTS ? undefined : page.pageToken;
    } while (pageToken !== undefined);

    const now = new Date();
    const users: AdminUserHit[] = [];
    for (const user of matches) {
      const profile = await writes.get(db.collection('users').doc(user.uid));
      const created = new Date(user.metadata.creationTime);
      users.push({
        uid: user.uid,
        email: user.email ?? '',
        created_at: Number.isNaN(created.getTime()) ? null : created.toISOString(),
        last_active_on: lastActiveOf(profile.data()),
        plan: await planSummaryOf(db, writes, user.uid, now),
      });
    }
    return { users };
  },
});
