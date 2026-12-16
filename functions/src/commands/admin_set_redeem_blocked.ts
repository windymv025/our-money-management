// `adminSetRedeemBlocked` (Story 18.5, AD-34): sets or clears the
// `redeem_blocked` flag on `admin_user_meta/{uid}`, which `redeemCode` reads.
// Needs a recent sign-in. Writes the flag (merged, so the nightly stats job's
// fields stay) and the audit row, nothing else.
import { getAuth } from 'firebase-admin/auth';
import { HttpsError } from 'firebase-functions/https';

import { parseFlagRequest } from '../admin/users.ts';
import { defineCommand } from '../command/define_command.ts';
import { ADMIN_USER_META_COLLECTION } from './aggregate_admin_stats.ts';

/** A checked `adminSetRedeemBlocked` request. */
export interface SetRedeemBlockedRequest {
  readonly uid: string;
  readonly blocked: boolean;
  readonly reason: string;
}

export const adminSetRedeemBlocked = defineCommand<SetRedeemBlockedRequest, Record<string, never>>({
  name: 'adminSetRedeemBlocked',
  requireAdmin: true,
  requireRecentAuthMinutes: 15,
  parse: (data) => {
    const { uid, value, reason } = parseFlagRequest(data, 'blocked');
    return { uid, blocked: value, reason };
  },
  async handler({ data, uid, db, writes, setAdminAudit }) {
    setAdminAudit({ target: data.uid, reason: data.reason });
    if (data.uid === uid) {
      throw new HttpsError('failed-precondition', 'An admin cannot change their own account.');
    }
    try {
      await getAuth().getUser(data.uid);
    } catch {
      throw new HttpsError('not-found', 'User not found.');
    }
    writes.set(
      db.collection(ADMIN_USER_META_COLLECTION).doc(data.uid),
      { redeem_blocked: data.blocked },
      { merge: true },
    );
    return {};
  },
});
