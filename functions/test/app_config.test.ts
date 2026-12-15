// Tests of the `config/app.min_write_schema` setup script (Story 1.10) on the
// Firestore Emulator. Each test uses its own document, so the tests of
// `recordConsent`, which reset `config/app`, can run at the same time; only
// the command line run touches `config/app` itself.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { before, describe, it } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, type DocumentData, type DocumentReference } from 'firebase-admin/firestore';
import { v7 as uuidv7 } from 'uuid';

import {
  appConfigRef,
  DEFAULT_MIN_WRITE_SCHEMA,
  ensureAppConfig,
  isValidMinWriteSchema,
} from '../scripts/app_config.ts';
import { ALLOWED_PROJECTS, parseInitArgs } from '../scripts/init_app_config.ts';

const SCRIPT = fileURLToPath(new URL('../scripts/init_app_config.ts', import.meta.url));

/** A new document standing in for `config/app`, holding [data] if given. */
async function configDoc(data?: DocumentData): Promise<DocumentReference> {
  const ref = getFirestore().collection('test_app_config').doc(uuidv7());
  if (data !== undefined) await ref.set(data);
  return ref;
}

async function dataOf(ref: DocumentReference): Promise<DocumentData | undefined> {
  return (await ref.get()).data();
}

/** Runs the command line with [args] and the environment [env]. */
function runCli(args: string[], env: Record<string, string | undefined>) {
  const childEnv: Record<string, string> = {};
  for (const [key, value] of Object.entries({ ...process.env, ...env })) {
    if (value !== undefined) childEnv[key] = value;
  }
  return spawnSync(process.execPath, [SCRIPT, ...args], { env: childEnv, encoding: 'utf8' });
}

describe('ensureAppConfig', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
  });

  it('targets config/app by default', () => {
    assert.equal(appConfigRef(getFirestore()).path, 'config/app');
  });

  it('creates the document with min_write_schema 1 when it is missing', async () => {
    const ref = await configDoc();

    assert.equal(await ensureAppConfig(getFirestore(), ref), 'created');

    assert.deepEqual(await dataOf(ref), { min_write_schema: DEFAULT_MIN_WRITE_SCHEMA });
  });

  it('adds min_write_schema 1 and keeps the other fields', async () => {
    const ref = await configDoc({ policy_version: 2, privacy_policy_url: 'https://example.com/privacy' });

    assert.equal(await ensureAppConfig(getFirestore(), ref), 'updated');

    assert.deepEqual(await dataOf(ref), {
      policy_version: 2,
      privacy_policy_url: 'https://example.com/privacy',
      min_write_schema: 1,
    });
  });

  it('keeps a valid value', async () => {
    const ref = await configDoc({ min_write_schema: 3, policy_version: 2 });
    const before = (await ref.get()).updateTime;

    assert.equal(await ensureAppConfig(getFirestore(), ref), 'unchanged');

    const after = await ref.get();
    assert.deepEqual(after.data(), { min_write_schema: 3, policy_version: 2 });
    assert.ok(before !== undefined && after.updateTime?.isEqual(before), 'the document was written');
  });

  for (const [label, value] of [
    ['a string', '3'],
    ['zero', 0],
    ['a negative number', -1],
    ['a fraction', 1.5],
    ['null', null],
    ['a map', { v: 1 }],
  ] as const) {
    it(`replaces ${label} with 1 and keeps the other fields`, async () => {
      const ref = await configDoc({ min_write_schema: value, policy_version: 4 });

      assert.equal(await ensureAppConfig(getFirestore(), ref), 'updated');

      assert.deepEqual(await dataOf(ref), { min_write_schema: 1, policy_version: 4 });
    });
  }

  it('changes nothing when run again', async () => {
    const ref = await configDoc({ policy_version: 2 });
    await ensureAppConfig(getFirestore(), ref);
    const first = await ref.get();

    assert.equal(await ensureAppConfig(getFirestore(), ref), 'unchanged');

    const second = await ref.get();
    assert.deepEqual(second.data(), { policy_version: 2, min_write_schema: 1 });
    assert.ok(first.updateTime !== undefined && second.updateTime?.isEqual(first.updateTime));
  });

  it('isValidMinWriteSchema accepts positive integers only', () => {
    for (const value of [1, 2, 99]) assert.equal(isValidMinWriteSchema(value), true);
    for (const value of [0, -1, 1.5, '1', null, undefined, Number.NaN, Number.POSITIVE_INFINITY]) {
      assert.equal(isValidMinWriteSchema(value), false, String(value));
    }
  });
});

describe('init_app_config command line', () => {
  // The Emulator of this run (support/emulator.ts sets the variable; a second
  // automation lane uses other ports).
  const emulator = { FIRESTORE_EMULATOR_HOST: process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8080' };

  it('accepts only the three projects', () => {
    assert.deepEqual([...ALLOWED_PROJECTS], ['demo-ourmoney', 'ourmoney-dev', 'ourmoney-prod']);
    assert.deepEqual(parseInitArgs(['--project', 'demo-ourmoney'], emulator), {
      ok: true,
      projectId: 'demo-ourmoney',
    });
    assert.deepEqual(parseInitArgs(['--project=ourmoney-dev'], {}), { ok: true, projectId: 'ourmoney-dev' });
    assert.deepEqual(parseInitArgs(['--project', 'ourmoney-prod', '--confirm-prod'], {}), {
      ok: true,
      projectId: 'ourmoney-prod',
    });
  });

  for (const [label, args, env] of [
    ['no project', [], emulator],
    ['an empty project', ['--project'], emulator],
    ['a project outside the list', ['--project', 'demo-other'], emulator],
    ['a real project outside the list', ['--project', 'ourmoney-staging'], {}],
    ['an unknown argument', ['--project', 'demo-ourmoney', '--force'], emulator],
    ['prod without --confirm-prod', ['--project', 'ourmoney-prod'], {}],
    ['the demo project without the Emulator', ['--project', 'demo-ourmoney'], {}],
    ['a real project while FIRESTORE_EMULATOR_HOST is set', ['--project', 'ourmoney-dev'], emulator],
  ] as const) {
    it(`refuses ${label}`, () => {
      const result = parseInitArgs(args, env);
      assert.equal(result.ok, false);
    });
  }

  // Refused before anything is initialized, so nothing reaches a project.
  for (const [label, args, env] of [
    ['a project outside the list', ['--project', 'some-project'], emulator],
    ['prod without --confirm-prod', ['--project', 'ourmoney-prod'], { FIRESTORE_EMULATOR_HOST: undefined }],
    ['the demo project without the Emulator', ['--project', 'demo-ourmoney'], { FIRESTORE_EMULATOR_HOST: undefined }],
  ] as const) {
    it(`exits with an error for ${label}`, () => {
      const result = runCli([...args], env);

      assert.notEqual(result.status, 0, result.stdout);
      assert.equal(result.stdout, '');
      assert.notEqual(result.stderr.trim(), '');
    });
  }

  it('sets up config/app on the Emulator and prints what it did', async () => {
    await requireFirestoreEmulator();
    const host = emulator.FIRESTORE_EMULATOR_HOST;

    const result = runCli(['--project', 'demo-ourmoney'], { FIRESTORE_EMULATOR_HOST: host });

    assert.equal(result.status, 0, result.stderr);
    assert.match(result.stdout.trim(), /^demo-ourmoney config\/app\.min_write_schema: (created|updated|unchanged)$/);
    // Run again: valid now, unless the recordConsent tests reset config/app
    // in between.
    const again = runCli(['--project', 'demo-ourmoney'], { FIRESTORE_EMULATOR_HOST: host });
    assert.equal(again.status, 0, again.stderr);
  });
});
