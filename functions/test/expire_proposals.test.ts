// Tests of `expireDueProposals` (Story 14.3, AD-26) on the Firestore Emulator:
// a pending proposal past `expires_at` becomes `expired`; nothing else changes.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { before, describe, it } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';
import { v7 as uuidv7 } from 'uuid';

import { expireDueProposals } from '../src/commands/expire_proposals.ts';

const NOW = new Date('2026-12-20T00:00:00Z');
const HOUR_MS = 3_600_000;

function proposal(status: string, expiresInHours: number): Record<string, unknown> {
  return {
    status,
    expires_at: Timestamp.fromMillis(NOW.getTime() + expiresInHours * HOUR_MS),
    resolved_at: status === 'pending' ? null : Timestamp.fromMillis(1),
    payload: { amount: 1000 },
  };
}

describe('expireDueProposals', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
  });

  it('expires only the pending proposals that are due, in every zone, and sets resolved_at', async () => {
    const db = getFirestore();
    const zone = (membership: string) =>
      db.collection('households').doc(uuidv7()).collection('private').doc(membership).collection('proposals');
    const a = zone(uuidv7());
    const b = zone(uuidv7());
    await a.doc('due').set(proposal('pending', -1));
    await a.doc('later').set(proposal('pending', 5));
    await a.doc('confirmed').set(proposal('confirmed', -48));
    await a.doc('dismissed').set(proposal('dismissed', -48));
    await b.doc('due').set(proposal('pending', -100));
    await b.doc('meal-plan').set({ ...proposal('pending', -2), action: 'meal_plan', target_id: 'profile-1' });

    const count = await expireDueProposals(db, NOW);
    assert.ok(count >= 3);

    const expired = await Promise.all([a.doc('due').get(), b.doc('due').get()]);
    for (const doc of expired) {
      assert.equal(doc.get('status'), 'expired');
      assert.equal((doc.get('resolved_at') as Timestamp).toMillis(), NOW.getTime());
      assert.deepEqual(doc.get('payload'), { amount: 1000 });
    }
    assert.equal((await b.doc('meal-plan').get()).get('status'), 'expired');
    assert.equal((await a.doc('later').get()).get('status'), 'pending');
    assert.equal((await a.doc('confirmed').get()).get('status'), 'confirmed');
    assert.equal((await a.doc('dismissed').get()).get('status'), 'dismissed');
    assert.equal(await expireDueProposals(db, NOW), 0);
  });

  it('leaves a proposal the member resolved after the query, and goes through more than one round', async () => {
    const db = getFirestore();
    const zone = db.collection('households').doc(uuidv7()).collection('private').doc(uuidv7()).collection('proposals');
    await zone.doc('resolved').set(proposal('confirmed', -1));
    const batch = db.batch();
    for (let i = 0; i < 230; i++) batch.set(zone.doc(`due-${i}`), proposal('pending', -1));
    await batch.commit();
    const count = await expireDueProposals(db, NOW);
    assert.ok(count >= 230);
    assert.equal((await zone.doc('resolved').get()).get('status'), 'confirmed');
    const left = await zone.where('status', '==', 'pending').get();
    assert.equal(left.size, 0);
  });
});
