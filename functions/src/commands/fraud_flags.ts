// Reading and writing `fraud_flags` for the Commands that raise them
// (Story 18.7, FR-71). A flag is created only when the user has no open flag of
// the same kind. Reads go first (a transaction cannot read after it wrote).
import { Timestamp, type Firestore } from 'firebase-admin/firestore';
import { v7 as uuidv7 } from 'uuid';

import { newFlags, planMismatchFlag, type FraudFlagDraft } from '../admin/fraud.ts';
import type { CommandWrites } from '../command/define_command.ts';
import { FRAUD_FLAGS_COLLECTION } from './revenuecat_webhook.ts';

/** The kinds of flag [uid] already has open. */
export async function readOpenFlagKinds(db: Firestore, writes: CommandWrites, uid: string): Promise<Set<string>> {
  const open = await writes.query(
    db.collection(FRAUD_FLAGS_COLLECTION).where('uid', '==', uid).where('status', '==', 'open'),
  );
  return new Set(open.docs.map((doc) => String(doc.get('kind'))));
}

/** Writes the flags of [drafts] that are not duplicates of [openKinds]; returns how many. */
export function writeFraudFlags(
  db: Firestore,
  writes: CommandWrites,
  drafts: readonly (FraudFlagDraft | undefined)[],
  openKinds: ReadonlySet<string>,
  now: Date,
): number {
  const fresh = newFlags(drafts, openKinds);
  for (const draft of fresh) {
    writes.create(db.collection(FRAUD_FLAGS_COLLECTION).doc(uuidv7()), {
      kind: draft.kind,
      uid: draft.uid,
      evidence: draft.evidence,
      status: 'open',
      created_at: Timestamp.fromDate(now),
    });
  }
  return fresh.length;
}

/**
 * For a Command that is limited by the Plan: raises `plan_mismatch` when the
 * client declared a tier other than the server's. The Command still runs on
 * the server's Plan; nothing is revoked or blocked.
 */
export async function raisePlanMismatch(
  db: Firestore,
  writes: CommandWrites,
  uid: string,
  declaredTier: string,
  serverTier: string,
  now: Date,
): Promise<boolean> {
  const draft = planMismatchFlag(uid, declaredTier, serverTier);
  if (draft === undefined) return false;
  const open = await readOpenFlagKinds(db, writes, uid);
  return writeFraudFlags(db, writes, [draft], open, now) > 0;
}
