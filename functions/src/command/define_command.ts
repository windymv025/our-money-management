// The one way to write a Command (AD-5): a callable Cloud Function in
// `asia-southeast1` that
// - enforces App Check (AD-6): calls without a valid App Check token are
//   refused before the Command runs. The only exception is the Functions
//   Emulator of a `demo-*` project, where the app cannot get App Check tokens
//   ([appCheckEnforced]);
// - refuses callers that are not signed in, before any other work;
// - runs the Command inside one Firestore transaction whose writes all get
//   `server_updated_at = serverTimestamp()` (AD-12);
// - writes one `audit_log` row per call, in the same transaction when the
//   Command succeeds or refuses ([refuse]), and on its own when it fails
//   (AD-24);
// - logs structured entries without the request data (AD-17):
//   `command_succeeded` (INFO), `command_failed` (ERROR, or WARNING for a
//   refusal), `command_rejected` (WARNING, caller not signed in) and
//   `audit_log_failed` (ERROR);
// - turns any error that is not an `HttpsError` into `internal`, so internal
//   messages never reach the caller;
// - optionally runs [CommandDefinition.afterCommit] once the transaction has
//   committed, for work that cannot run inside it (a hard delete of a whole
//   household, Story 5.3), and passes [CommandDefinition.timeoutSeconds] to
//   `onCall`;
// - refuses a caller whose account carries the `deleted_at` tombstone of
//   `deleteAccount` (`users/{uid}.deleted_at`, Story 5.4) with
//   `permission-denied`, read inside the transaction before the handler:
//   an ID token stays valid for up to an hour after its refresh tokens were
//   revoked. Only a Command that sets
//   [CommandDefinition.allowsDeletedCaller] (`deleteAccount`, which
//   continues its own job) runs for such a caller.
//
// P1 runs on the Blaze plan: Commands are tested on the Emulator and
// deployed to `dev` and `prod` by hand (docs/firebase-environments.md).
import { getApps, initializeApp } from 'firebase-admin/app';
import {
  FieldValue,
  getFirestore,
  type DocumentData,
  type DocumentReference,
  type DocumentSnapshot,
  type Firestore,
  type Query,
  type QuerySnapshot,
  type SetOptions,
  type Transaction,
  type UpdateData,
} from 'firebase-admin/firestore';
import {
  HttpsError,
  onCall,
  type CallableFunction,
  type CallableRequest,
} from 'firebase-functions/https';
import type { SecretParam } from 'firebase-functions/params';
import { v7 as uuidv7 } from 'uuid';

import { AUDIT_LOG_COLLECTION, auditLogDocument, type AuditResult } from './audit_log.ts';
import { commandLog, stackFrames } from './logger.ts';

/** Region of every Command, the same as Firestore and Storage (AD-16). */
export const COMMAND_REGION = 'asia-southeast1';

/**
 * Whether Commands enforce App Check under [env]: always, except on the
 * Functions Emulator (`FUNCTIONS_EMULATOR=true`) of a `demo-*` project. A
 * `demo-` project has no App Check, so the app never sends a token there;
 * both conditions together can never hold for a real project.
 */
export function appCheckEnforced(env: NodeJS.ProcessEnv = process.env): boolean {
  if (env.FUNCTIONS_EMULATOR !== 'true') return true;
  const project = env.GCLOUD_PROJECT ?? projectOfFirebaseConfig(env.FIREBASE_CONFIG);
  return !(project?.startsWith('demo-') ?? false);
}

/** The `projectId` of a `FIREBASE_CONFIG` JSON value, if any. */
function projectOfFirebaseConfig(config: string | undefined): string | undefined {
  if (config === undefined) return undefined;
  try {
    const projectId = (JSON.parse(config) as { projectId?: unknown }).projectId;
    return typeof projectId === 'string' ? projectId : undefined;
  } catch {
    return undefined;
  }
}

/** Command names are camelCase verbs, for example `recordConsent`. */
const COMMAND_NAME = /^[a-z][A-Za-z0-9]*$/;

/** The signed-in caller of a Command. */
export type CommandAuth = NonNullable<CallableRequest['auth']>;

/**
 * Reads and writes of a Command, inside its transaction. Firestore
 * transactions need every read (`get`, `query`) before the first write.
 * Each write records the document ID in the audit row, and `create`, `set`
 * and `update` add `server_updated_at`.
 */
export interface CommandWrites {
  readonly get: <T extends DocumentData>(ref: DocumentReference<T>) => Promise<DocumentSnapshot<T>>;
  /**
   * Runs [query] inside the transaction, which locks the documents it
   * finds. A read: nothing goes into the audit row.
   */
  readonly query: <T extends DocumentData>(query: Query<T>) => Promise<QuerySnapshot<T>>;
  /** Fails the Command when the document already exists. */
  readonly create: (ref: DocumentReference, data: DocumentData) => void;
  readonly set: (ref: DocumentReference, data: DocumentData, options?: SetOptions) => void;
  readonly update: (ref: DocumentReference, data: UpdateData<DocumentData>) => void;
  /**
   * Hard delete: only after a tombstone was written and synced (AD-5). The
   * exceptions, both in end_membership.ts: the private zone of a membership
   * that ends in the same transaction, which no device can read any more,
   * and the note suggestions of the member for that household (Story 3.15).
   */
  readonly delete: (ref: DocumentReference) => void;
}

/** What a Command handler gets. */
export interface CommandContext<Req> {
  readonly auth: CommandAuth;
  readonly uid: string;
  /** The request data, already checked by `parse`. */
  readonly data: Req;
  /**
   * Only for building document references (`db.collection(...).doc(...)`).
   * Every read and write must go through `writes`: a write made on `db`
   * directly skips the transaction, `server_updated_at` and the audit row.
   */
  readonly db: Firestore;
  readonly writes: CommandWrites;
  /** Records the household the Command works on, for the audit row. */
  readonly setHouseholdId: (householdId: string) => void;
  /**
   * Records, for the audit row of an admin Command (`requireAdmin`), the
   * [target] (an ID) and the [reason] (at most 200 characters) of the action.
   */
  readonly setAdminAudit: (audit: { target?: string; reason?: string }) => void;
  /**
   * Whether the call carries a valid App Check token. Only a Command with
   * [CommandDefinition.appCheckInHandler] can see `false` (the others are
   * refused before the handler); under a `demo-*` Emulator it is `true`.
   */
  readonly appCheckValid: boolean;
}

/**
 * What a handler returns to refuse the call while keeping its writes, for
 * example a failed attempt that must be counted. Made by [refuse].
 */
export class CommandRefusal {
  /** The error the caller gets. */
  readonly error: HttpsError;

  constructor(error: HttpsError) {
    this.error = error;
  }
}

/**
 * Refuses the call with [error] after committing the writes made so far:
 * the template commits them with a `failed` audit row (the code of [error]
 * and the written IDs), logs `command_failed` as a WARNING without a stack,
 * then throws [error] to the caller. Throwing instead rolls every write
 * back.
 */
export function refuse(error: HttpsError): CommandRefusal {
  return new CommandRefusal(error);
}

/** Definition of one Command. */
export interface CommandDefinition<Req, Res> {
  /** camelCase verb, also used in the audit row and the logs. */
  readonly name: string;
  /**
   * Checks the request data and returns it typed. Throws
   * `HttpsError('invalid-argument', ...)` when the data is wrong.
   */
  readonly parse: (data: unknown) => Req;
  /**
   * The Command itself. May run more than once if the transaction retries.
   * Returns the response, or [refuse] to fail while keeping its writes.
   */
  readonly handler: (context: CommandContext<Req>) => Promise<Res | CommandRefusal>;
  /**
   * Runs once after the transaction committed and the handler did not
   * [refuse], before the caller gets the response: work too large for a
   * transaction, which must be safe to run again (a Command that is called
   * again continues it). It reads and writes on `db` directly, so it gets no
   * `server_updated_at` and no audit details: it stamps its own writes. When
   * it throws, the template logs `command_failed` (ERROR, with `error_type`
   * and the stack) and the caller gets the public error; the `succeeded`
   * audit row of the transaction stays, and no second row is written.
   */
  readonly afterCommit?: (context: AfterCommitContext<Req, Res>) => Promise<void>;
  /** Timeout of the function in seconds; `onCall`'s default when unset. */
  readonly timeoutSeconds?: number;
  /** Secret Manager secrets the function reads (`createMcpToken`, Story 14.1); none when unset. */
  readonly secrets?: readonly SecretParam[];
  /**
   * Whether the Command runs for a caller whose `users/{uid}` carries the
   * `deleted_at` tombstone. Off by default: every other Command refuses
   * such a caller with `permission-denied` before its handler runs. Only
   * `deleteAccount` sets it, to continue its own job.
   */
  readonly allowsDeletedCaller?: boolean;
  /**
   * Only a caller whose ID token carries the custom claim `admin === true`
   * (strictly the boolean) runs it; anyone else gets `permission-denied` and
   * a `failed` audit row (Story 18.3, AD-34). The audit row also carries
   * `actor_uid`, `action`, `target` and `reason`.
   */
  readonly requireAdmin?: boolean;
  /**
   * The caller must have signed in at most this many minutes ago (`auth_time`
   * of the ID token); otherwise `unauthenticated` with details
   * `{reason: 'reauth'}`.
   */
  readonly requireRecentAuthMinutes?: number;
  /**
   * The function does not refuse a call without a valid App Check token;
   * the handler gets [CommandContext.appCheckValid] and decides (`redeemCode`
   * counts the failure, Story 18.6). Off by default.
   */
  readonly appCheckInHandler?: boolean;
}

/** What [CommandDefinition.afterCommit] gets. */
export interface AfterCommitContext<Req, Res> {
  readonly db: Firestore;
  readonly uid: string;
  /** The request data, already checked by `parse`. */
  readonly data: Req;
  /** What the handler returned. */
  readonly result: Res;
}

const DEFAULT_APP_NAME = '[DEFAULT]';

/** Root collection of the per-user documents, which hold the tombstone. */
const USERS_COLLECTION = 'users';

/** The refusal of a caller whose account was deleted. */
function deletedCaller(): HttpsError {
  return new HttpsError('permission-denied', 'This account was deleted.');
}

/** Whether a `deleted_at` [value] marks a deleted account. */
function isTombstone(value: unknown): boolean {
  return value !== undefined && value !== null;
}

/**
 * Firestore of the default Admin app, created on first use. firebase-functions
 * makes its own named app (to check App Check tokens), so the default app must
 * be looked up by name, not assumed from `getApps()` being non-empty.
 */
function firestore(): Firestore {
  const app = getApps().find((candidate) => candidate.name === DEFAULT_APP_NAME) ?? initializeApp();
  return getFirestore(app);
}

/** Fields that the transaction adds to every document a Command writes. */
function stamped(data: DocumentData): DocumentData {
  return { ...data, server_updated_at: FieldValue.serverTimestamp() };
}

/** Audit details collected while the Command runs. */
class AuditState {
  householdId: string | undefined;
  readonly targetIds = new Set<string>();
  adminTarget: string | undefined;
  adminReason: string | undefined;

  reset(): void {
    this.householdId = undefined;
    this.targetIds.clear();
    this.adminTarget = undefined;
    this.adminReason = undefined;
  }
}

function transactionWrites(transaction: Transaction, audit: AuditState): CommandWrites {
  return {
    get: (ref) => transaction.get(ref),
    query: (query) => transaction.get(query),
    create: (ref, data) => {
      audit.targetIds.add(ref.id);
      transaction.create(ref, stamped(data));
    },
    set: (ref, data, options) => {
      audit.targetIds.add(ref.id);
      if (options === undefined) {
        transaction.set(ref, stamped(data));
      } else if ('mergeFields' in options && options.mergeFields !== undefined) {
        // Only the listed fields are written, so the stamp must be listed too.
        transaction.set(ref, stamped(data), {
          mergeFields: [...options.mergeFields, 'server_updated_at'],
        });
      } else {
        transaction.set(ref, stamped(data), options);
      }
    },
    update: (ref, data) => {
      audit.targetIds.add(ref.id);
      transaction.update(ref, { ...data, server_updated_at: FieldValue.serverTimestamp() });
    },
    delete: (ref) => {
      audit.targetIds.add(ref.id);
      transaction.delete(ref);
    },
  };
}

/**
 * The error the caller sees: an `HttpsError` thrown on purpose keeps its code
 * and message; anything else becomes `internal` with a fixed message.
 */
function publicError(error: unknown): HttpsError {
  if (error instanceof HttpsError) return error;
  return new HttpsError('internal', 'Internal error.');
}

function errorType(error: unknown): string {
  if (error instanceof Error) return error.constructor.name;
  return typeof error;
}

/** Defines a Command; export the result from `src/index.ts` to deploy it. */
export function defineCommand<Req, Res>(
  definition: CommandDefinition<Req, Res>,
): CallableFunction<unknown, Promise<Res>> {
  const {
    name,
    parse,
    handler,
    afterCommit,
    timeoutSeconds,
    secrets,
    allowsDeletedCaller = false,
    requireAdmin = false,
    requireRecentAuthMinutes,
    appCheckInHandler = false,
  } = definition;
  if (!COMMAND_NAME.test(name)) {
    throw new Error(`Command name must be a camelCase verb: ${name}`);
  }

  const options = {
    region: COMMAND_REGION,
    enforceAppCheck: appCheckInHandler ? false : appCheckEnforced(),
    ...optional('timeoutSeconds', timeoutSeconds),
    ...optional('secrets', secrets === undefined ? undefined : [...secrets]),
  };
  return onCall(options, async (request: CallableRequest<unknown>) => {
    const started = Date.now();
    const auth = request.auth;
    if (auth === undefined) {
      commandLog.write({
        severity: 'WARNING',
        message: 'command_rejected',
        command: name,
        failure_code: 'unauthenticated',
      });
      throw new HttpsError('unauthenticated', 'Sign in to continue.');
    }

    const uid = auth.uid;
    const db = firestore();
    const auditRef = db.collection(AUDIT_LOG_COLLECTION).doc(uuidv7());
    const audit = new AuditState();
    const auditRow = (result: AuditResult, failureCode?: string) =>
      auditLogDocument({
        command: name,
        uid,
        householdId: audit.householdId,
        targetIds: [...audit.targetIds],
        result,
        failureCode,
        admin: requireAdmin ? { target: audit.adminTarget, reason: audit.adminReason } : undefined,
      });

    let outcome: Res | CommandRefusal;
    let data: Req;
    try {
      if (requireAdmin && auth.token.admin !== true) {
        throw new HttpsError('permission-denied', 'Admin only.');
      }
      if (requireRecentAuthMinutes !== undefined && !signedInRecently(auth, requireRecentAuthMinutes)) {
        throw new HttpsError('unauthenticated', 'Sign in again to continue.', { reason: 'reauth' });
      }
      data = parse(request.data);
      outcome = await db.runTransaction(async (transaction) => {
        audit.reset();
        if (!allowsDeletedCaller) {
          // A read like the handler's own: before any write.
          const user = await transaction.get(db.collection(USERS_COLLECTION).doc(uid));
          if (isTombstone(user.get('deleted_at'))) throw deletedCaller();
        }
        const result = await handler({
          auth,
          uid,
          data,
          db,
          writes: transactionWrites(transaction, audit),
          setHouseholdId: (householdId) => {
            audit.householdId = householdId;
          },
          setAdminAudit: ({ target, reason }) => {
            audit.adminTarget = target;
            audit.adminReason = reason;
          },
          appCheckValid: !appCheckEnforced() || request.app !== undefined,
        });
        if (result instanceof CommandRefusal) {
          // Committed with the writes made so far.
          transaction.create(auditRef, auditRow('failed', result.error.code));
        } else {
          transaction.create(auditRef, auditRow('succeeded'));
        }
        return result;
      });
    } catch (error) {
      const failure = publicError(error);
      // Nothing of the failed transaction was written, so the row lists no
      // target IDs.
      audit.targetIds.clear();
      try {
        await auditRef.create(auditRow('failed', failure.code));
      } catch (auditError) {
        commandLog.write({
          severity: 'ERROR',
          message: 'audit_log_failed',
          command: name,
          uid,
          error_type: errorType(auditError),
        });
      }
      commandLog.write({
        severity: 'ERROR',
        message: 'command_failed',
        command: name,
        uid,
        failure_code: failure.code,
        error_type: errorType(error),
        ...optional('stack', stackFrames(error)),
        duration_ms: Date.now() - started,
      });
      throw failure;
    }

    if (outcome instanceof CommandRefusal) {
      commandLog.write({
        severity: 'WARNING',
        message: 'command_failed',
        command: name,
        uid,
        failure_code: outcome.error.code,
        duration_ms: Date.now() - started,
      });
      throw outcome.error;
    }
    if (afterCommit !== undefined) {
      try {
        await afterCommit({ db, uid, data, result: outcome });
      } catch (error) {
        const failure = publicError(error);
        commandLog.write({
          severity: 'ERROR',
          message: 'command_failed',
          command: name,
          uid,
          failure_code: failure.code,
          error_type: errorType(error),
          ...optional('stack', stackFrames(error)),
          duration_ms: Date.now() - started,
        });
        throw failure;
      }
    }
    commandLog.write({
      severity: 'INFO',
      message: 'command_succeeded',
      command: name,
      uid,
      duration_ms: Date.now() - started,
    });
    return outcome;
  });
}

/** Whether the caller signed in at most [minutes] ago (`auth_time`, in seconds). */
function signedInRecently(auth: CommandAuth, minutes: number, nowMs: number = Date.now()): boolean {
  const authTime = auth.token.auth_time;
  if (typeof authTime !== 'number') return false;
  return nowMs - authTime * 1000 <= minutes * 60_000;
}

/** `{ [key]: value }` when [value] is set, `{}` otherwise. */
function optional<K extends string, V>(key: K, value: V | undefined): Partial<Record<K, V>> {
  return value === undefined ? {} : ({ [key]: value } as Record<K, V>);
}
