// What the `revenueCatWebhook` reads from a RevenueCat webhook payload
// (Story 18.2, AD-33): the few fields it needs, checked, and nothing else, so
// payment data (price, receipts, store transaction IDs other than the source
// reference) never goes further than this file.
import type { SourceTier } from './effective_plan.ts';

/** An event ID is a document ID of `revenuecat_events`: letters, digits, `_`, `-`. */
const EVENT_ID = /^[A-Za-z0-9_-]{1,128}$/;

/** Event types that create or update a `store` source. */
const ACTIVATING = ['INITIAL_PURCHASE', 'RENEWAL', 'PRODUCT_CHANGE', 'UNCANCELLATION'] as const;

/** Every event type the webhook acts on. */
export type RevenueCatEventType =
  | (typeof ACTIVATING)[number]
  | 'EXPIRATION'
  | 'CANCELLATION'
  | 'REFUND'
  | 'TRANSFER';

const ACTING: readonly string[] = [...ACTIVATING, 'EXPIRATION', 'CANCELLATION', 'REFUND', 'TRANSFER'];

/** A checked RevenueCat event. */
export interface RevenueCatEvent {
  readonly id: string;
  /** The raw type; may be one the webhook does not act on (`TEST`, `BILLING_ISSUE`, ...). */
  readonly type: string;
  readonly appUserId: string | undefined;
  /** The source reference: `original_transaction_id`. */
  readonly storeRef: string | undefined;
  /** The highest tier among the event's entitlements, `undefined` when none is known. */
  readonly tier: SourceTier | undefined;
  readonly purchasedAt: Date | undefined;
  readonly expiresAt: Date | undefined;
  readonly eventAt: Date | undefined;
  readonly refund: boolean;
  /** `TRANSFER`: the user ID the purchases move from and to, when there is exactly one of each. */
  readonly transferFrom: string | undefined;
  readonly transferTo: string | undefined;
}

function text(value: unknown): string | undefined {
  return typeof value === 'string' && value.length > 0 && value.length <= 256 ? value : undefined;
}

function dateOf(value: unknown): Date | undefined {
  if (typeof value !== 'number' || !Number.isFinite(value) || value <= 0) return undefined;
  const date = new Date(value);
  return Number.isNaN(date.getTime()) ? undefined : date;
}

/** The tier of RevenueCat entitlement IDs: `ai_ultra_plus` over `premium`. */
export function tierOfEntitlements(ids: readonly unknown[]): SourceTier | undefined {
  if (ids.includes('ai_ultra_plus')) return 'ai_ultra_plus';
  if (ids.includes('premium')) return 'premium';
  return undefined;
}

/** Whether the webhook acts on [type]. */
export function isActingType(type: string): type is RevenueCatEventType {
  return ACTING.includes(type);
}

/**
 * Checks a webhook body: `{ event: { id, type, ... } }`. Returns `undefined`
 * when there is no event with a safe ID.
 */
export function parseRevenueCatEvent(body: unknown): RevenueCatEvent | undefined {
  if (typeof body !== 'object' || body === null) return undefined;
  const event = (body as { event?: unknown }).event;
  if (typeof event !== 'object' || event === null) return undefined;
  const fields = event as Record<string, unknown>;
  const id = fields.id;
  const type = text(fields.type);
  if (typeof id !== 'string' || !EVENT_ID.test(id) || type === undefined) return undefined;

  const ids: unknown[] = Array.isArray(fields.entitlement_ids) ? [...(fields.entitlement_ids as unknown[])] : [];
  if (typeof fields.entitlement_id === 'string') ids.push(fields.entitlement_id);
  const users = (value: unknown): string[] =>
    Array.isArray(value) ? value.filter((one): one is string => text(one) !== undefined) : [];
  const from = users(fields.transferred_from);
  const to = users(fields.transferred_to);
  return {
    id,
    type,
    appUserId: text(fields.app_user_id),
    storeRef: text(fields.original_transaction_id),
    tier: tierOfEntitlements(ids),
    purchasedAt: dateOf(fields.purchased_at_ms),
    expiresAt: dateOf(fields.expiration_at_ms),
    eventAt: dateOf(fields.event_timestamp_ms),
    // RevenueCat reports a refund as a CANCELLATION with this reason.
    refund: type === 'REFUND' || (type === 'CANCELLATION' && fields.cancel_reason === 'CUSTOMER_SUPPORT'),
    transferFrom: from.length === 1 ? from[0] : undefined,
    transferTo: to.length === 1 ? to[0] : undefined,
  };
}
