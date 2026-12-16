// `adminListFraudFlags` (Story 18.7, AD-34): what S60 shows. The open flags,
// newest first (at most 100), each with the user's email and its counts. A
// view: it needs no recent sign-in and writes only its audit row. Evidence is
// counts only; no code, amount or name goes back.
import { getAuth } from 'firebase-admin/auth';
import { Timestamp } from 'firebase-admin/firestore';

import { parseListRequest } from '../admin/fraud.ts';
import { defineCommand } from '../command/define_command.ts';
import { FRAUD_FLAGS_COLLECTION } from './revenuecat_webhook.ts';

/** The most flags returned. */
export const MAX_LISTED_FLAGS = 100;

/** One open flag as S60 lists it. */
export interface FraudFlagRow {
  readonly id: string;
  readonly kind: string;
  readonly uid: string;
  readonly email: string;
  readonly created_at: string | null;
  /** The number fields of the evidence (counts, days, minutes). */
  readonly counts: Readonly<Record<string, number>>;
}

/** What `adminListFraudFlags` returns. */
export interface ListFraudFlagsResponse {
  readonly flags: readonly FraudFlagRow[];
}

function countsOf(evidence: unknown): Record<string, number> {
  const counts: Record<string, number> = {};
  if (typeof evidence !== 'object' || evidence === null) return counts;
  for (const [key, value] of Object.entries(evidence)) {
    if (typeof value === 'number') counts[key] = value;
  }
  return counts;
}

export const adminListFraudFlags = defineCommand<null, ListFraudFlagsResponse>({
  name: 'adminListFraudFlags',
  requireAdmin: true,
  parse: parseListRequest,
  async handler({ db, writes, setAdminAudit }) {
    setAdminAudit({ target: FRAUD_FLAGS_COLLECTION, reason: 'view' });
    const found = await writes.query(
      db
        .collection(FRAUD_FLAGS_COLLECTION)
        .where('status', '==', 'open')
        .orderBy('created_at', 'desc')
        .limit(MAX_LISTED_FLAGS),
    );
    const uids = [
      ...new Set(
        found.docs.flatMap((doc) => {
          const uid: unknown = doc.get('uid');
          return typeof uid === 'string' ? [uid] : [];
        }),
      ),
    ];
    const emails = new Map<string, string>();
    if (uids.length > 0) {
      const users = await getAuth().getUsers(uids.map((uid) => ({ uid })));
      for (const user of users.users) emails.set(user.uid, user.email ?? '');
    }
    const flags = found.docs.map((doc): FraudFlagRow => {
      const uid: unknown = doc.get('uid');
      const kind: unknown = doc.get('kind');
      const createdAt: unknown = doc.get('created_at');
      return {
        id: doc.id,
        kind: typeof kind === 'string' ? kind : 'unknown',
        uid: typeof uid === 'string' ? uid : '',
        email: typeof uid === 'string' ? (emails.get(uid) ?? '') : '',
        created_at: createdAt instanceof Timestamp ? createdAt.toDate().toISOString() : null,
        counts: countsOf(doc.get('evidence')),
      };
    });
    return { flags };
  },
});
