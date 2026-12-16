// Tests of tool/admin/set_admin_claim.ts (Story 18.3, AD-34) on the Auth and
// Firestore Emulators of project demo-ourmoney.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { before, describe, it } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';
import { v7 as uuidv7 } from 'uuid';

import { parseArgs, resolveProjectId, setAdminClaim, type ClaimArgs } from '../../tool/admin/set_admin_claim.ts';

const EXTRA = { demo: PROJECT_ID };

function options(args: ClaimArgs) {
  return {
    auth: getAuth(),
    db: getFirestore(),
    args,
    extraProjects: EXTRA,
    serverTime: () => FieldValue.serverTimestamp(),
    newId: () => uuidv7(),
  };
}

describe('set_admin_claim', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
  });

  it('parses arguments and accepts only dev and prod', () => {
    assert.deepEqual(parseArgs(['--project', 'dev', '--email', 'a@b.c', '--revoke']), {
      project: 'dev',
      email: 'a@b.c',
      revoke: true,
    });
    assert.throws(() => parseArgs(['--project', 'dev']));
    assert.throws(() => parseArgs(['--bogus']));
    assert.equal(resolveProjectId('dev'), 'ourmoney-dev');
    assert.equal(resolveProjectId('prod'), 'ourmoney-prod');
    assert.throws(() => resolveProjectId('staging'));
    assert.throws(() => resolveProjectId('demo'));
    assert.throws(() => resolveProjectId('__proto__'));
  });

  it('sets admin, keeps other claims, audits, then revokes only admin', async () => {
    const email = `admin-${uuidv7()}@example.com`;
    const user = await getAuth().createUser({ email });
    await getAuth().setCustomUserClaims(user.uid, { beta: true });

    const granted = await setAdminClaim(options({ project: 'demo', email, revoke: false }));
    assert.equal(granted.uid, user.uid);
    assert.deepEqual((await getAuth().getUser(user.uid)).customClaims, { beta: true, admin: true });

    const rows = await getFirestore().collection('audit_log').where('target_ids', 'array-contains', user.uid).get();
    assert.equal(rows.size, 1);
    const row = rows.docs[0]?.data();
    assert.equal(row?.command, 'setAdminClaim');
    assert.equal(row?.actor, 'script');
    assert.equal(row?.action, 'grant');
    assert.ok(!JSON.stringify(row).includes(email));

    await setAdminClaim(options({ project: 'demo', email, revoke: true }));
    assert.deepEqual((await getAuth().getUser(user.uid)).customClaims, { beta: true });
  });

  it('refuses a project outside the allowlist before touching Auth', async () => {
    await assert.rejects(setAdminClaim(options({ project: 'staging', email: 'x@y.z', revoke: false })));
  });
});
