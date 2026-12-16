// `adminGetSession` (Story 18.3, AD-34): the first admin Command. It reads no
// data and writes nothing but its audit row; it answers `{admin: true}` to a
// caller whose ID token carries the `admin` claim, so the admin console has a
// real Command to call and the client can check the claim end to end. Any
// other caller gets `permission-denied` from `requireAdmin`.
import { defineCommand } from '../command/define_command.ts';

/** What `adminGetSession` returns. */
export interface AdminSessionResponse {
  readonly admin: true;
}

export const adminGetSession = defineCommand<null, AdminSessionResponse>({
  name: 'adminGetSession',
  requireAdmin: true,
  parse: () => null,
  handler({ uid, setAdminAudit }) {
    setAdminAudit({ target: uid, reason: 'session' });
    return Promise.resolve({ admin: true });
  },
});
