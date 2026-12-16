// `adminSetUserDisabled` (Story 18.5, AD-34): locks or unlocks an account in
// Admin Auth, and revokes its refresh tokens when it locks. Needs a recent
// sign-in. It deletes nothing. The Auth change runs after the transaction
// committed (it is idempotent, so a retry is safe); the audit row is written
// in the transaction. An admin cannot lock their own account.
import { getAuth } from 'firebase-admin/auth';
import { HttpsError } from 'firebase-functions/https';

import { parseFlagRequest } from '../admin/users.ts';
import { defineCommand } from '../command/define_command.ts';

/** A checked `adminSetUserDisabled` request. */
export interface SetUserDisabledRequest {
  readonly uid: string;
  readonly disabled: boolean;
  readonly reason: string;
}

export const adminSetUserDisabled = defineCommand<SetUserDisabledRequest, Record<string, never>>({
  name: 'adminSetUserDisabled',
  requireAdmin: true,
  requireRecentAuthMinutes: 15,
  parse: (data) => {
    const { uid, value, reason } = parseFlagRequest(data, 'disabled');
    return { uid, disabled: value, reason };
  },
  async handler({ data, uid, setAdminAudit }) {
    setAdminAudit({ target: data.uid, reason: data.reason });
    if (data.uid === uid) {
      throw new HttpsError('failed-precondition', 'An admin cannot lock their own account.');
    }
    try {
      await getAuth().getUser(data.uid);
    } catch {
      throw new HttpsError('not-found', 'User not found.');
    }
    return {};
  },
  async afterCommit({ data }) {
    const auth = getAuth();
    await auth.updateUser(data.uid, { disabled: data.disabled });
    if (data.disabled) await auth.revokeRefreshTokens(data.uid);
  },
});
