// Sets up `config/app.min_write_schema` (Story 1.10, AD-12): the lowest
// ledger schema version a client write may carry. Security Rules read it with
// `get()`, so the field must exist in each environment before the ledger
// rules of Epic 3 use it.
//
// Safe to run again: a field that is already a positive integer is kept; a
// missing or wrong value becomes 1. Other fields of `config/app`
// (`policy_version`, `privacy_policy_url`) are never touched. Run it with
// `init_app_config.ts`; it is not deployed (the build compiles `src/` only).
import type { DocumentReference, Firestore } from 'firebase-admin/firestore';

import { APP_CONFIG_PATH } from '../src/commands/record_consent.ts';

/** The field the Security Rules read (AD-12). */
export const MIN_WRITE_SCHEMA_FIELD = 'min_write_schema';

/** The value set when the field is missing or not a positive integer. */
export const DEFAULT_MIN_WRITE_SCHEMA = 1;

/** What [ensureAppConfig] did. */
export type EnsureAppConfigResult = 'created' | 'updated' | 'unchanged';

/** Whether [value] is a valid `min_write_schema`: a positive integer. */
export function isValidMinWriteSchema(value: unknown): value is number {
  return typeof value === 'number' && Number.isSafeInteger(value) && value > 0;
}

/** The `config/app` document of [db]. */
export function appConfigRef(db: Firestore): DocumentReference {
  return db.collection(APP_CONFIG_PATH.collection).doc(APP_CONFIG_PATH.id);
}

/**
 * Makes sure `min_write_schema` of [ref] (by default `config/app`) is a
 * positive integer, in one transaction: creates the document with
 * [DEFAULT_MIN_WRITE_SCHEMA] when it is missing, sets the field with a merge
 * when it is missing or wrong, and changes nothing when it is valid.
 */
export async function ensureAppConfig(
  db: Firestore,
  ref: DocumentReference = appConfigRef(db),
): Promise<EnsureAppConfigResult> {
  return db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(ref);
    if (!snapshot.exists) {
      transaction.set(ref, { [MIN_WRITE_SCHEMA_FIELD]: DEFAULT_MIN_WRITE_SCHEMA });
      return 'created';
    }
    if (isValidMinWriteSchema(snapshot.get(MIN_WRITE_SCHEMA_FIELD))) return 'unchanged';
    transaction.set(ref, { [MIN_WRITE_SCHEMA_FIELD]: DEFAULT_MIN_WRITE_SCHEMA }, { merge: true });
    return 'updated';
  });
}
