// Tests of the Command template (`defineCommand`) on the Firestore Emulator,
// one group per Command row of the I/O matrix in the Story 1.2b spec. The
// sample Command is called straight through firebase-functions-test, except
// for App Check, which only the HTTP handler of `onCall` checks; no Functions
// Emulator is needed.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { EventEmitter } from 'node:events';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp, type DocumentData } from 'firebase-admin/firestore';
import type { CallableRequest } from 'firebase-functions/https';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { AUDIT_LOG_COLLECTION } from '../src/command/audit_log.ts';
import { appCheckEnforced, COMMAND_REGION, defineCommand } from '../src/command/define_command.ts';
import { commandLog, type CommandLogEntry } from '../src/command/logger.ts';
import {
  afterCommitSample,
  afterCommitSeen,
  deletedCallerSample,
  failWithBadHouseholdId,
  querySamples,
  recordSample,
  refuseAfterWrite,
  refuseBeforeAfterCommit,
  SAMPLE_COLLECTION,
  sampleCalls,
  WRITE_KINDS,
  writeSamples,
} from './support/sample_command.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callRecordSample = testEnv.wrap(recordSample);
const callWriteSamples = testEnv.wrap(writeSamples);
const callFailWithBadHouseholdId = testEnv.wrap(failWithBadHouseholdId);
const callQuerySamples = testEnv.wrap(querySamples);
const callRefuseAfterWrite = testEnv.wrap(refuseAfterWrite);
const callAfterCommitSample = testEnv.wrap(afterCommitSample);
const callRefuseBeforeAfterCommit = testEnv.wrap(refuseBeforeAfterCommit);
const callDeletedCallerSample = testEnv.wrap(deletedCallerSample);

// Values that must never reach audit_log, the logs or the caller's error.
const AMOUNT_MINOR = 987_654_321;
const NOTE = 'Secret note about the pharmacy';

const AUDIT_FIELDS = ['command', 'uid', 'household_id', 'target_ids', 'result', 'failure_code', 'server_time'];

let logs: CommandLogEntry[] = [];

function request(data: unknown, uid?: string): CallableRequest {
  const auth = uid === undefined ? undefined : { uid, token: { uid }, rawToken: 'test-token' };
  return { data, auth, rawRequest: {}, acceptsStreaming: false } as unknown as CallableRequest;
}

/** The request of the prefix test Commands. */
function prefixRequest(prefix: string): Record<string, unknown> {
  return { prefix };
}

function samplePayload(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    id: uuidv7(),
    household_id: uuidv7(),
    amount_minor: AMOUNT_MINOR,
    note: NOTE,
    ...overrides,
  };
}

async function auditRowsOf(uid: string): Promise<DocumentData[]> {
  const snapshot = await getFirestore().collection(AUDIT_LOG_COLLECTION).where('uid', '==', uid).get();
  return snapshot.docs.map((doc) => doc.data());
}

/** Response of [callOverHttp]. */
class HttpResponse extends EventEmitter {
  statusCode = 200;
  body: unknown;
  private readonly headers = new Map<string, unknown>();

  setHeader(name: string, value: unknown): void {
    this.headers.set(name.toLowerCase(), value);
  }

  getHeader(name: string): unknown {
    return this.headers.get(name.toLowerCase());
  }

  status(code: number): this {
    this.statusCode = code;
    return this;
  }

  send(body: unknown): this {
    this.body = body;
    this.emit('finish');
    return this;
  }

  end(): void {
    this.emit('finish');
  }
}

/**
 * Calls [command] the way a client does, as a POST of the callable protocol
 * with no Authorization and no App Check header. Unlike firebase-functions-test,
 * this goes through the checks of `onCall` itself.
 */
async function callOverHttp(command: typeof recordSample, data: unknown): Promise<HttpResponse> {
  const headers: Record<string, string> = { 'content-type': 'application/json' };
  const req = { method: 'POST', headers, body: { data }, header: (name: string) => headers[name.toLowerCase()] };
  const res = new HttpResponse();
  await command(req as unknown as Parameters<typeof command>[0], res as unknown as Parameters<typeof command>[1]);
  return res;
}

// Counts only the rows of this file's Commands: `node --test` runs the test files in parallel,
// and the other files write their own audit_log rows to the same Emulator.
async function auditRowCount(): Promise<number> {
  const snapshot = await getFirestore()
    .collection(AUDIT_LOG_COLLECTION)
    .where('command', 'in', ['recordSample', 'emulatorSample'])
    .count()
    .get();
  return snapshot.data().count;
}

function assertNoSensitiveData(value: unknown): void {
  const text = JSON.stringify(value);
  assert.ok(!text.includes(String(AMOUNT_MINOR)), `amount leaked: ${text}`);
  assert.ok(!text.includes(NOTE), `note leaked: ${text}`);
}

describe('defineCommand', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
  });

  beforeEach(() => {
    logs = [];
    mock.method(commandLog, 'write', (entry: CommandLogEntry) => {
      logs.push(entry);
    });
  });

  afterEach(() => {
    mock.restoreAll();
  });

  after(() => {
    testEnv.cleanup();
  });

  it('deploys to asia-southeast1', () => {
    assert.deepEqual(recordSample.__endpoint.region, [COMMAND_REGION]);
  });

  it('refuses a name that is not a camelCase verb', () => {
    assert.throws(
      () => defineCommand({ name: 'record_sample', parse: () => null, handler: () => Promise.resolve(null) }),
      /camelCase/,
    );
  });

  describe('call without an App Check token', () => {
    it('is refused by onCall before the Command runs', async () => {
      const callsBefore = sampleCalls.count;
      const rowsBefore = await auditRowCount();

      const response = await callOverHttp(recordSample, samplePayload());

      assert.equal(response.statusCode, 401);
      assert.deepEqual(response.body, { error: { status: 'UNAUTHENTICATED', message: 'Unauthenticated' } });
      // `command_rejected` would show that the template ran: App Check did not stop the call.
      assert.deepEqual(logs, []);
      assert.equal(sampleCalls.count, callsBefore);
      assert.equal(await auditRowCount(), rowsBefore);
    });
  });

  describe('appCheckEnforced', () => {
    it('enforces App Check by default', () => {
      assert.equal(appCheckEnforced({}), true);
    });

    it('does not enforce it on the Functions Emulator of a demo- project', () => {
      assert.equal(appCheckEnforced({ FUNCTIONS_EMULATOR: 'true', GCLOUD_PROJECT: 'demo-ourmoney' }), false);
      assert.equal(
        appCheckEnforced({ FUNCTIONS_EMULATOR: 'true', FIREBASE_CONFIG: '{"projectId":"demo-ourmoney"}' }),
        false,
      );
    });

    it('enforces it on the Emulator of a real project', () => {
      assert.equal(appCheckEnforced({ FUNCTIONS_EMULATOR: 'true', GCLOUD_PROJECT: 'ourmoney-dev' }), true);
      assert.equal(appCheckEnforced({ FUNCTIONS_EMULATOR: 'true' }), true);
      assert.equal(appCheckEnforced({ FUNCTIONS_EMULATOR: 'true', FIREBASE_CONFIG: 'not json' }), true);
    });

    it('enforces it for a demo- project outside the Emulator', () => {
      assert.equal(appCheckEnforced({ GCLOUD_PROJECT: 'demo-ourmoney' }), true);
      assert.equal(appCheckEnforced({ FUNCTIONS_EMULATOR: 'false', GCLOUD_PROJECT: 'demo-ourmoney' }), true);
    });

    it('lets a call without a token reach the template on the demo- Emulator', async () => {
      const previous = process.env.FUNCTIONS_EMULATOR;
      process.env.FUNCTIONS_EMULATOR = 'true';
      try {
        const onEmulator = defineCommand({
          name: 'emulatorSample',
          parse: () => null,
          handler: () => Promise.resolve({ ok: true }),
        });
        const rowsBefore = await auditRowCount();

        const response = await callOverHttp(onEmulator as unknown as typeof recordSample, {});

        // Not stopped by App Check: the template refused the signed-out caller.
        assert.equal(response.statusCode, 401);
        assert.deepEqual(logs, [
          { severity: 'WARNING', message: 'command_rejected', command: 'emulatorSample', failure_code: 'unauthenticated' },
        ]);
        assert.equal(await auditRowCount(), rowsBefore);
      } finally {
        if (previous === undefined) {
          delete process.env.FUNCTIONS_EMULATOR;
        } else {
          process.env.FUNCTIONS_EMULATOR = previous;
        }
      }
    });
  });

  describe('caller not signed in', () => {
    it('fails with unauthenticated, runs no handler and writes no audit row', async () => {
      const callsBefore = sampleCalls.count;
      const rowsBefore = await auditRowCount();
      const payload = samplePayload();

      await assert.rejects(callRecordSample(request(payload)), { code: 'unauthenticated' });

      assert.equal(sampleCalls.count, callsBefore);
      assert.equal(await auditRowCount(), rowsBefore);
      const sample = await getFirestore().collection(SAMPLE_COLLECTION).doc(payload.id as string).get();
      assert.equal(sample.exists, false);
      assert.deepEqual(logs, [
        { severity: 'WARNING', message: 'command_rejected', command: 'recordSample', failure_code: 'unauthenticated' },
      ]);
    });
  });

  describe('valid call', () => {
    it('runs the handler, stamps server_updated_at and writes one audit row', async () => {
      const uid = `user-${uuidv7()}`;
      const payload = samplePayload();

      const response: unknown = await callRecordSample(request(payload, uid));

      assert.deepEqual(response, { id: payload.id });
      const sample = await getFirestore().collection(SAMPLE_COLLECTION).doc(payload.id as string).get();
      assert.ok(sample.get('server_updated_at') instanceof Timestamp);

      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, 1);
      const row = rows[0]!;
      assert.deepEqual(Object.keys(row).sort(), [...AUDIT_FIELDS].sort());
      assert.equal(row.command, 'recordSample');
      assert.equal(row.uid, uid);
      assert.equal(row.household_id, payload.household_id);
      assert.deepEqual(row.target_ids, [payload.id]);
      assert.equal(row.result, 'succeeded');
      assert.equal(row.failure_code, null);
      assert.ok(row.server_time instanceof Timestamp);

      assert.equal(logs.length, 1);
      assert.equal(logs[0]!.severity, 'INFO');
      assert.equal(logs[0]!.message, 'command_succeeded');
      assert.equal(logs[0]!.command, 'recordSample');
    });
  });

  describe('handler throws', () => {
    it('maps an internal error to internal without its message, and audits the failure', async () => {
      const uid = `user-${uuidv7()}`;
      const payload = samplePayload({ fail: true });

      await assert.rejects(callRecordSample(request(payload, uid)), (error: Error & { code?: string }) => {
        assert.equal(error.code, 'internal');
        assert.equal(error.message, 'Internal error.');
        assertNoSensitiveData({ message: error.message, details: (error as { details?: unknown }).details });
        return true;
      });

      // The transaction rolled back the handler's write.
      const sample = await getFirestore().collection(SAMPLE_COLLECTION).doc(payload.id as string).get();
      assert.equal(sample.exists, false);

      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, 1);
      const row = rows[0]!;
      assert.deepEqual(Object.keys(row).sort(), [...AUDIT_FIELDS].sort());
      assert.equal(row.result, 'failed');
      assert.equal(row.failure_code, 'internal');
      assert.deepEqual(row.target_ids, []);

      assert.equal(logs.length, 1);
      const entry = logs[0]!;
      assert.equal(entry.severity, 'ERROR');
      assert.equal(entry.message, 'command_failed');
      assert.equal(entry.command, 'recordSample');
      assert.equal(entry.failure_code, 'internal');
      assert.equal(entry.error_type, 'Error');
      assertNoSensitiveData(entry);
    });

    it('keeps the code of an HttpsError for wrong data, and audits the failure', async () => {
      const uid = `user-${uuidv7()}`;
      const payload = samplePayload({ amount_minor: 'a lot' });

      await assert.rejects(callRecordSample(request(payload, uid)), { code: 'invalid-argument' });

      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, 1);
      assert.equal(rows[0]!.result, 'failed');
      assert.equal(rows[0]!.failure_code, 'invalid-argument');
      assert.equal(logs.length, 1);
      assert.equal(logs[0]!.severity, 'ERROR');
      assert.equal(logs[0]!.failure_code, 'invalid-argument');
    });
  });

  describe('payload with an amount and a note', () => {
    it('keeps both out of audit_log and the logs, on success and on failure', async () => {
      const uid = `user-${uuidv7()}`;

      await callRecordSample(request(samplePayload(), uid));
      await assert.rejects(callRecordSample(request(samplePayload({ fail: true }), uid)));

      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, 2);
      assert.deepEqual(rows.map((row) => String(row.result)).sort(), ['failed', 'succeeded']);
      for (const row of rows) assertNoSensitiveData(row);
      assert.equal(logs.length, 2);
      for (const entry of logs) assertNoSensitiveData(entry);
    });
  });

  describe('set, update and delete', () => {
    it('stamps server_updated_at on each write and lists every written ID', async () => {
      const uid = `user-${uuidv7()}`;
      const prefix = uuidv7();
      const db = getFirestore();
      const ref = (kind: string) => db.collection(SAMPLE_COLLECTION).doc(`${prefix}-${kind}`);
      for (const kind of ['merge-fields', 'update', 'delete']) {
        await ref(kind).set({ value: 0, kept: true });
      }

      await callWriteSamples(request({ prefix }, uid));

      for (const kind of ['set', 'merge', 'merge-fields', 'update']) {
        const snapshot = await ref(kind).get();
        assert.ok(snapshot.get('server_updated_at') instanceof Timestamp, `${kind} has no server_updated_at`);
      }
      const mergeFields = await ref('merge-fields').get();
      assert.equal(mergeFields.get('value'), 3);
      assert.equal(mergeFields.get('ignored'), undefined);
      assert.equal(mergeFields.get('kept'), true);
      assert.equal((await ref('delete').get()).exists, false);

      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, 1);
      assert.equal(rows[0]!.result, 'succeeded');
      assert.deepEqual(
        [...(rows[0]!.target_ids as string[])].sort(),
        WRITE_KINDS.map((kind) => `${prefix}-${kind}`).sort(),
      );
    });
  });

  describe('query', () => {
    it('reads inside the transaction and adds nothing to the audit row', async () => {
      const uid = `user-${uuidv7()}`;
      const prefix = uuidv7();
      const db = getFirestore();
      for (const name of ['a', 'b']) {
        await db.collection(SAMPLE_COLLECTION).doc(`${prefix}-${name}`).set({ prefix });
      }

      const response: unknown = await callQuerySamples(request(prefixRequest(prefix), uid));

      assert.deepEqual(response, { count: 2 });
      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, 1);
      assert.equal(rows[0]!.result, 'succeeded');
      assert.deepEqual(rows[0]!.target_ids, []);
    });
  });

  describe('refuse', () => {
    it('commits the writes with a failed audit row, logs a warning and throws the error', async () => {
      const uid = `user-${uuidv7()}`;
      const prefix = uuidv7();
      const db = getFirestore();
      await db.collection(SAMPLE_COLLECTION).doc(`${prefix}-a`).set({ prefix });

      await assert.rejects(callRefuseAfterWrite(request(prefixRequest(prefix), uid)), (error: Error & { code?: string; details?: unknown }) => {
        assert.equal(error.code, 'failed-precondition');
        assert.equal(error.message, 'Refused on purpose.');
        assert.deepEqual(error.details, { reason: 'test' });
        return true;
      });

      // The write was committed, stamped like any other.
      const refused = await db.collection(SAMPLE_COLLECTION).doc(`${prefix}-refused`).get();
      assert.equal(refused.get('seen'), 1);
      assert.ok(refused.get('server_updated_at') instanceof Timestamp);

      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, 1);
      const row = rows[0]!;
      assert.deepEqual(Object.keys(row).sort(), [...AUDIT_FIELDS].sort());
      assert.equal(row.command, 'refuseAfterWrite');
      assert.equal(row.result, 'failed');
      assert.equal(row.failure_code, 'failed-precondition');
      assert.equal(row.household_id, `household-${prefix}`);
      assert.deepEqual(row.target_ids, [`${prefix}-refused`]);

      assert.equal(logs.length, 1);
      const entry = logs[0]!;
      assert.equal(entry.severity, 'WARNING');
      assert.equal(entry.message, 'command_failed');
      assert.equal(entry.command, 'refuseAfterWrite');
      assert.equal(entry.uid, uid);
      assert.equal(entry.failure_code, 'failed-precondition');
      assert.equal(entry.stack, undefined);
      assert.equal(entry.error_type, undefined);
    });
  });

  describe('timeoutSeconds', () => {
    it('is passed to onCall, and left to its default when unset', () => {
      assert.equal(afterCommitSample.__endpoint.timeoutSeconds, 120);
      // Unset, onCall leaves a reset value: the platform default.
      assert.equal(typeof recordSample.__endpoint.timeoutSeconds, 'object');
    });
  });

  describe('afterCommit', () => {
    it('runs after the commit, before the response, then logs command_succeeded', async () => {
      const uid = `user-${uuidv7()}`;
      const prefix = uuidv7();

      const response: unknown = await callAfterCommitSample(request(prefixRequest(prefix), uid));

      assert.deepEqual(response, { prefix });
      assert.deepEqual(afterCommitSeen.get(prefix), { sampleExisted: true, uid, result: { prefix } });
      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, 1);
      assert.equal(rows[0]!.result, 'succeeded');
      assert.deepEqual(
        logs.map((entry) => entry.message),
        ['command_succeeded'],
      );
    });

    it('a failure logs command_failed with its stack, throws the public error and adds no audit row', async () => {
      const uid = `user-${uuidv7()}`;
      const prefix = `fail-${uuidv7()}`;

      await assert.rejects(callAfterCommitSample(request(prefixRequest(prefix), uid)), (error: Error & { code?: string }) => {
        assert.equal(error.code, 'internal');
        assert.equal(error.message, 'Internal error.');
        return true;
      });

      // The transaction's writes stay.
      const sample = await getFirestore().collection(SAMPLE_COLLECTION).doc(`${prefix}-after`).get();
      assert.equal(sample.get('value'), 1);
      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, 1);
      assert.equal(rows[0]!.result, 'succeeded');

      assert.equal(logs.length, 1);
      const entry = logs[0]!;
      assert.equal(entry.severity, 'ERROR');
      assert.equal(entry.message, 'command_failed');
      assert.equal(entry.command, 'afterCommitSample');
      assert.equal(entry.uid, uid);
      assert.equal(entry.failure_code, 'internal');
      assert.equal(entry.error_type, 'Error');
      assert.ok(entry.stack !== undefined);
      assert.ok(!JSON.stringify(entry).includes('secret'));
    });

    it('does not run when the handler refuses', async () => {
      const uid = `user-${uuidv7()}`;
      const prefix = uuidv7();

      await assert.rejects(callRefuseBeforeAfterCommit(request(prefixRequest(prefix), uid)), {
        code: 'failed-precondition',
      });

      assert.equal(afterCommitSeen.has(prefix), false);
      assert.equal((await auditRowsOf(uid)).length, 1);
    });
  });

  describe('a caller whose account was deleted (Story 5.4)', () => {
    async function seedTombstone(uid: string, deletedAt: unknown = Timestamp.now()): Promise<void> {
      await getFirestore().collection('users').doc(uid).set({ deleted_at: deletedAt });
    }

    it('is refused with permission-denied before the handler runs, with a failed audit row', async () => {
      const uid = `user-${uuidv7()}`;
      await seedTombstone(uid);
      const callsBefore = sampleCalls.count;
      const payload = samplePayload();

      await assert.rejects(callRecordSample(request(payload, uid)), {
        code: 'permission-denied',
        message: 'This account was deleted.',
      });

      assert.equal(sampleCalls.count, callsBefore);
      const sample = await getFirestore().collection(SAMPLE_COLLECTION).doc(payload.id as string).get();
      assert.equal(sample.exists, false);
      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, 1);
      assert.equal(rows[0]!.result, 'failed');
      assert.equal(rows[0]!.failure_code, 'permission-denied');
      assert.deepEqual(rows[0]!.target_ids, []);
      assert.deepEqual(
        logs.map((entry) => entry.message),
        ['command_failed'],
      );
      assertNoSensitiveData(logs);
    });

    it('a user document without the tombstone, or with it null, is no refusal', async () => {
      const uid = `user-${uuidv7()}`;
      await seedTombstone(uid, null);
      const payload = samplePayload();

      assert.deepEqual(await callRecordSample(request(payload, uid)), { id: payload.id });
    });

    it('a Command with allowsDeletedCaller runs', async () => {
      const uid = `user-${uuidv7()}`;
      await seedTombstone(uid);
      const prefix = uuidv7();

      assert.deepEqual(await callDeletedCallerSample(request(prefixRequest(prefix), uid)), { ran: true });

      const sample = await getFirestore().collection(SAMPLE_COLLECTION).doc(`${prefix}-deleted`).get();
      assert.equal(sample.get('value'), 1);
      assert.equal((await auditRowsOf(uid))[0]!.result, 'succeeded');
    });
  });

  describe('audit row that cannot be built', () => {
    it('keeps the original error code and logs audit_log_failed, then command_failed', async () => {
      const uid = `user-${uuidv7()}`;

      await assert.rejects(callFailWithBadHouseholdId(request({}, uid)), { code: 'failed-precondition' });

      assert.deepEqual(
        logs.map((entry) => entry.message),
        ['audit_log_failed', 'command_failed'],
      );
      assert.equal(logs[1]!.failure_code, 'failed-precondition');
      assert.ok(!JSON.stringify(logs).includes('Nguyen family budget'));
      assert.equal((await auditRowsOf(uid)).length, 0);
    });
  });
});
