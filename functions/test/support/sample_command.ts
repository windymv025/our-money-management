// A Command used only by the tests of `defineCommand`; it is never exported
// from src/index.ts. It stores a sample document that holds an amount and a
// note, the data that must never reach `audit_log` or the logs.
import { HttpsError } from 'firebase-functions/https';

import { defineCommand, refuse } from '../../src/command/define_command.ts';

export const SAMPLE_COLLECTION = 'test_samples';

export interface SampleRequest {
  readonly id: string;
  readonly householdId: string;
  readonly amountMinor: number;
  readonly note: string;
  /** Makes the handler throw after its write, with the amount and note in the message. */
  readonly fail: boolean;
}

/** Number of times the handler ran. */
export const sampleCalls = { count: 0 };

function parseSample(data: unknown): SampleRequest {
  if (typeof data !== 'object' || data === null) {
    throw new HttpsError('invalid-argument', 'Expected an object.');
  }
  const { id, household_id: householdId, amount_minor: amountMinor, note, fail } = data as Record<
    string,
    unknown
  >;
  if (
    typeof id !== 'string' ||
    typeof householdId !== 'string' ||
    typeof amountMinor !== 'number' ||
    !Number.isSafeInteger(amountMinor) ||
    typeof note !== 'string' ||
    (fail !== undefined && typeof fail !== 'boolean')
  ) {
    throw new HttpsError('invalid-argument', 'Invalid sample.');
  }
  return { id, householdId, amountMinor, note, fail: fail === true };
}

export const recordSample = defineCommand({
  name: 'recordSample',
  parse: parseSample,
  async handler({ data, db, uid, writes, setHouseholdId }) {
    sampleCalls.count += 1;
    setHouseholdId(data.householdId);
    const ref = db.collection(SAMPLE_COLLECTION).doc(data.id);
    // A read first, as a real Command does (reads come before writes).
    const existing = await writes.get(ref);
    if (existing.exists) throw new HttpsError('already-exists', 'Sample exists.');
    writes.create(ref, { id: data.id, uid, amount_minor: data.amountMinor, note: data.note });
    if (data.fail) {
      throw new Error(`Cannot record ${data.amountMinor} with note ${data.note}`);
    }
    return { id: data.id };
  },
});

/** Parses `{ prefix }`, an ID-like prefix for the documents a test Command writes. */
function parsePrefix(data: unknown): string {
  const prefix = (data as { prefix?: unknown } | null)?.prefix;
  if (typeof prefix !== 'string') throw new HttpsError('invalid-argument', 'Expected a prefix.');
  return prefix;
}

/** Suffixes of the documents `writeSamples` writes, one per kind of write. */
export const WRITE_KINDS = ['set', 'merge', 'merge-fields', 'update', 'delete'] as const;

/**
 * Test-only Command that uses every write of `CommandWrites` except `create`:
 * `set` with no options, with `{ merge: true }` and with `{ mergeFields }`,
 * `update` and `delete`. The `merge-fields`, `update` and `delete` documents
 * must exist before the call.
 */
export const writeSamples = defineCommand({
  name: 'writeSamples',
  parse: parsePrefix,
  handler({ data: prefix, db, writes }) {
    const ref = (kind: (typeof WRITE_KINDS)[number]) => db.collection(SAMPLE_COLLECTION).doc(`${prefix}-${kind}`);
    writes.set(ref('set'), { value: 1 });
    writes.set(ref('merge'), { value: 2 }, { merge: true });
    writes.set(ref('merge-fields'), { value: 3, ignored: true }, { mergeFields: ['value'] });
    writes.update(ref('update'), { value: 4 });
    writes.delete(ref('delete'));
    return Promise.resolve({ ok: true });
  },
});

/**
 * Test-only Command that records free text as its household and then fails,
 * so the failed audit row cannot be built either.
 */
export const failWithBadHouseholdId = defineCommand({
  name: 'failWithBadHouseholdId',
  parse: () => null,
  handler({ setHouseholdId }) {
    setHouseholdId('Nguyen family budget');
    return Promise.reject(new HttpsError('failed-precondition', 'Not now.'));
  },
});

/**
 * Test-only Command that reads with `query` the sample documents whose
 * `prefix` field is the request's prefix, and answers how many it found.
 */
export const querySamples = defineCommand({
  name: 'querySamples',
  parse: parsePrefix,
  async handler({ data: prefix, db, writes }) {
    const found = await writes.query(db.collection(SAMPLE_COLLECTION).where('prefix', '==', prefix));
    return { count: found.size };
  },
});

/**
 * Test-only Command that counts the sample documents of its prefix with
 * `query`, writes `{prefix}-refused` with that count, then refuses with
 * `failed-precondition` (details `{reason: 'test'}`), keeping the write.
 */
export const refuseAfterWrite = defineCommand({
  name: 'refuseAfterWrite',
  parse: parsePrefix,
  async handler({ data: prefix, db, writes, setHouseholdId }) {
    setHouseholdId(`household-${prefix}`);
    const found = await writes.query(db.collection(SAMPLE_COLLECTION).where('prefix', '==', prefix));
    writes.set(db.collection(SAMPLE_COLLECTION).doc(`${prefix}-refused`), { seen: found.size });
    return refuse(new HttpsError('failed-precondition', 'Refused on purpose.', { reason: 'test' }));
  },
});

/** What the `afterCommit` of [afterCommitSample] saw, by prefix. */
export const afterCommitSeen = new Map<string, { sampleExisted: boolean; uid: string; result: unknown }>();

/**
 * Test-only Command with `afterCommit` and `timeoutSeconds: 120`: the
 * handler writes `{prefix}-after` and returns `{prefix}`; `afterCommit`
 * records whether that write was already committed, then throws when the
 * prefix starts with `fail-`.
 */
export const afterCommitSample = defineCommand({
  name: 'afterCommitSample',
  parse: parsePrefix,
  timeoutSeconds: 120,
  handler({ data: prefix, db, writes }) {
    writes.set(db.collection(SAMPLE_COLLECTION).doc(`${prefix}-after`), { value: 1 });
    return Promise.resolve({ prefix });
  },
  async afterCommit({ db, uid, data: prefix, result }) {
    const sample = await db.collection(SAMPLE_COLLECTION).doc(`${prefix}-after`).get();
    afterCommitSeen.set(prefix, { sampleExisted: sample.exists, uid, result });
    if (prefix.startsWith('fail-')) throw new Error(`Cannot finish ${prefix} with note secret`);
  },
});

/** Test-only Command with `afterCommit` whose handler refuses: `afterCommit` must not run. */
export const refuseBeforeAfterCommit = defineCommand({
  name: 'refuseBeforeAfterCommit',
  parse: parsePrefix,
  handler() {
    return Promise.resolve(refuse(new HttpsError('failed-precondition', 'Refused on purpose.')));
  },
  afterCommit({ data: prefix }) {
    afterCommitSeen.set(prefix, { sampleExisted: false, uid: '', result: null });
    return Promise.resolve();
  },
});

/**
 * Test-only Command that runs for a caller whose account carries the
 * `deleted_at` tombstone (`allowsDeletedCaller`): writes `{prefix}-deleted`
 * and answers `{ran: true}`.
 */
export const deletedCallerSample = defineCommand({
  name: 'deletedCallerSample',
  parse: parsePrefix,
  allowsDeletedCaller: true,
  handler({ data: prefix, db, writes }) {
    writes.set(db.collection(SAMPLE_COLLECTION).doc(`${prefix}-deleted`), { value: 1 });
    return Promise.resolve({ ran: true });
  },
});
