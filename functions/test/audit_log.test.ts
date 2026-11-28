// Unit tests of the audit row builder: it keeps to its fixed field list and
// refuses anything that is not an ID. No Emulator needed.
import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { auditLogDocument, isSafeId } from '../src/command/audit_log.ts';
import { stackFrames } from '../src/command/logger.ts';

describe('auditLogDocument', () => {
  it('builds a row from the fixed field list only', () => {
    const entry = {
      command: 'recordConsent',
      uid: 'uid-1',
      householdId: '0190f0c0-0000-7000-8000-000000000001',
      targetIds: ['0190f0c0-0000-7000-8000-000000000002'],
      result: 'succeeded' as const,
      // Extra data a Command might try to pass along is dropped.
      amount_minor: 125_000,
      note: 'birthday cake',
    };

    const row = auditLogDocument(entry);

    assert.deepEqual(Object.keys(row).sort(), [
      'command',
      'failure_code',
      'household_id',
      'result',
      'server_time',
      'target_ids',
      'uid',
    ]);
    assert.equal(row.failure_code, null);
    assert.ok(!JSON.stringify(row).includes('125000'));
    assert.ok(!JSON.stringify(row).includes('birthday cake'));
  });

  it('leaves household_id out when the Command has none', () => {
    const row = auditLogDocument({ command: 'recordConsent', uid: 'uid-1', targetIds: [], result: 'succeeded' });

    assert.equal('household_id' in row, false);
  });

  it('records the failure code of a failed call', () => {
    const row = auditLogDocument({
      command: 'recordConsent',
      uid: 'uid-1',
      targetIds: [],
      result: 'failed',
      failureCode: 'permission-denied',
    });

    assert.equal(row.result, 'failed');
    assert.equal(row.failure_code, 'permission-denied');
  });

  it('refuses free text where an ID belongs', () => {
    assert.throws(() =>
      auditLogDocument({ command: 'recordConsent', uid: 'uid-1', targetIds: ['Rent for May'], result: 'succeeded' }),
    );
    assert.throws(() =>
      auditLogDocument({
        command: 'recordConsent',
        uid: 'uid-1',
        householdId: 'Nguyen family',
        targetIds: [],
        result: 'succeeded',
      }),
    );
  });

  it('accepts UUIDs, pf: aliases and Firebase uids as IDs', () => {
    assert.ok(isSafeId('0190f0c0-0000-7000-8000-000000000001'));
    assert.ok(isSafeId('pf:0190f0c0-0000-7000-8000-000000000001'));
    assert.ok(isSafeId('Xb3kQ9vT2mN8pL1wZ7yR4sU6aE5c'));
    assert.ok(!isSafeId(''));
    assert.ok(!isSafeId('a b'));
  });
});

describe('stackFrames', () => {
  it('drops the error message and keeps the frames', () => {
    const frames = stackFrames(new Error('Cannot record 125000 with note birthday cake'));

    assert.ok(frames !== undefined);
    assert.ok(!frames.includes('125000'));
    assert.ok(!frames.includes('birthday cake'));
    assert.ok(frames.split('\n').every((line) => line.startsWith('at ')));
  });

  it('drops every line of a multi-line message, even one starting with "at "', () => {
    const frames = stackFrames(new Error('Bought medicine\nat the pharmacy 125000'));

    assert.ok(frames !== undefined);
    assert.ok(!frames.includes('pharmacy'));
    assert.ok(!frames.includes('125000'));
    assert.ok(frames.split('\n').every((line) => line.startsWith('at ')));
  });

  it('returns nothing for a value that is not an Error', () => {
    assert.equal(stackFrames('boom'), undefined);
  });
});
