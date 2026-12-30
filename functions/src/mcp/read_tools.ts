// The read side of the MCP tools (Story 14.2, FR-59, AD-26): accounts,
// categories and transactions of the shared book and of the caller's own
// private zone, read with the Admin SDK. Another member's private zone is
// never read: a `pf:` alias of theirs becomes a label (AD-4). No balances
// or totals (AD-11); money is an integer in the minor unit plus an ISO 4217
// code (AD-10); dates are `occurred_on` (AD-9).
import {
  FieldPath,
  type DocumentData,
  type DocumentReference,
  type Firestore,
  type QueryDocumentSnapshot,
  type Timestamp,
} from 'firebase-admin/firestore';

import type { McpContext } from './auth.ts';

/** Most rows one `list_transactions` page returns. */
export const MAX_PAGE_ROWS = 500;

/** Longest `from`..`to` range of `list_transactions`, in days (both ends included). */
export const MAX_RANGE_DAYS = 366;

/**
 * Most rounds of reads one call makes while a filter, deleted rows or
 * adjustments leave a page short. When it is reached, the page so far is
 * returned with a cursor to go on from.
 */
const MAX_SCAN_ROUNDS = 5;

/** The prefix of a private fund alias in a stored account value (AD-4). */
const PRIVATE_FUND_PREFIX = 'pf:';

const DAY_MS = 86_400_000;

/** Thrown for a bad argument; the tool turns it into an error result. */
export class McpToolInputError extends Error {}

function householdRef(db: Firestore, ctx: McpContext): DocumentReference {
  return db.collection('households').doc(ctx.hid);
}

function privateZoneRef(db: Firestore, ctx: McpContext): DocumentReference {
  return householdRef(db, ctx).collection('private').doc(ctx.membershipId);
}

function isLive(data: DocumentData): boolean {
  return data.deleted_at === undefined || data.deleted_at === null;
}

/** The format of a gold code, `XAU-<CHI|LUONG|GRAM>-<uuid v7>` (AD-31); the same as the Rules. */
export const GOLD_CODE = /^XAU-(CHI|LUONG|GRAM)-[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;

/** The name and unit of a gold type, for a gold `currency`. */
export interface GoldLabel {
  readonly label: string;
  readonly unit: string;
}

/**
 * The gold types the caller can see by code: the Household ones, then the
 * caller's own private ones (never another member's, AD-31). A Household
 * type wins on a clash.
 */
export async function goldLabels(db: Firestore, ctx: McpContext): Promise<Map<string, GoldLabel>> {
  const read = async (ref: DocumentReference): Promise<[string, GoldLabel][]> => {
    const snapshot = await ref.collection('currencies').get();
    const found: [string, GoldLabel][] = [];
    for (const doc of snapshot.docs) {
      const data = doc.data();
      if (!GOLD_CODE.test(doc.id) || data.kind !== 'gold') continue;
      found.push([doc.id, { label: String(data.label ?? ''), unit: String(data.unit ?? '') }]);
    }
    return found;
  };
  const [shared, own] = await Promise.all([read(householdRef(db, ctx)), read(privateZoneRef(db, ctx))]);
  return new Map([...own, ...shared]);
}

/** `currency_label` and `unit` of [currency]: only a gold code has them. */
function goldInfo(
  currency: string | null,
  labels: Map<string, GoldLabel>,
): { currency_label: string | null; unit: string | null } {
  const gold = currency === null ? undefined : labels.get(currency);
  return { currency_label: gold?.label ?? null, unit: gold?.unit ?? null };
}

/** One money account or fund. */
export interface McpAccount {
  readonly id: string;
  readonly name: string;
  readonly type: string;
  readonly currency: string;
  /** The name of the gold type when `currency` is a gold code, else `null`. */
  readonly currency_label: string | null;
  /** The unit of the gold type (`chi`, `luong` or `gram`), else `null`. */
  readonly unit: string | null;
  readonly hidden: boolean;
  /** `shared`: the shared book; `private`: the caller's own private fund. */
  readonly scope: 'shared' | 'private';
}

/** The caller's accounts: the shared book's and their own private funds. */
export async function listAccounts(db: Firestore, ctx: McpContext): Promise<McpAccount[]> {
  const gold = await goldLabels(db, ctx);
  const read = async (ref: DocumentReference, scope: McpAccount['scope']): Promise<McpAccount[]> => {
    const snapshot = await ref.collection('accounts').get();
    return snapshot.docs
      .map((doc) => ({ id: doc.id, data: doc.data() }))
      .filter(({ data }) => isLive(data))
      .map(({ id, data }) => ({
        id,
        name: String(data.name ?? ''),
        type: String(data.type ?? ''),
        currency: String(data.currency ?? ''),
        ...goldInfo(String(data.currency ?? ''), gold),
        hidden: data.hidden === true,
        scope,
      }));
  };
  const [shared, own] = await Promise.all([
    read(householdRef(db, ctx), 'shared'),
    read(privateZoneRef(db, ctx), 'private'),
  ]);
  return [...shared, ...own];
}

/** One category; `parent_id` is `null` for a top-level one. */
export interface McpCategory {
  readonly id: string;
  readonly name: string;
  readonly kind: string;
  readonly parent_id: string | null;
}

/** The household's categories that are not hidden or deleted, both levels. */
export async function listCategories(db: Firestore, ctx: McpContext): Promise<McpCategory[]> {
  const snapshot = await householdRef(db, ctx).collection('categories').get();
  return snapshot.docs
    .map((doc) => ({ id: doc.id, data: doc.data() }))
    .filter(({ data }) => isLive(data) && data.hidden !== true)
    .map(({ id, data }) => ({
      id,
      name: String(data.name ?? ''),
      kind: String(data.kind ?? ''),
      parent_id: typeof data.parent_id === 'string' ? data.parent_id : null,
    }));
}

/** What `list_transactions` may filter on. */
export interface TransactionFilter {
  readonly kind?: string | undefined;
  readonly account_id?: string | undefined;
  readonly category_id?: string | undefined;
}

/** The arguments of `list_transactions`. */
export interface ListTransactionsArgs {
  readonly from: string;
  readonly to: string;
  readonly cursor?: string | undefined;
  readonly filter?: TransactionFilter | undefined;
}

/** One transaction as the tool returns it. */
export interface McpTransaction {
  readonly id: string;
  readonly zone: 'shared' | 'private';
  readonly kind: string;
  readonly amount: number;
  readonly currency: string;
  /** The name of the gold type when `currency` is a gold code, else `null`. */
  readonly currency_label: string | null;
  /** The unit of the gold type (`chi`, `luong` or `gram`), else `null`. */
  readonly unit: string | null;
  readonly occurred_on: string;
  readonly occurred_at: string | null;
  readonly account_id: string | null;
  readonly account_label: string | null;
  readonly to_account_id: string | null;
  readonly to_account_label: string | null;
  readonly to_amount: number | null;
  readonly to_currency: string | null;
  readonly to_currency_label: string | null;
  readonly to_unit: string | null;
  readonly category_id: string | null;
  readonly note: string;
  readonly tags: string[];
  readonly origin: string;
}

/** A page of transactions. */
export interface McpTransactionPage {
  readonly transactions: McpTransaction[];
  /** Pass it back as `cursor` for the next page; `null` on the last page. */
  readonly next_cursor: string | null;
}

const DATE = /^\d{4}-\d{2}-\d{2}$/;

export function dayNumber(value: string, name: string): number {
  const time = DATE.test(value) ? Date.parse(`${value}T00:00:00Z`) : Number.NaN;
  if (Number.isNaN(time) || new Date(time).toISOString().slice(0, 10) !== value) {
    throw new McpToolInputError(`${name} must be a date as YYYY-MM-DD.`);
  }
  return Math.floor(time / DAY_MS);
}

/** Checks the range of [args]; throws [McpToolInputError] when it is not valid. */
export function checkRange(args: Pick<ListTransactionsArgs, 'from' | 'to'>): void {
  const from = dayNumber(args.from, 'from');
  const to = dayNumber(args.to, 'to');
  if (to < from) throw new McpToolInputError('to must not be before from.');
  if (to - from + 1 > MAX_RANGE_DAYS) {
    throw new McpToolInputError(`The range is at most ${MAX_RANGE_DAYS} days.`);
  }
}

interface Key {
  readonly occurredOn: string;
  readonly id: string;
}

function compareKeys(a: Key, b: Key): number {
  if (a.occurredOn !== b.occurredOn) return a.occurredOn < b.occurredOn ? -1 : 1;
  if (a.id === b.id) return 0;
  return a.id < b.id ? -1 : 1;
}

function encodeCursor(key: Key): string {
  return Buffer.from(`${key.occurredOn}|${key.id}`).toString('base64url');
}

function decodeCursor(cursor: string): Key {
  const [occurredOn, id, ...rest] = Buffer.from(cursor, 'base64url').toString().split('|');
  if (occurredOn === undefined || id === undefined || rest.length > 0 || !DATE.test(occurredOn) || id === '') {
    throw new McpToolInputError('The cursor is not valid.');
  }
  return { occurredOn, id };
}

interface Row extends Key {
  readonly zone: 'shared' | 'private';
  readonly data: DocumentData;
}

/** One zone's rows of the range after [after], in order, at most [limit]. */
async function readZone(
  ref: DocumentReference,
  args: ListTransactionsArgs,
  after: Key | null,
  limit: number,
): Promise<QueryDocumentSnapshot[]> {
  let query = ref
    .collection('transactions')
    .where('occurred_on', '>=', args.from)
    .where('occurred_on', '<=', args.to)
    .orderBy('occurred_on')
    .orderBy(FieldPath.documentId());
  if (after !== null) query = query.startAfter(after.occurredOn, after.id);
  return (await query.limit(limit).get()).docs;
}

function matchesFilter(data: DocumentData, filter: TransactionFilter | undefined): boolean {
  if (filter === undefined) return true;
  if (filter.kind !== undefined && data.kind !== filter.kind) return false;
  if (filter.category_id !== undefined && data.category_id !== filter.category_id) return false;
  if (
    filter.account_id !== undefined &&
    data.account_id !== filter.account_id &&
    data.to_account_id !== filter.account_id
  ) {
    return false;
  }
  return true;
}

/** Labels the `pf:` aliases; a lookup is made once per membership. */
class AliasLabels {
  readonly #db: Firestore;
  readonly #ctx: McpContext;
  readonly #names = new Map<string, string>();

  constructor(db: Firestore, ctx: McpContext) {
    this.#db = db;
    this.#ctx = ctx;
  }

  async labelOf(accountId: unknown): Promise<string | null> {
    if (typeof accountId !== 'string' || !accountId.startsWith(PRIVATE_FUND_PREFIX)) return null;
    const membershipId = accountId.slice(PRIVATE_FUND_PREFIX.length);
    let name = this.#names.get(membershipId);
    if (name === undefined) {
      if (membershipId === this.#ctx.membershipId) {
        name = this.#ctx.displayName;
      } else {
        const found = await householdRef(this.#db, this.#ctx)
          .collection('members')
          .where('membership_id', '==', membershipId)
          .limit(1)
          .get();
        const displayName: unknown = found.docs[0]?.get('display_name');
        name = typeof displayName === 'string' ? displayName : '';
      }
      this.#names.set(membershipId, name);
    }
    return name === '' ? 'Tài khoản riêng của một Thành viên' : `Tài khoản riêng của ${name}`;
  }
}

function isoOf(value: unknown): string | null {
  const timestamp = value as Timestamp | undefined;
  return typeof timestamp?.toDate === 'function' ? timestamp.toDate().toISOString() : null;
}

function numberOrNull(value: unknown): number | null {
  return typeof value === 'number' ? value : null;
}

function stringOrNull(value: unknown): string | null {
  return typeof value === 'string' ? value : null;
}

/**
 * One page of the caller's transactions in the range, by `occurred_on` then
 * ID, from the shared book and the caller's private zone. Deleted rows and
 * balance adjustments are left out.
 */
export async function listTransactions(
  db: Firestore,
  ctx: McpContext,
  args: ListTransactionsArgs,
): Promise<McpTransactionPage> {
  checkRange(args);
  let cursor: Key | null = args.cursor === undefined || args.cursor === '' ? null : decodeCursor(args.cursor);
  const zones: { zone: Row['zone']; ref: DocumentReference }[] = [
    { zone: 'shared', ref: householdRef(db, ctx) },
    { zone: 'private', ref: privateZoneRef(db, ctx) },
  ];
  const matched: Row[] = [];
  let more = false;
  let scanEnd: Key | null = null;

  for (let round = 1; ; round++) {
    const batches = await Promise.all(zones.map(({ ref }) => readZone(ref, args, cursor, MAX_PAGE_ROWS + 1)));
    // A zone whose batch is full may have more rows after its last one, so
    // rows past the earliest such point wait for the next round.
    let bound: Key | null = null;
    for (const docs of batches) {
      const last = docs[docs.length - 1];
      if (docs.length === MAX_PAGE_ROWS + 1 && last !== undefined) {
        const key = { occurredOn: String(last.get('occurred_on')), id: last.id };
        if (bound === null || compareKeys(key, bound) < 0) bound = key;
      }
    }
    const limit: Key | null = bound;
    const rows: Row[] = batches
      .flatMap((docs, index) =>
        docs.map((doc) => ({
          occurredOn: String(doc.get('occurred_on')),
          id: doc.id,
          zone: zones[index]!.zone,
          data: doc.data(),
        })),
      )
      .sort(compareKeys)
      .filter((row) => limit === null || compareKeys(row, limit) <= 0);

    for (const row of rows) {
      if (!isLive(row.data) || row.data.origin === 'adjustment' || !matchesFilter(row.data, args.filter)) continue;
      matched.push(row);
      if (matched.length > MAX_PAGE_ROWS) {
        more = true;
        break;
      }
    }
    if (more || limit === null) break;
    cursor = limit;
    if (round >= MAX_SCAN_ROUNDS) {
      scanEnd = limit;
      break;
    }
  }

  const page = matched.slice(0, MAX_PAGE_ROWS);
  const last = page[page.length - 1];
  const labels = new AliasLabels(db, ctx);
  const gold = await goldLabels(db, ctx);
  const transactions: McpTransaction[] = [];
  for (const row of page) {
    const data = row.data;
    transactions.push({
      id: row.id,
      zone: row.zone,
      kind: String(data.kind ?? ''),
      amount: numberOrNull(data.amount) ?? 0,
      currency: String(data.currency ?? ''),
      ...goldInfo(String(data.currency ?? ''), gold),
      occurred_on: row.occurredOn,
      occurred_at: isoOf(data.occurred_at),
      account_id: stringOrNull(data.account_id),
      account_label: await labels.labelOf(data.account_id),
      to_account_id: stringOrNull(data.to_account_id),
      to_account_label: await labels.labelOf(data.to_account_id),
      to_amount: numberOrNull(data.to_amount),
      to_currency: stringOrNull(data.to_currency),
      to_currency_label: goldInfo(stringOrNull(data.to_currency), gold).currency_label,
      to_unit: goldInfo(stringOrNull(data.to_currency), gold).unit,
      category_id: stringOrNull(data.category_id),
      note: typeof data.note === 'string' ? data.note : '',
      tags: Array.isArray(data.tags) ? data.tags.filter((tag): tag is string => typeof tag === 'string') : [],
      origin: String(data.origin ?? 'normal'),
    });
  }
  const next = more && last !== undefined ? last : scanEnd;
  return { transactions, next_cursor: next === null ? null : encodeCursor(next) };
}
