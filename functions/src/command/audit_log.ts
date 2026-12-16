// One `audit_log/{id}` row per Command call (AD-5, AD-24). Only the server
// writes it (firestore.rules). The row is built field by field from a fixed
// list, so a Command cannot put its request data, amounts, notes or names
// into it (AD-15).
import { FieldValue } from 'firebase-admin/firestore';

/** Root collection of the audit rows. */
export const AUDIT_LOG_COLLECTION = 'audit_log';

/** Outcome of a Command call. */
export type AuditResult = 'succeeded' | 'failed';

/** The only data an audit row takes. */
export interface AuditEntry {
  /** Name of the Command, for example `recordConsent`. */
  readonly command: string;
  /** The signed-in caller. */
  readonly uid: string;
  readonly householdId?: string | undefined;
  /** IDs of the documents the Command wrote. */
  readonly targetIds: readonly string[];
  readonly result: AuditResult;
  /** The `HttpsError` code returned to the caller when `result` is `failed`. */
  readonly failureCode?: string | undefined;
  /** Extra fields of an admin Command (Story 18.3, AD-34). */
  readonly admin?: AdminAudit | undefined;
}

/** Longest `reason` of an admin audit row. */
export const ADMIN_REASON_MAX_LENGTH = 200;

/**
 * What an admin Command records about its action: [target] is an ID (a uid or
 * a document ID), [reason] the short text the admin typed. Neither carries
 * household data.
 */
export interface AdminAudit {
  readonly target?: string | undefined;
  readonly reason?: string | undefined;
}

/**
 * Pattern of an ID in an audit row: UUIDs, `pf:` aliases, Firebase uids and
 * fixed document IDs such as `app`. Free text does not fit it.
 */
const SAFE_ID = /^[A-Za-z0-9_:-]{1,128}$/;

/** Whether [id] can go into an audit row as an ID. */
export function isSafeId(id: string): boolean {
  return SAFE_ID.test(id);
}

/**
 * Builds the Firestore data of an audit row. Throws when an ID does not look
 * like an ID, so free text never reaches the row.
 */
export function auditLogDocument(entry: AuditEntry): Record<string, unknown> {
  const ids = [entry.uid, ...entry.targetIds];
  if (entry.householdId !== undefined) ids.push(entry.householdId);
  for (const id of ids) {
    if (!isSafeId(id)) throw new Error('audit_log: not an ID');
  }
  const row: Record<string, unknown> = {
    command: entry.command,
    uid: entry.uid,
    target_ids: [...entry.targetIds],
    result: entry.result,
    failure_code: entry.result === 'failed' ? (entry.failureCode ?? 'unknown') : null,
    server_time: FieldValue.serverTimestamp(),
  };
  if (entry.householdId !== undefined) row.household_id = entry.householdId;
  if (entry.admin !== undefined) {
    const { target, reason } = entry.admin;
    if (target !== undefined && !isSafeId(target)) throw new Error('audit_log: not an ID');
    if (reason !== undefined && reason.length > ADMIN_REASON_MAX_LENGTH) {
      throw new Error('audit_log: reason too long');
    }
    row.actor_uid = entry.uid;
    row.action = entry.command;
    row.target = target ?? null;
    row.reason = reason ?? null;
  }
  return row;
}
