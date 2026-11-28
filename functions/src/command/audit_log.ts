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
  return row;
}
