// The write side of the MCP tools (Story 14.3, FR-60, AD-26): an AI proposes a
// new transaction, an edit or a delete. The server only checks the proposal
// and stores it at `private/{membership_id}/proposals/{id}` as `pending`; it
// never writes `transactions`. The member confirms in the app, which writes
// through `LedgerWriter` (Story 14.4).
import { Timestamp, type DocumentData, type DocumentReference, type Firestore } from 'firebase-admin/firestore';
import { v7 as uuidv7 } from 'uuid';

import { AUDIT_LOG_COLLECTION, auditLogDocument } from '../command/audit_log.ts';
import { hasPermission } from '../command/household_access.ts';
import { runeLength } from '../commands/request_checks.ts';
import type { McpContext } from './auth.ts';
import { dayNumber, GOLD_CODE, McpToolInputError } from './read_tools.ts';

/** How long a proposal waits for the member. */
export const PROPOSAL_LIFETIME_DAYS = 7;

const DAY_MS = 86_400_000;

/** Longest note a transaction may have (firestore.rules). */
const MAX_NOTE_LENGTH = 1000;

const PRIVATE_FUND_PREFIX = 'pf:';

const KINDS = ['income', 'expense', 'transfer'] as const;

type Kind = (typeof KINDS)[number];

/**
 * Inputs the first version does not support. The tool schemas list them so
 * the SDK does not drop them silently; a value in any of them is refused.
 */
export const UNSUPPORTED_FIELDS = [
  'fee',
  'installment',
  'recurring',
  'splits',
  'photos',
  'attachments',
  'balance_adjustment',
] as const;

/** The fields of a transaction an AI may set. */
interface Fields {
  readonly kind: Kind;
  readonly amount: number;
  readonly account_id: string;
  readonly to_account_id: string | null;
  readonly category_id: string | null;
  readonly occurred_on: string;
  readonly occurred_time: string | null;
  readonly note: string;
}

/** Arguments of `propose_transaction`. */
export interface ProposeTransactionArgs {
  readonly kind: string;
  readonly amount: number;
  readonly account_id: string;
  readonly to_account_id?: string | undefined;
  readonly category_id?: string | undefined;
  readonly occurred_on: string;
  readonly time?: string | undefined;
  readonly note?: string | undefined;
}

/** What `propose_edit` may change; a field left out stays as it is. */
export interface EditChanges {
  readonly amount?: number | undefined;
  readonly account_id?: string | undefined;
  readonly to_account_id?: string | undefined;
  /** `null` takes the category off. */
  readonly category_id?: string | null | undefined;
  readonly occurred_on?: string | undefined;
  readonly time?: string | null | undefined;
  readonly note?: string | undefined;
}

/** What a propose tool answers. */
export interface ProposalReceipt {
  readonly proposal_id: string;
  readonly status: 'pending';
  readonly expires_at: string;
  readonly message: string;
}

function householdRef(db: Firestore, ctx: McpContext): DocumentReference {
  return db.collection('households').doc(ctx.hid);
}

function zoneRef(db: Firestore, ctx: McpContext): DocumentReference {
  return householdRef(db, ctx).collection('private').doc(ctx.membershipId);
}

function isLive(data: DocumentData): boolean {
  return data.deleted_at === undefined || data.deleted_at === null;
}

/** Refuses a value in an input the first version does not support. */
export function rejectUnsupported(args: object): void {
  const given = args as Record<string, unknown>;
  for (const name of UNSUPPORTED_FIELDS) {
    if (given[name] !== undefined && given[name] !== null) {
      throw new McpToolInputError(
        `"${name}" is not supported in this version: proposals cannot carry transfer fees, installments, ` +
          'recurring rules, splits, photos or balance adjustments.',
      );
    }
  }
}

/** The role must be able to record, as the app checks it (FR-5). */
export function requireRecorder(ctx: McpContext): void {
  if (!hasPermission(ctx.access, 'record_transactions')) {
    throw new McpToolInputError('Your role in this household cannot record transactions.');
  }
}

interface AccountInfo {
  readonly currency: string;
  readonly zone: 'shared' | 'private';
}

/** A proposal never carries gold (Story 16.1): the app records gold itself. */
function rejectGold(currency: string, label: string): void {
  if (GOLD_CODE.test(currency)) {
    throw new McpToolInputError(
      `${label} is a gold account or in gold: proposals cannot carry gold yet. Record gold transactions in the app.`,
    );
  }
}

/** A shared account, or the caller's own private fund, that can take a new transaction. */
async function usableAccount(db: Firestore, ctx: McpContext, id: string, label: string): Promise<AccountInfo> {
  if (id === '' || id.includes('/') || id.startsWith(PRIVATE_FUND_PREFIX)) {
    throw new McpToolInputError(`${label} must be an account ID from list_accounts.`);
  }
  const shared = await householdRef(db, ctx).collection('accounts').doc(id).get();
  const found = shared.exists ? shared : await zoneRef(db, ctx).collection('accounts').doc(id).get();
  const data = found.data();
  if (data === undefined || !isLive(data)) {
    throw new McpToolInputError(`${label} is not one of your accounts (see list_accounts).`);
  }
  if (data.hidden === true) throw new McpToolInputError(`${label} is hidden and takes no new transactions.`);
  const currency = String(data.currency ?? '');
  rejectGold(currency, label);
  return { currency, zone: shared.exists ? 'shared' : 'private' };
}

async function checkCategory(db: Firestore, ctx: McpContext, id: string, kind: Kind): Promise<void> {
  if (id === '' || id.includes('/')) throw new McpToolInputError('category_id must be an ID from list_categories.');
  const data = (await householdRef(db, ctx).collection('categories').doc(id).get()).data();
  if (data === undefined || !isLive(data) || data.hidden === true) {
    throw new McpToolInputError('category_id is not a category you can use (see list_categories).');
  }
  if (data.kind !== kind) {
    throw new McpToolInputError(`category_id is a ${String(data.kind)} category; this transaction is ${kind}.`);
  }
}

function checkAmount(amount: number, kind: Kind): void {
  if (!Number.isSafeInteger(amount) || amount === 0) {
    throw new McpToolInputError('amount must be a non-zero integer in the currency minor unit.');
  }
  if (kind === 'transfer' && amount < 0) throw new McpToolInputError('A transfer amount must be above zero.');
}

const TIME = /^([01]\d|2[0-3]):[0-5]\d$/;

function checkDateTimeAndNote(fields: Fields): void {
  dayNumber(fields.occurred_on, 'occurred_on');
  if (fields.occurred_time !== null && !TIME.test(fields.occurred_time)) {
    throw new McpToolInputError('time must be HH:MM, 24 hours.');
  }
  if (runeLength(fields.note) > MAX_NOTE_LENGTH) {
    throw new McpToolInputError(`note is at most ${MAX_NOTE_LENGTH} characters.`);
  }
}

/** Which account fields were set by the AI and so need checking. */
interface Check {
  readonly from: boolean;
  readonly to: boolean;
  readonly category: boolean;
  readonly amount: boolean;
  /** The zone the transaction is in, when an account must stay in it. */
  readonly zone?: 'shared' | 'private';
  /** The currency of the transaction when `from` is not checked. */
  readonly storedCurrency: string | null;
}

/**
 * Checks [fields] as the app would let them be saved and returns the
 * currency of the transaction (the currency of its account).
 */
async function checkFields(db: Firestore, ctx: McpContext, fields: Fields, check: Check): Promise<string> {
  if (check.amount) checkAmount(fields.amount, fields.kind);
  checkDateTimeAndNote(fields);
  let currency = check.storedCurrency ?? '';
  rejectGold(currency, 'The transaction');
  if (check.from) {
    const from = await usableAccount(db, ctx, fields.account_id, 'account_id');
    if (check.zone !== undefined && from.zone !== check.zone) {
      throw new McpToolInputError(
        'account_id must stay in the same place (shared book or your private fund); moving a transaction between them is not supported yet.',
      );
    }
    currency = from.currency;
  }
  if (fields.kind === 'transfer') {
    if (fields.category_id !== null) throw new McpToolInputError('A transfer has no category.');
    if (fields.to_account_id === null) throw new McpToolInputError('A transfer needs to_account_id.');
    if (fields.to_account_id === fields.account_id) {
      throw new McpToolInputError('A transfer needs two different accounts.');
    }
    if (check.to) {
      const to = await usableAccount(db, ctx, fields.to_account_id, 'to_account_id');
      if (to.currency !== currency) {
        throw new McpToolInputError('Transfers between accounts of different currencies are not supported yet.');
      }
    }
  } else {
    if (fields.to_account_id !== null) throw new McpToolInputError('Only a transfer has to_account_id.');
    if (check.category && fields.category_id !== null) await checkCategory(db, ctx, fields.category_id, fields.kind);
  }
  return currency;
}

/** Refuses a new proposal when the member already has the most that may wait. */
export async function requireRoomForProposal(db: Firestore, ctx: McpContext): Promise<void> {
  const pending = await zoneRef(db, ctx).collection('proposals').where('status', '==', 'pending').count().get();
  if (pending.data().count >= ctx.maxPendingProposals) {
    throw new McpToolInputError(
      `There are already ${ctx.maxPendingProposals} proposals waiting. Ask the member to confirm or dismiss some in the app.`,
    );
  }
}

/** Writes the proposal and its audit row in one batch. */
export async function storeProposal(
  db: Firestore,
  ctx: McpContext,
  tool: string,
  proposal: {
    readonly action: 'create' | 'edit' | 'delete' | 'meal_plan';
    readonly target_id: string | null;
    readonly target_zone: 'shared' | 'private' | null;
    readonly base_edited_at: Timestamp | null;
    readonly payload: Record<string, unknown>;
  },
): Promise<ProposalReceipt> {
  const id = uuidv7();
  const now = Timestamp.now();
  const expires = Timestamp.fromMillis(now.toMillis() + PROPOSAL_LIFETIME_DAYS * DAY_MS);
  const batch = db.batch();
  batch.create(zoneRef(db, ctx).collection('proposals').doc(id), {
    id,
    ...proposal,
    client_name: ctx.clientName,
    token_id: ctx.tokenId,
    created_at: now,
    expires_at: expires,
    status: 'pending',
    resolved_at: null,
  });
  batch.create(
    db.collection(AUDIT_LOG_COLLECTION).doc(uuidv7()),
    auditLogDocument({
      command: tool,
      uid: ctx.uid,
      householdId: ctx.hid,
      targetIds: [id, ctx.tokenId],
      result: 'succeeded',
    }),
  );
  await batch.commit();
  return {
    proposal_id: id,
    status: 'pending',
    expires_at: expires.toDate().toISOString(),
    message: 'Proposal saved. It waits for the member to confirm it in the OurMoney app (chờ xác nhận trong app).',
  };
}

function kindOf(value: string): Kind {
  if (!(KINDS as readonly string[]).includes(value)) {
    throw new McpToolInputError('kind must be income, expense or transfer; other kinds are not supported yet.');
  }
  return value as Kind;
}

/** `propose_transaction`: a new income, expense or transfer. */
export async function proposeTransaction(
  db: Firestore,
  ctx: McpContext,
  args: ProposeTransactionArgs,
): Promise<ProposalReceipt> {
  rejectUnsupported(args);
  requireRecorder(ctx);
  const fields: Fields = {
    kind: kindOf(args.kind),
    amount: args.amount,
    account_id: args.account_id,
    to_account_id: args.to_account_id ?? null,
    category_id: args.category_id ?? null,
    occurred_on: args.occurred_on,
    occurred_time: args.time ?? null,
    note: args.note ?? '',
  };
  const currency = await checkFields(db, ctx, fields, { from: true, to: true, category: true, amount: true, storedCurrency: null });
  await requireRoomForProposal(db, ctx);
  return storeProposal(db, ctx, 'propose_transaction', {
    action: 'create',
    target_id: null,
    target_zone: null,
    base_edited_at: null,
    payload: { ...fields, currency },
  });
}

interface Target {
  readonly zone: 'shared' | 'private';
  readonly data: DocumentData;
}

function isFundAlias(value: unknown): value is string {
  return typeof value === 'string' && value.startsWith(PRIVATE_FUND_PREFIX);
}

function othersFund(value: unknown, mine: string): boolean {
  return isFundAlias(value) && value !== mine;
}

/**
 * Whether the caller may change a shared transaction that has a private
 * fund side, as `creatorOrFundHolder` in firestore.rules says: its creator,
 * or the holder of one side when the other is not another member's fund.
 */
function mayChangeFundTransfer(ctx: McpContext, data: DocumentData): boolean {
  if (data.created_by === ctx.uid) return true;
  const mine = `${PRIVATE_FUND_PREFIX}${ctx.membershipId}`;
  const { account_id: from, to_account_id: to } = data;
  return (from === mine && !othersFund(to, mine)) || (to === mine && !othersFund(from, mine));
}

/** The transaction [targetId] the caller may change, in the shared book or their zone. */
async function loadTarget(db: Firestore, ctx: McpContext, targetId: string): Promise<Target> {
  requireRecorder(ctx);
  if (targetId === '' || targetId.includes('/')) throw new McpToolInputError('target_id must be a transaction ID.');
  const shared = await householdRef(db, ctx).collection('transactions').doc(targetId).get();
  const found = shared.exists ? shared : await zoneRef(db, ctx).collection('transactions').doc(targetId).get();
  const data = found.data();
  if (data === undefined || !isLive(data) || data.moved === true) {
    throw new McpToolInputError('There is no such transaction (it may be deleted).');
  }
  const zone = shared.exists ? 'shared' : 'private';
  if (data.origin === 'adjustment' || data.origin === 'fee') {
    throw new McpToolInputError('Balance adjustments and transfer fees cannot be changed by an AI in this version.');
  }
  if (zone === 'shared' && (isFundAlias(data.account_id) || isFundAlias(data.to_account_id))) {
    if (!mayChangeFundTransfer(ctx, data)) {
      throw new McpToolInputError('You are not allowed to change this transaction.');
    }
  }
  return { zone, data };
}

function editedAtOf(data: DocumentData): Timestamp | null {
  const value = data.edited_at as Timestamp | undefined;
  return typeof value?.toMillis === 'function' ? value : null;
}

function stringOrNull(value: unknown): string | null {
  return typeof value === 'string' ? value : null;
}

/** `propose_edit`: changes to a transaction the caller may edit in the app. */
export async function proposeEdit(
  db: Firestore,
  ctx: McpContext,
  targetId: string,
  changes: EditChanges,
): Promise<ProposalReceipt> {
  rejectUnsupported(changes);
  const target = await loadTarget(db, ctx, targetId);
  const stored = target.data;
  const kind = kindOf(String(stored.kind ?? ''));
  const storedCurrency = String(stored.currency ?? '');
  if (typeof stored.to_currency === 'string' && stored.to_currency !== storedCurrency) {
    throw new McpToolInputError('A transfer between currencies cannot be changed by an AI in this version.');
  }
  const given = (Object.keys(changes) as (keyof EditChanges)[]).filter((key) => changes[key] !== undefined);
  if (given.length === 0) throw new McpToolInputError('changes must set at least one field.');
  const fromChanged = changes.account_id !== undefined;
  const toChanged = changes.to_account_id !== undefined;
  if ((fromChanged || toChanged) && (isFundAlias(stored.account_id) || isFundAlias(stored.to_account_id))) {
    throw new McpToolInputError('The accounts of a transfer with a private fund cannot be changed by an AI.');
  }
  const merged: Fields = {
    kind,
    amount: changes.amount ?? (typeof stored.amount === 'number' ? stored.amount : 0),
    account_id: changes.account_id ?? stringOrNull(stored.account_id) ?? '',
    to_account_id: changes.to_account_id ?? stringOrNull(stored.to_account_id),
    category_id: changes.category_id === undefined ? stringOrNull(stored.category_id) : changes.category_id,
    occurred_on: changes.occurred_on ?? String(stored.occurred_on ?? ''),
    occurred_time: changes.time === undefined ? stringOrNull(stored.occurred_time) : changes.time,
    note: changes.note ?? (typeof stored.note === 'string' ? stored.note : ''),
  };
  const currency = await checkFields(db, ctx, merged, {
    from: fromChanged,
    to: fromChanged || toChanged,
    category: changes.category_id !== undefined,
    amount: changes.amount !== undefined,
    zone: target.zone,
    storedCurrency,
  });
  await requireRoomForProposal(db, ctx);

  const payload: Record<string, unknown> = {};
  if (changes.amount !== undefined) payload.amount = merged.amount;
  if (fromChanged) {
    payload.account_id = merged.account_id;
    payload.currency = currency;
  }
  if (toChanged) payload.to_account_id = merged.to_account_id;
  if (changes.category_id !== undefined) payload.category_id = merged.category_id;
  if (changes.occurred_on !== undefined) payload.occurred_on = merged.occurred_on;
  if (changes.time !== undefined) payload.occurred_time = merged.occurred_time;
  if (changes.note !== undefined) payload.note = merged.note;
  return storeProposal(db, ctx, 'propose_edit', {
    action: 'edit',
    target_id: targetId,
    target_zone: target.zone,
    base_edited_at: editedAtOf(stored),
    payload,
  });
}

/** `propose_delete`: the delete of a transaction the caller may delete in the app. */
export async function proposeDelete(db: Firestore, ctx: McpContext, targetId: string): Promise<ProposalReceipt> {
  const target = await loadTarget(db, ctx, targetId);
  await requireRoomForProposal(db, ctx);
  return storeProposal(db, ctx, 'propose_delete', {
    action: 'delete',
    target_id: targetId,
    target_zone: target.zone,
    base_edited_at: editedAtOf(target.data),
    payload: {},
  });
}
