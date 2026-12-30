// `purgeAccount` (FR-7, AD-5, AD-12): deletes a money account that is
// already deleted for good, with its incomes and expenses.
//
// In the Command's transaction, all reads before any write:
// 1. The caller has `manage_accounts_and_categories` (a shared account) or
//    `manage_own_private_funds` (a private fund, looked up in the caller's
//    own zone only), otherwise `permission-denied`.
// 2. The account is missing: `not-found`. It is not deleted:
//    `failed-precondition`.
// 3. `purged_at` is written on the account and, for a bank, on the deleted
//    debit cards linked to it, which cannot be restored without it.
//
// After the commit every income and expense of those accounts is deleted
// with its edit history, photos and installment plan. Until then, and on a device that
// still has them in its cache, they are hidden: their account is purged.
//
// The account document stays as a tombstone, and so do its transfers: a
// transfer with an account still in use shows and counts there, and needs
// the name of its other side. Rules refuse every client write to a purged
// account.
//
// Calling again continues an interrupted purge. The audit row and the logs
// hold IDs only (AD-15).
import { FieldValue, type DocumentReference, type Firestore, type QueryDocumentSnapshot } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { HttpsError } from 'firebase-functions/https';

import { defineCommand } from '../command/define_command.ts';
import { requireHouseholdPermission } from '../command/household_access.ts';
import { HOUSEHOLDS_COLLECTION } from './create_household.ts';
import { PRIVATE_COLLECTION } from './end_membership.ts';
import { hasExactKeys, isPlainObject, UUID_V7 } from './request_checks.ts';

const REQUEST_KEYS = ['household_id', 'account_id', 'private'];

/** Timeout of the Command: the hard delete runs in the same call. */
export const PURGE_ACCOUNT_TIMEOUT_SECONDS = 300;

/** Transactions read at a time, and the most values an `in` filter takes. */
const PAGE = 30;

/** Pages deleted at the same time. */
const PARALLEL_PAGES = 10;

/** Largest batch Firestore takes. */
const BATCH_LIMIT = 500;

/** gRPC status of a batch whose `lastUpdateTime` no longer matches. */
const FAILED_PRECONDITION = 9;

/** A checked `purgeAccount` request. */
export interface PurgeAccountRequest {
  readonly householdId: string;
  readonly accountId: string;
  /** Whether the account is a private fund of the caller. */
  readonly isPrivate: boolean;
}

function invalid(): HttpsError {
  // A fixed message: the request data never goes back into the error.
  return new HttpsError('invalid-argument', 'Invalid account purge request.');
}

/**
 * Checks a request: exactly `{household_id, account_id, private}`, two
 * lowercase UUID v7 and a boolean. Throws `invalid-argument` otherwise.
 */
export function parsePurgeAccountRequest(data: unknown): PurgeAccountRequest {
  if (!isPlainObject(data) || !hasExactKeys(data, REQUEST_KEYS)) throw invalid();
  const { household_id: householdId, account_id: accountId, private: isPrivate } = data;
  if (typeof householdId !== 'string' || !UUID_V7.test(householdId)) throw invalid();
  if (typeof accountId !== 'string' || !UUID_V7.test(accountId)) throw invalid();
  if (typeof isPrivate !== 'boolean') throw invalid();
  return { householdId, accountId, isPrivate };
}

function isSet(value: unknown): boolean {
  return value !== undefined && value !== null;
}

/** The household, or the caller's private zone in it, that holds the account. */
function zoneRef(db: Firestore, householdId: string, membershipId: string | undefined): DocumentReference {
  const household = db.collection(HOUSEHOLDS_COLLECTION).doc(householdId);
  return membershipId === undefined ? household : household.collection(PRIVATE_COLLECTION).doc(membershipId);
}

/** Deletes one photo from Storage; one already gone is fine. */
async function deletePhoto(path: string): Promise<void> {
  await getStorage().bucket().file(path).delete({ ignoreNotFound: true });
}

/**
 * Hard-deletes every income and expense of account [accountId] in [zone],
 * with their edit history, photos and installment plans. Safe to run again.
 */
export async function deleteAccountTransactions(
  db: Firestore,
  zone: DocumentReference,
  accountId: string,
  removePhoto: (path: string) => Promise<void> = deletePhoto,
): Promise<void> {
  const own = zone
    .collection('transactions')
    .where('account_id', '==', accountId)
    .where('kind', 'in', ['income', 'expense']);
  for (;;) {
    const found = await own.limit(PAGE * PARALLEL_PAGES).get();
    if (found.empty) return;
    const pages: QueryDocumentSnapshot[][] = [];
    for (let i = 0; i < found.docs.length; i += PAGE) {
      pages.push(found.docs.slice(i, i + PAGE));
    }
    await Promise.all(
      pages.map(async (page) => {
        const ids = page.map((doc) => doc.id);
        const [history, photos, plans] = await Promise.all([
          zone.collection('history').where('transaction_id', 'in', ids).get(),
          zone.collection('attachments').where('transaction_id', 'in', ids).get(),
          zone.collection('installment_plans').where('transaction_id', 'in', ids).get(),
        ]);
        const companions = [...history.docs, ...photos.docs, ...plans.docs].map((doc) => doc.ref);
        // The last batch holds the transactions, so an interrupted purge
        // finds them again.
        const room = BATCH_LIMIT - page.length;
        while (companions.length > room) {
          const batch = db.batch();
          for (const ref of companions.splice(0, BATCH_LIMIT)) batch.delete(ref);
          await batch.commit();
        }
        const batch = db.batch();
        for (const ref of companions) batch.delete(ref);
        // A transaction edited since it was read may be on another account
        // now: the batch fails and the next round reads it again.
        for (const doc of page) batch.delete(doc.ref, { lastUpdateTime: doc.updateTime });
        try {
          await batch.commit();
        } catch (error) {
          if ((error as { code?: unknown }).code === FAILED_PRECONDITION) return;
          throw error;
        }
        for (const photo of photos.docs) {
          const path: unknown = photo.get('path');
          // Members write the path: only a photo of this zone is deleted.
          if (typeof path === 'string' && path.startsWith(`${zone.path}/attachments/`)) await removePhoto(path);
        }
      }),
    );
  }
}

/** Deletes a deleted money account for good. */
export const purgeAccount = defineCommand<PurgeAccountRequest, Record<string, never>>({
  name: 'purgeAccount',
  parse: parsePurgeAccountRequest,
  timeoutSeconds: PURGE_ACCOUNT_TIMEOUT_SECONDS,
  async handler({ data, db, uid, writes, setHouseholdId }) {
    const { householdId, accountId, isPrivate } = data;
    setHouseholdId(householdId);
    const caller = await requireHouseholdPermission({
      db,
      writes,
      uid,
      householdId,
      permission: isPrivate ? 'manage_own_private_funds' : 'manage_accounts_and_categories',
    });
    const accounts = zoneRef(db, householdId, isPrivate ? caller.membershipId : undefined).collection('accounts');
    const account = await writes.get(accounts.doc(accountId));
    if (!account.exists) throw new HttpsError('not-found', 'Account not found.');
    if (!isSet(account.get('deleted_at'))) {
      throw new HttpsError('failed-precondition', 'The account is not deleted.');
    }
    const cards = await writes.query(accounts.where('linked_account_id', '==', accountId));
    const now = FieldValue.serverTimestamp();
    for (const doc of [account, ...cards.docs]) {
      if (isSet(doc.get('deleted_at')) && !isSet(doc.get('purged_at'))) {
        writes.update(doc.ref, { purged_at: now });
      }
    }
    return {};
  },
  async afterCommit({ db, data, uid }) {
    const { householdId, accountId, isPrivate } = data;
    let membershipId: string | undefined;
    if (isPrivate) {
      const member = await zoneRef(db, householdId, undefined).collection('members').doc(uid).get();
      membershipId = member.get('membership_id') as string;
    }
    const zone = zoneRef(db, householdId, membershipId);
    const cards = await zone.collection('accounts').where('linked_account_id', '==', accountId).get();
    const purged = cards.docs.filter((doc) => isSet(doc.get('deleted_at')) && isSet(doc.get('purged_at'))).map((doc) => doc.id);
    for (const id of [accountId, ...purged]) await deleteAccountTransactions(db, zone, id);
  },
});
