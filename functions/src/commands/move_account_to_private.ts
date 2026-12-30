// `moveAccountToPrivate` (FR-7, FR-13, AD-3, AD-5, AD-22): turns a shared
// money account into a private fund of the owner who calls it, with every
// transaction it has. The app cannot do it: a client moves only its own
// transactions, one at a time.
//
// In the Command's transaction, all reads before any write:
// 1. The caller has `manage_accounts_and_categories` and
//    `manage_own_private_funds` (the owner), otherwise `permission-denied`.
// 2. A move of this account that already began is continued.
// 3. The account is missing: `not-found`. It is deleted, gold or a card,
//    counts transfers as expenses, or a card is linked to it or paid from it:
//    `failed-precondition`.
// 4. The fund is created in the caller's zone with a new ID, and becomes
//    the default receiving fund when there is none. The shared account
//    becomes a purged tombstone without its name and balance, so no device
//    writes to it any more. The job `jobs/move_to_private:{hid}:{account}`
//    (IDs only) says where the rest goes.
//
// After the commit, [runAccountMove] moves the rest, page by page:
// - incomes, expenses, and transfers with another fund of the caller go to
//   the private zone with the same ID, history and photos; a `moved: true`
//   tombstone stays in the shared book, as after a move by the app;
// - any other transfer stays in the shared book, because it counts on its
//   other side: the account becomes the alias `pf:{membership_id}` and a
//   transfer side names the fund;
// - last, templates and recurring rules go to the private zone.
//
// Every step can run again: a page only finds what still names the old
// account. A move cut short is continued by calling the Command again and
// by the hourly [resumeAccountMoves].
//
// A photo whose upload never finished has no file to move and is dropped.
import {
  FieldValue,
  Timestamp,
  type DocumentData,
  type DocumentReference,
  type DocumentSnapshot,
  type Firestore,
  type QueryDocumentSnapshot,
} from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { HttpsError } from 'firebase-functions/https';
import { v7 as uuidv7 } from 'uuid';

import { defineCommand } from '../command/define_command.ts';
import { requireHouseholdPermission } from '../command/household_access.ts';
import { HOUSEHOLDS_COLLECTION } from './create_household.ts';
import { JOBS_COLLECTION } from './delete_household.ts';
import { MEMBERSHIPS_COLLECTION, PRIVATE_COLLECTION } from './end_membership.ts';
import { hasExactKeys, isPlainObject, UUID_V7 } from './request_checks.ts';

/** `kind` of the jobs. */
export const MOVE_ACCOUNT_JOB_KIND = 'move_to_private';

/** Timeout of the Command: the move runs in the same call. */
export const MOVE_ACCOUNT_TIMEOUT_SECONDS = 540;

/** What the shared book keeps instead of the account's name. */
const TOMBSTONE_NAME = 'Quỹ riêng';

/** The types the app lets become a fund (`changeableAccountTypes`). */
const MOVABLE_TYPES = [
  'cash',
  'bank',
  'e_wallet',
  'fund',
  'loan',
  'overdraft',
  'savings',
  'investment',
  'insurance',
  'real_estate',
  'lent',
  'borrowed',
];

/** Transactions moved together; also the most values an `in` filter takes. */
const PAGE = 30;

/** Pages moved at the same time. */
const PARALLEL_PAGES = 10;

/** Largest batch Firestore takes. */
const BATCH_LIMIT = 500;

/** A move still running after this long was cut short. */
const RESUME_AFTER_MS = 15 * 60 * 1000;

/** A checked `moveAccountToPrivate` request. */
export interface MoveAccountRequest {
  readonly householdId: string;
  readonly accountId: string;
}

/** Copies and deletes files of Storage; tests replace it. */
export interface PhotoFiles {
  /** Copies a file; `false` when it does not exist. */
  readonly copy: (from: string, to: string) => Promise<boolean>;
  readonly remove: (path: string) => Promise<void>;
}

const storageFiles: PhotoFiles = {
  async copy(from, to) {
    const bucket = getStorage().bucket();
    const [exists] = await bucket.file(from).exists();
    if (exists) await bucket.file(from).copy(bucket.file(to));
    return exists;
  },
  async remove(path) {
    await getStorage().bucket().file(path).delete({ ignoreNotFound: true });
  },
};

/** Where an account goes. */
interface AccountMove {
  readonly db: Firestore;
  readonly household: DocumentReference;
  readonly zone: DocumentReference;
  readonly accountId: string;
  readonly fundId: string;
  readonly uid: string;
  readonly files: PhotoFiles;
}

/**
 * Checks a request: exactly `{household_id, account_id}`, two lowercase
 * UUID v7. Throws `invalid-argument` otherwise.
 */
export function parseMoveAccountRequest(data: unknown): MoveAccountRequest {
  const invalid = new HttpsError('invalid-argument', 'Invalid account move request.');
  if (!isPlainObject(data) || !hasExactKeys(data, ['household_id', 'account_id'])) throw invalid;
  const { household_id: householdId, account_id: accountId } = data;
  if (typeof householdId !== 'string' || !UUID_V7.test(householdId)) throw invalid;
  if (typeof accountId !== 'string' || !UUID_V7.test(accountId)) throw invalid;
  return { householdId, accountId };
}

function isSet(value: unknown): boolean {
  return value !== undefined && value !== null;
}

function isGold(currency: unknown): boolean {
  return typeof currency === 'string' && currency.startsWith('XAU-');
}

function jobRef(db: Firestore, householdId: string, accountId: string): DocumentReference {
  return db.collection(JOBS_COLLECTION).doc(`${MOVE_ACCOUNT_JOB_KIND}:${householdId}:${accountId}`);
}

/** The write protocol fields of a write by [uid] now (AD-12). */
function stamp(op: string, uid: string, schemaVersion: unknown): DocumentData {
  return {
    write_op: op,
    write_id: uuidv7(),
    edited_at: Timestamp.now(),
    updated_by: uid,
    schema_version: typeof schemaVersion === 'number' ? schemaVersion : 1,
    server_updated_at: FieldValue.serverTimestamp(),
  };
}

function chunks<T>(items: readonly T[], size: number): T[][] {
  const result: T[][] = [];
  for (let i = 0; i < items.length; i += size) result.push(items.slice(i, i + size));
  return result;
}

/** [data] with every account of [ids] replaced. */
function renamed(data: DocumentData, ids: ReadonlyMap<string, string>): DocumentData {
  const result = { ...data };
  for (const field of ['account_id', 'to_account_id']) {
    const next = ids.get(result[field] as string);
    if (next !== undefined) result[field] = next;
  }
  return result;
}

/** The other side of transfer [data], or `undefined` for another kind. */
function otherSide(move: AccountMove, data: DocumentData): string | undefined {
  if (data.kind !== 'transfer') return undefined;
  return (data.account_id === move.accountId ? data.to_account_id : data.account_id) as string;
}

/** Whether transaction [data] leaves the shared book. */
function leavesSharedBook(move: AccountMove, data: DocumentData): boolean {
  const other = otherSide(move, data);
  return other === undefined || other === `pf:${move.zone.id}`;
}

/** The real fund behind the caller's alias, by the side of the transfer. */
function ownFund(move: AccountMove, side: DocumentSnapshot | undefined, zone: DocumentSnapshot): string {
  return ((side?.get('fund_id') as unknown) ??
    (zone.get('default_receiving_fund_id') as unknown) ??
    move.fundId) as string;
}

/** Moves the edit history and photos of [docs], before the transactions. */
async function movePageCompanions(
  move: AccountMove,
  docs: readonly QueryDocumentSnapshot[],
  zone: DocumentSnapshot,
): Promise<void> {
  const { db, household, accountId, fundId, uid, files } = move;
  const alias = `pf:${move.zone.id}`;
  const byId = new Map(docs.map((doc) => [doc.id, doc.data()]));
  const ids = [...byId.keys()];
  const [history, photos] = await Promise.all([
    household.collection('history').where('transaction_id', 'in', ids).get(),
    household.collection('attachments').where('transaction_id', 'in', ids).get(),
  ]);
  const leaving = ids.filter((id) => leavesSharedBook(move, byId.get(id)!));
  const own = leaving.filter((id) => byId.get(id)!.kind === 'transfer');
  const sides = new Map(
    own.length === 0
      ? []
      : (await db.getAll(...own.map((id) => move.zone.collection('transfer_sides').doc(id)))).map((doc) => [doc.id, doc]),
  );
  // An entry moves with two writes, so half a batch at a time.
  await Promise.all(
    chunks(history.docs, BATCH_LIMIT / 2).map(async (entries) => {
      const batch = db.batch();
      for (const entry of entries) {
        const data = entry.data();
        const id = data.transaction_id as string;
        const leaves = leaving.includes(id);
        const names = new Map([[accountId, leaves ? fundId : alias]]);
        if (leaves) names.set(alias, ownFund(move, sides.get(id), zone));
        const next = {
          ...data,
          before: isPlainObject(data.before) ? renamed(data.before, names) : ((data.before as unknown) ?? null),
          after: isPlainObject(data.after) ? renamed(data.after, names) : (data.after as unknown),
          server_updated_at: FieldValue.serverTimestamp(),
        };
        if (leaves) {
          batch.set(move.zone.collection('history').doc(entry.id), next);
          batch.delete(entry.ref);
        } else {
          batch.set(entry.ref, next);
        }
      }
      await batch.commit();
    }),
  );
  await Promise.all(
    photos.docs.map(async (photo) => {
      const data = photo.data();
      if (!leaving.includes(data.transaction_id as string) || isSet(data.deleted_at)) return;
      const from = data.path as unknown;
      const id = uuidv7();
      const to = `${move.zone.path}/attachments/${id}.jpg`;
      // Members write the path: only a photo of this household moves.
      const ours = typeof from === 'string' && from.startsWith(`${household.path}/attachments/`);
      const copied = ours && data.status === 'uploaded' && (await files.copy(from, to));
      const batch = db.batch();
      if (copied) {
        batch.set(move.zone.collection('attachments').doc(id), {
          ...data,
          id,
          path: to,
          source_path: null,
          server_updated_at: FieldValue.serverTimestamp(),
        });
      }
      // A tombstone, so the caller's other devices drop their copy too.
      batch.update(photo.ref, { ...stamp('delete', uid, data.schema_version), deleted_at: Timestamp.now() });
      await batch.commit();
      if (ours) await files.remove(from);
    }),
  );
}

/** Moves one page of transactions, reading them again in a transaction. */
async function movePage(move: AccountMove, docs: readonly QueryDocumentSnapshot[], zone: DocumentSnapshot): Promise<void> {
  const { db, accountId, fundId, uid } = move;
  const alias = `pf:${move.zone.id}`;
  await movePageCompanions(move, docs, zone);
  await db.runTransaction(async (transaction) => {
    const sideRefs = docs.map((doc) => move.zone.collection('transfer_sides').doc(doc.id));
    const read = await transaction.getAll(...docs.map((doc) => doc.ref), ...sideRefs);
    for (const [i, doc] of read.slice(0, docs.length).entries()) {
      const data = doc.data();
      const side = read[docs.length + i]!;
      // Edited to another account since the query.
      if (data === undefined || (data.account_id !== accountId && data.to_account_id !== accountId)) continue;
      if (!leavesSharedBook(move, data)) {
        transaction.update(doc.ref, {
          [data.account_id === accountId ? 'account_id' : 'to_account_id']: alias,
          server_updated_at: FieldValue.serverTimestamp(),
        });
        transaction.set(side.ref, {
          id: doc.id,
          side: data.account_id === accountId ? 'source' : 'dest',
          fund_id: fundId,
          created_by: uid,
          created_at: Timestamp.now(),
          ...stamp('create', uid, data.schema_version),
        });
        continue;
      }
      const names = new Map([[accountId, fundId]]);
      let received: DocumentData = {};
      if (data.kind === 'transfer') {
        names.set(alias, ownFund(move, side, zone));
        // What the other fund receives in its own currency is on its side.
        if (side.exists && side.get('side') === 'dest' && isSet(side.get('to_amount'))) {
          received = {
            to_amount: side.get('to_amount') as unknown,
            to_currency: side.get('to_currency') as unknown,
            to_fx_to_main: side.get('to_fx_to_main') as unknown,
          };
        }
        if (side.exists) transaction.delete(side.ref);
      }
      // The content does not change, so its last edit stays as it is.
      transaction.set(move.zone.collection('transactions').doc(doc.id), {
        ...renamed(data, names),
        ...received,
        server_updated_at: FieldValue.serverTimestamp(),
      });
      const out = stamp('move_out', uid, data.schema_version);
      transaction.set(doc.ref, {
        id: doc.id,
        kind: data.kind as unknown,
        created_by: data.created_by as unknown,
        created_at: data.created_at as unknown,
        moved: true,
        deleted_at: out.edited_at as unknown,
        ...out,
      });
    }
  });
}

/** Moves the templates and recurring rules that name the account. */
async function movePlans(move: AccountMove): Promise<void> {
  const { db, household, zone, accountId, fundId, uid } = move;
  const names = new Map([[accountId, fundId]]);
  for (const name of ['templates', 'recurring_rules']) {
    for (const parent of [household, zone]) {
      for (const field of ['account_id', 'to_account_id']) {
        const found = await parent.collection(name).where(field, '==', accountId).get();
        for (const docs of chunks(found.docs, BATCH_LIMIT / 2)) {
          const batch = db.batch();
          for (const doc of docs) {
            const data = doc.data();
            // Moved already: its tombstone still names the account.
            if (data.moved === true) continue;
            const next = { ...renamed(data, names), server_updated_at: FieldValue.serverTimestamp() };
            // The same ID: a rule makes the IDs of its transactions from it.
            batch.set(zone.collection(name).doc(doc.id), next);
            if (parent === zone) continue;
            // The other members keep a tombstone without the content.
            batch.set(doc.ref, {
              ...data,
              ...(name === 'templates' ? { name: TOMBSTONE_NAME, amount: null, currency: null } : { amount: 1 }),
              account_id: accountId,
              ...(isSet(data.to_account_id) && { to_account_id: accountId }),
              moved: true,
              note: '',
              tags: [],
              deleted_at: isSet(data.deleted_at) ? (data.deleted_at as unknown) : Timestamp.now(),
              ...stamp('delete', uid, data.schema_version),
            });
          }
          await batch.commit();
        }
      }
    }
  }
}

/** Moves everything the fund has not got yet. Safe to run again. */
export async function runAccountMove(
  db: Firestore,
  job: DocumentReference,
  files: PhotoFiles = storageFiles,
): Promise<void> {
  const state = await job.get();
  if (state.get('status') !== 'running') return;
  const household = db.collection(HOUSEHOLDS_COLLECTION).doc(state.get('household_id') as string);
  const membershipId = state.get('membership_id') as string;
  const membership = await household.collection(MEMBERSHIPS_COLLECTION).doc(membershipId).get();
  if (membership.get('status') !== 'active') {
    // The member left, and their zone with them (AD-3): never write there.
    await job.update({ status: 'abandoned', updated_at: FieldValue.serverTimestamp() });
    return;
  }
  const move: AccountMove = {
    db,
    household,
    zone: household.collection(PRIVATE_COLLECTION).doc(membershipId),
    accountId: state.get('account_id') as string,
    fundId: state.get('fund_id') as string,
    uid: state.get('uid') as string,
    files,
  };
  const zone = await move.zone.get();
  for (const field of ['account_id', 'to_account_id']) {
    for (;;) {
      const found = await household
        .collection('transactions')
        .where(field, '==', move.accountId)
        .limit(PAGE * PARALLEL_PAGES)
        .get();
      if (found.empty) break;
      await Promise.all(chunks(found.docs, PAGE).map((docs) => movePage(move, docs, zone)));
    }
  }
  await movePlans(move);
  await job.update({ status: 'done', updated_at: FieldValue.serverTimestamp() });
}

/** Continues the moves that were cut short; returns how many. */
export async function resumeAccountMoves(db: Firestore, now: Date = new Date()): Promise<number> {
  const running = await db
    .collection(JOBS_COLLECTION)
    .where('kind', '==', MOVE_ACCOUNT_JOB_KIND)
    .where('status', '==', 'running')
    .get();
  const stale = running.docs.filter(
    (job) => (job.get('created_at') as Timestamp).toMillis() < now.getTime() - RESUME_AFTER_MS,
  );
  for (const job of stale) await runAccountMove(db, job.ref);
  return stale.length;
}

/** Turns a shared account into a private fund of the owner. */
export const moveAccountToPrivate = defineCommand<MoveAccountRequest, { fund_id: string }>({
  name: 'moveAccountToPrivate',
  parse: parseMoveAccountRequest,
  timeoutSeconds: MOVE_ACCOUNT_TIMEOUT_SECONDS,
  async handler({ data, db, uid, writes, setHouseholdId }) {
    const { householdId, accountId } = data;
    setHouseholdId(householdId);
    const check = { db, writes, uid, householdId };
    const caller = await requireHouseholdPermission({ ...check, permission: 'manage_accounts_and_categories' });
    await requireHouseholdPermission({ ...check, permission: 'manage_own_private_funds' });
    const { membershipId } = caller;
    const household = db.collection(HOUSEHOLDS_COLLECTION).doc(householdId);
    const zone = household.collection(PRIVATE_COLLECTION).doc(membershipId);
    const accounts = household.collection('accounts');
    const jobDoc = await writes.get(jobRef(db, householdId, accountId));
    if (jobDoc.exists) {
      if (jobDoc.get('membership_id') !== membershipId) throw new HttpsError('not-found', 'Account not found.');
      return { fund_id: jobDoc.get('fund_id') as string };
    }

    const account = await writes.get(accounts.doc(accountId));
    const stored = account.data();
    if (stored === undefined) throw new HttpsError('not-found', 'Account not found.');
    const [cards, payers, groups, funds, zoneDoc] = await Promise.all([
      writes.query(accounts.where('linked_account_id', '==', accountId)),
      writes.query(accounts.where('paying_account_id', '==', accountId)),
      writes.query(household.collection('account_groups').where('default_for_type', '==', 'fund')),
      writes.query(zone.collection('accounts')),
      writes.get(zone),
    ]);
    if (
      isSet(stored.deleted_at) ||
      isGold(stored.currency) ||
      !MOVABLE_TYPES.includes(stored.type as string) ||
      stored.transfer_as_expense === true ||
      [...cards.docs, ...payers.docs].some((card) => !isSet(card.get('purged_at')))
    ) {
      throw new HttpsError('failed-precondition', 'The account cannot become a private fund.');
    }

    const fundId = uuidv7();
    const now = Timestamp.now();
    const group = groups.docs.find((doc) => !isSet(doc.get('deleted_at')));
    writes.create(zone.collection('accounts').doc(fundId), {
      ...stored,
      id: fundId,
      type: 'fund',
      group_id: stored.type === 'fund' ? ((stored.group_id as unknown) ?? null) : (group?.id ?? null),
      linked_account_id: null,
      paying_account_id: null,
      statement_day: null,
      due_day: null,
      transfer_as_expense: false,
      created_by: uid,
      created_at: now,
      deleted_at: null,
      ...stamp('create', uid, stored.schema_version),
    });
    writes.set(account.ref, {
      id: accountId,
      name: TOMBSTONE_NAME,
      type: 'fund',
      initial_balance: 0,
      currency: stored.currency as unknown,
      include_in_total: false,
      hidden: true,
      sort_order: 0,
      created_by: stored.created_by as unknown,
      created_at: stored.created_at as unknown,
      deleted_at: now,
      purged_at: now,
      ...stamp('delete', uid, stored.schema_version),
    });

    // Exactly one valid default receiving fund while there is a private
    // fund that can be it (Story 6.1).
    const receiving = funds.docs.some(
      (fund) =>
        fund.id === zoneDoc.get('default_receiving_fund_id') &&
        !isSet(fund.get('deleted_at')) &&
        fund.get('hidden') !== true &&
        !isGold(fund.get('currency')),
    );
    if (!receiving && stored.hidden !== true) {
      if (zoneDoc.exists) {
        writes.update(zone, { default_receiving_fund_id: fundId, ...stamp('update', uid, stored.schema_version) });
      } else {
        writes.set(zone, {
          id: membershipId,
          default_receiving_fund_id: fundId,
          created_by: uid,
          created_at: now,
          deleted_at: null,
          ...stamp('create', uid, stored.schema_version),
        });
      }
      writes.update(household.collection('members').doc(uid), {
        accepts_private_transfers: true,
        private_receiving_currency: stored.currency as unknown,
      });
    }
    writes.create(jobRef(db, householdId, accountId), {
      kind: MOVE_ACCOUNT_JOB_KIND,
      status: 'running',
      household_id: householdId,
      membership_id: membershipId,
      account_id: accountId,
      fund_id: fundId,
      uid,
      created_at: now,
    });
    return { fund_id: fundId };
  },
  async afterCommit({ db, data }) {
    await runAccountMove(db, jobRef(db, data.householdId, data.accountId));
  },
});
