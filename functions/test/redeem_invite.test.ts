// Tests of the `redeemInvite` Command (Story 2.4) on the Firestore Emulator,
// called through firebase-functions-test like the other Command tests. Every
// test uses its own uids, households and codes: `node --test` runs the test
// files in parallel against the same Emulator, and the code lookup is a
// collection-group query over every household.
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { randomInt } from 'node:crypto';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp, type DocumentData } from 'firebase-admin/firestore';
import type { CallableRequest } from 'firebase-functions/https';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7, validate as uuidValidate, version as uuidVersion } from 'uuid';

import { AUDIT_LOG_COLLECTION } from '../src/command/audit_log.ts';
import { commandLog, type CommandLogEntry } from '../src/command/logger.ts';
import {
  INVITE_ATTEMPT_LIMIT,
  INVITE_ATTEMPT_WINDOW_MS,
  INVITE_ATTEMPTS_COLLECTION,
  INVITE_BLOCK_MS,
  INVITE_LIFETIME_MS,
  parseRedeemInviteRequest,
  redeemInvite,
} from '../src/commands/redeem_invite.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callRedeemInvite = testEnv.wrap(redeemInvite);

const ALPHABET = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
const HOUSEHOLD_NAME = 'Nhà Minh';
const OWNER = 'owner-minh';
const MINUTE = 60 * 1000;
const DAY = 24 * 60 * MINUTE;

let logs: CommandLogEntry[] = [];

interface Answer {
  status: string;
  household_id: string;
  household_name: string;
  role: string;
}

function request(data: unknown, uid?: string, name?: unknown): CallableRequest {
  const token: Record<string, unknown> = { uid };
  if (name !== undefined) token.name = name;
  const auth = uid === undefined ? undefined : { uid, token, rawToken: 'test-token' };
  return { data, auth, rawRequest: {}, acceptsStreaming: false } as unknown as CallableRequest;
}

function newUid(): string {
  return `user-${uuidv7()}`;
}

/** A random invite code, as the owner's app makes one. */
function newCode(): string {
  let code = '';
  for (let i = 0; i < 28; i++) code += ALPHABET[randomInt(ALPHABET.length)];
  return code;
}

function householdDoc(hid: string) {
  return getFirestore().collection('households').doc(hid);
}

function attemptsDoc(uid: string) {
  return getFirestore().collection(INVITE_ATTEMPTS_COLLECTION).doc(uid);
}

interface SeededInvite {
  readonly hid: string;
  readonly inviteId: string;
  readonly code: string;
}

/**
 * Seeds a household with its owner and one invite, as Story 2.1 and 2.3
 * write them; [invite] overrides the invite's fields, [household] the
 * household's.
 */
async function seedInvite(
  options: { invite?: DocumentData; household?: DocumentData | null; code?: string; hid?: string } = {},
): Promise<SeededInvite> {
  const hid = options.hid ?? uuidv7();
  const inviteId = uuidv7();
  const code = options.code ?? newCode();
  const now = Timestamp.now();
  if (options.household !== null) {
    await householdDoc(hid).set({
      id: hid,
      name: HOUSEHOLD_NAME,
      owner_uid: OWNER,
      created_by: OWNER,
      created_at: now,
      deleted_at: null,
      schema_version: 1,
      ...options.household,
    });
  }
  await householdDoc(hid)
    .collection('invites')
    .doc(inviteId)
    .set({
      id: inviteId,
      code,
      role: 'editor',
      created_by: OWNER,
      created_at: now,
      server_updated_at: now,
      ...options.invite,
    });
  return { hid, inviteId, code };
}

async function documentsOf(hid: string, collection: string): Promise<DocumentData[]> {
  const snapshot = await householdDoc(hid).collection(collection).get();
  return snapshot.docs.map((doc) => ({ ...doc.data(), __id: doc.id }));
}

async function inviteOf(seeded: SeededInvite): Promise<DocumentData> {
  return (await householdDoc(seeded.hid).collection('invites').doc(seeded.inviteId).get()).data()!;
}

async function auditRowsOf(uid: string): Promise<DocumentData[]> {
  const snapshot = await getFirestore().collection(AUDIT_LOG_COLLECTION).where('uid', '==', uid).get();
  return snapshot.docs.map((doc) => doc.data());
}

function withoutId(data: DocumentData): DocumentData {
  const copy = { ...data };
  delete copy.__id;
  return copy;
}

function redeem(code: string, uid: string, join: boolean, name?: unknown): Promise<Answer> {
  return callRedeemInvite(request({ code, join }, uid, name)) as Promise<Answer>;
}

async function assertRejects(
  promise: Promise<unknown>,
  code: string,
  reason?: string,
): Promise<void> {
  await assert.rejects(promise, (error: Error & { code?: string; details?: unknown }) => {
    assert.equal(error.code, code);
    if (reason !== undefined) assert.deepEqual(error.details, { reason });
    return true;
  });
}

/** Expects that no member, membership or invite use was written. */
async function assertNotJoined(seeded: SeededInvite, uid: string): Promise<void> {
  assert.equal((await householdDoc(seeded.hid).collection('members').doc(uid).get()).exists, false);
  const memberships = await documentsOf(seeded.hid, 'memberships');
  assert.equal(memberships.filter((m) => m.uid === uid).length, 0);
  const invite = await inviteOf(seeded);
  assert.equal(invite.used_at, undefined);
  assert.equal(invite.used_by, undefined);
}

function assertNoSecrets(value: unknown, code: string): void {
  const text = JSON.stringify(value);
  for (const secret of [code, HOUSEHOLD_NAME, 'Lan']) {
    assert.ok(!text.includes(secret), `secret leaked: ${secret} in ${text}`);
  }
}

describe('redeemInvite', () => {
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

  describe('a valid invite', () => {
    it('join: false answers invited with the household and role, and writes nothing', async () => {
      const seeded = await seedInvite({ invite: { role: 'viewer' } });
      const uid = newUid();

      const answer = await redeem(seeded.code, uid, false, 'Lan');

      assert.deepEqual(answer, {
        status: 'invited',
        household_id: seeded.hid,
        household_name: HOUSEHOLD_NAME,
        role: 'viewer',
      });
      await assertNotJoined(seeded, uid);
      assert.equal((await attemptsDoc(uid).get()).exists, false);
      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, 1);
      assert.equal(rows[0]!.result, 'succeeded');
      assert.equal(rows[0]!.household_id, seeded.hid);
      assert.deepEqual(rows[0]!.target_ids, []);
    });

    it('join: true writes the member, the membership and the invite use, then answers joined', async () => {
      const seeded = await seedInvite();
      const uid = newUid();

      const answer = await redeem(seeded.code, uid, true, 'Lan');

      assert.deepEqual(answer, {
        status: 'joined',
        household_id: seeded.hid,
        household_name: HOUSEHOLD_NAME,
        role: 'editor',
      });

      const member = (await householdDoc(seeded.hid).collection('members').doc(uid).get()).data()!;
      assert.deepEqual(Object.keys(member).sort(), [
        'display_name',
        'is_child',
        'joined_at',
        'membership_id',
        'role',
        'server_updated_at',
        'status',
        'uid',
        'write_locked',
      ]);
      assert.equal(member.uid, uid);
      assert.equal(member.role, 'editor');
      assert.equal(member.status, 'active');
      assert.equal(member.write_locked, false);
      assert.equal(member.is_child, false);
      assert.equal(member.display_name, 'Lan');
      assert.ok(member.joined_at instanceof Timestamp);
      assert.ok(member.server_updated_at instanceof Timestamp);
      const membershipId = member.membership_id as string;
      assert.ok(uuidValidate(membershipId) && uuidVersion(membershipId) === 7);

      const membership = (await householdDoc(seeded.hid).collection('memberships').doc(membershipId).get()).data()!;
      assert.deepEqual(Object.keys(membership).sort(), ['created_at', 'id', 'server_updated_at', 'status', 'uid']);
      assert.equal(membership.id, membershipId);
      assert.equal(membership.uid, uid);
      assert.equal(membership.status, 'active');
      assert.ok(membership.created_at instanceof Timestamp);
      assert.ok(membership.server_updated_at instanceof Timestamp);

      const invite = await inviteOf(seeded);
      assert.ok(invite.used_at instanceof Timestamp);
      assert.equal(invite.used_by, uid);
      assert.ok(invite.server_updated_at instanceof Timestamp);
      assert.equal(invite.code, seeded.code);

      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, 1);
      const row = rows[0]!;
      assert.equal(row.command, 'redeemInvite');
      assert.equal(row.result, 'succeeded');
      assert.equal(row.household_id, seeded.hid);
      assert.deepEqual([...(row.target_ids as string[])].sort(), [uid, membershipId, seeded.inviteId].sort());
      assertNoSecrets(row, seeded.code);
      assertNoSecrets(logs, seeded.code);
      assert.equal(logs.length, 1);
      assert.equal(logs[0]!.message, 'command_succeeded');
    });

    it('sets display_name to null when the caller has no profile name', async () => {
      const seeded = await seedInvite();
      const uid = newUid();

      await redeem(seeded.code, uid, true);

      const member = await householdDoc(seeded.hid).collection('members').doc(uid).get();
      assert.equal(member.get('display_name'), null);
    });

    it('an invite just under 7 days old still works', async () => {
      const seeded = await seedInvite({
        invite: { created_at: Timestamp.fromMillis(Date.now() - INVITE_LIFETIME_MS + MINUTE) },
      });

      const answer = await redeem(seeded.code, newUid(), false);

      assert.equal(answer.status, 'invited');
    });
  });

  describe('an invite that cannot be used', () => {
    const cases: [string, () => DocumentData, string][] = [
      ['used', () => ({ used_at: Timestamp.now(), used_by: 'someone' }), 'used'],
      ['revoked', () => ({ revoked_at: Timestamp.now() }), 'revoked'],
      ['8 days old', () => ({ created_at: Timestamp.fromMillis(Date.now() - 8 * DAY) }), 'expired'],
      ['exactly 7 days old', () => ({ created_at: Timestamp.fromMillis(Date.now() - INVITE_LIFETIME_MS) }), 'expired'],
    ];

    for (const [label, fields, reason] of cases) {
      for (const join of [false, true]) {
        it(`${label} (join: ${join}) fails with failed-precondition ${reason}, writes nothing and counts nothing`, async () => {
          const seeded = await seedInvite({ invite: fields() });
          const uid = newUid();

          await assertRejects(redeem(seeded.code, uid, join), 'failed-precondition', reason);

          if (reason !== 'used') await assertNotJoined(seeded, uid);
          assert.equal((await householdDoc(seeded.hid).collection('members').doc(uid).get()).exists, false);
          assert.equal((await attemptsDoc(uid).get()).exists, false);
          const rows = await auditRowsOf(uid);
          assert.equal(rows.length, 1);
          assert.equal(rows[0]!.result, 'failed');
          assert.equal(rows[0]!.failure_code, 'failed-precondition');
          assert.deepEqual(rows[0]!.target_ids, []);
          assertNoSecrets(rows, seeded.code);
          assert.equal(logs.length, 1);
          assert.equal(logs[0]!.severity, 'WARNING');
          assert.equal(logs[0]!.message, 'command_failed');
        });
      }
    }

    it('used is told before revoked and expired', async () => {
      const seeded = await seedInvite({
        invite: {
          used_at: Timestamp.now(),
          used_by: 'someone',
          revoked_at: Timestamp.now(),
          created_at: Timestamp.fromMillis(Date.now() - 8 * DAY),
        },
      });
      await assertRejects(redeem(seeded.code, newUid(), true), 'failed-precondition', 'used');
    });
  });

  describe('a wrong code', () => {
    it('fails with not-found and counts the attempt in invite_attempts/{uid}', async () => {
      const uid = newUid();
      const code = newCode();

      await assertRejects(redeem(code, uid, false), 'not-found');

      const attempts = (await attemptsDoc(uid).get()).data()!;
      assert.deepEqual(Object.keys(attempts).sort(), ['failed_count', 'server_updated_at', 'uid', 'window_started_at']);
      assert.equal(attempts.uid, uid);
      assert.equal(attempts.failed_count, 1);
      assert.ok(attempts.window_started_at instanceof Timestamp);

      await assertRejects(redeem(newCode(), uid, true), 'not-found');
      assert.equal((await attemptsDoc(uid).get()).get('failed_count'), 2);

      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, 2);
      for (const row of rows) {
        assert.equal(row.result, 'failed');
        assert.equal(row.failure_code, 'not-found');
        assert.deepEqual(row.target_ids, [uid]);
        assert.ok(!('household_id' in row));
        assertNoSecrets(row, code);
      }
      assertNoSecrets(logs, code);
    });

    it(`the ${INVITE_ATTEMPT_LIMIT}th wrong code blocks the caller, even for a right code after it`, async () => {
      const uid = newUid();
      const seeded = await seedInvite();

      for (let i = 1; i < INVITE_ATTEMPT_LIMIT; i++) {
        await assertRejects(redeem(newCode(), uid, false), 'not-found');
      }
      assert.equal((await attemptsDoc(uid).get()).get('failed_count'), INVITE_ATTEMPT_LIMIT - 1);

      await assertRejects(redeem(newCode(), uid, false), 'resource-exhausted');

      const attempts = (await attemptsDoc(uid).get()).data()!;
      assert.equal(attempts.failed_count, 0);
      const blockedUntil = attempts.blocked_until as Timestamp;
      assert.ok(blockedUntil instanceof Timestamp);
      assert.ok(Math.abs(blockedUntil.toMillis() - (Date.now() + INVITE_BLOCK_MS)) < MINUTE);

      // Blocked: even the right code is refused, and nothing more is counted.
      await assertRejects(redeem(seeded.code, uid, true), 'resource-exhausted');
      await assertNotJoined(seeded, uid);
      const after = (await attemptsDoc(uid).get()).data()!;
      assert.equal(after.failed_count, 0);
      assert.ok((after.blocked_until as Timestamp).isEqual(blockedUntil));
      const rows = await auditRowsOf(uid);
      assert.equal(rows.length, INVITE_ATTEMPT_LIMIT + 1);
      assert.equal(rows.filter((row) => row.failure_code === 'resource-exhausted').length, 2);
    });

    it('a block that is over lets the caller try again', async () => {
      const uid = newUid();
      const seeded = await seedInvite();
      await attemptsDoc(uid).set({
        uid,
        failed_count: 0,
        window_started_at: Timestamp.fromMillis(Date.now() - 20 * MINUTE),
        blocked_until: Timestamp.fromMillis(Date.now() - MINUTE),
      });

      const answer = await redeem(seeded.code, uid, true);

      assert.equal(answer.status, 'joined');
    });

    it('a wrong code after a block that is over starts a new window', async () => {
      const uid = newUid();
      await attemptsDoc(uid).set({
        uid,
        failed_count: 0,
        window_started_at: Timestamp.fromMillis(Date.now() - 20 * MINUTE),
        blocked_until: Timestamp.fromMillis(Date.now() - MINUTE),
      });

      await assertRejects(redeem(newCode(), uid, false), 'not-found');

      const attempts = (await attemptsDoc(uid).get()).data()!;
      assert.equal(attempts.failed_count, 1);
      assert.equal(attempts.blocked_until, undefined);
    });

    it('an old window is counted again from zero', async () => {
      const uid = newUid();
      const old = Timestamp.fromMillis(Date.now() - INVITE_ATTEMPT_WINDOW_MS - MINUTE);
      await attemptsDoc(uid).set({ uid, failed_count: INVITE_ATTEMPT_LIMIT - 1, window_started_at: old });

      await assertRejects(redeem(newCode(), uid, false), 'not-found');

      const attempts = (await attemptsDoc(uid).get()).data()!;
      assert.equal(attempts.failed_count, 1);
      assert.ok((attempts.window_started_at as Timestamp).toMillis() > old.toMillis());
      assert.equal(attempts.blocked_until, undefined);
    });

    it('a window still open keeps its start', async () => {
      const uid = newUid();
      const start = Timestamp.fromMillis(Date.now() - 5 * MINUTE);
      await attemptsDoc(uid).set({ uid, failed_count: 2, window_started_at: start });

      await assertRejects(redeem(newCode(), uid, false), 'not-found');

      const attempts = (await attemptsDoc(uid).get()).data()!;
      assert.equal(attempts.failed_count, 3);
      assert.ok((attempts.window_started_at as Timestamp).isEqual(start));
    });

    for (const role of ['owner', 'admin', 1]) {
      it(`an invite with role ${String(role)} counts as wrong and joins nobody`, async () => {
        const seeded = await seedInvite({ invite: { role } });
        const uid = newUid();

        await assertRejects(redeem(seeded.code, uid, true), 'not-found');

        await assertNotJoined(seeded, uid);
        assert.equal((await attemptsDoc(uid).get()).get('failed_count'), 1);
      });
    }

    it('a code two households share counts as wrong', async () => {
      const code = newCode();
      const first = await seedInvite({ code });
      const second = await seedInvite({ code });
      const uid = newUid();

      await assertRejects(redeem(code, uid, true), 'not-found');

      await assertNotJoined(first, uid);
      await assertNotJoined(second, uid);
      assert.equal((await attemptsDoc(uid).get()).get('failed_count'), 1);
    });

    for (const [label, household] of [
      ['a deleted household', { deleted_at: Timestamp.now() }],
      ['a missing household', null],
    ] as const) {
      it(`an invite of ${label} counts as wrong`, async () => {
        const seeded = await seedInvite({ household });
        const uid = newUid();

        await assertRejects(redeem(seeded.code, uid, true), 'not-found');

        await assertNotJoined(seeded, uid);
        assert.equal((await attemptsDoc(uid).get()).get('failed_count'), 1);
      });
    }
  });

  describe('a member of the household', () => {
    it('an active member gets already_member with their role; nothing is written, even with a used invite', async () => {
      const seeded = await seedInvite({ invite: { used_at: Timestamp.now(), used_by: 'someone' } });
      const uid = newUid();
      const memberRef = householdDoc(seeded.hid).collection('members').doc(uid);
      await memberRef.set({ uid, role: 'viewer', status: 'active', membership_id: 'm-old', display_name: 'Lan' });

      for (const join of [false, true]) {
        const answer = await redeem(seeded.code, uid, join);
        assert.deepEqual(answer, {
          status: 'already_member',
          household_id: seeded.hid,
          household_name: HOUSEHOLD_NAME,
          role: 'viewer',
        });
      }

      const member = (await memberRef.get()).data()!;
      assert.equal(member.membership_id, 'm-old');
      assert.equal(member.server_updated_at, undefined);
      assert.equal((await documentsOf(seeded.hid, 'memberships')).length, 0);
      assert.equal((await inviteOf(seeded)).used_by, 'someone');
      for (const row of await auditRowsOf(uid)) assert.deepEqual(row.target_ids, []);
    });

    it('the owner using their own unused invite gets already_member and the invite stays unused', async () => {
      const seeded = await seedInvite();
      await householdDoc(seeded.hid)
        .collection('members')
        .doc(OWNER)
        .set({ uid: OWNER, role: 'owner', status: 'active', membership_id: 'm-owner' });

      const answer = await redeem(seeded.code, OWNER, true);

      assert.equal(answer.status, 'already_member');
      assert.equal(answer.role, 'owner');
      assert.equal((await inviteOf(seeded)).used_at, undefined);
    });

    it('someone who left joins again with a new membership_id and keeps display_name', async () => {
      const seeded = await seedInvite({ invite: { role: 'viewer' } });
      const uid = newUid();
      const memberRef = householdDoc(seeded.hid).collection('members').doc(uid);
      await memberRef.set({
        uid,
        role: 'editor',
        status: 'left',
        membership_id: 'm-old',
        write_locked: true,
        is_child: false,
        display_name: 'Lan cũ',
        accepts_private_transfers: true,
      });

      const answer = await redeem(seeded.code, uid, true, 'Lan mới');

      assert.equal(answer.status, 'joined');
      const member = (await memberRef.get()).data()!;
      assert.equal(member.status, 'active');
      assert.equal(member.role, 'viewer');
      assert.equal(member.write_locked, false);
      assert.equal(member.display_name, 'Lan cũ');
      assert.notEqual(member.membership_id, 'm-old');
      // A new join starts over: the old member's other fields are gone.
      assert.equal(member.accepts_private_transfers, undefined);
      // Story 6.6: the old membership_id is kept so old `pf:` transfers keep a name.
      assert.deepEqual(member.past_membership_ids, ['m-old']);
      const memberships = await documentsOf(seeded.hid, 'memberships');
      assert.deepEqual(
        memberships.map((m) => m.__id as string),
        [member.membership_id],
      );
      assert.equal(withoutId(memberships[0]!).uid, uid);
    });

    it('a second join back adds the last membership_id to past_membership_ids (Story 6.6)', async () => {
      const seeded = await seedInvite();
      const uid = newUid();
      const memberRef = householdDoc(seeded.hid).collection('members').doc(uid);
      await memberRef.set({
        uid,
        role: 'editor',
        status: 'removed',
        membership_id: 'm2',
        past_membership_ids: ['m1'],
        write_locked: true,
        is_child: false,
        display_name: 'Lan',
      });

      await redeem(seeded.code, uid, true);

      const member = (await memberRef.get()).data()!;
      assert.deepEqual(member.past_membership_ids, ['m1', 'm2']);
      assert.ok(!['m1', 'm2'].includes(member.membership_id as string));
    });

    it('a join back drops broken and repeated past_membership_ids (Story 6.6)', async () => {
      const seeded = await seedInvite();
      const uid = newUid();
      const memberRef = householdDoc(seeded.hid).collection('members').doc(uid);
      await memberRef.set({
        uid,
        role: 'editor',
        status: 'left',
        membership_id: 'm3',
        past_membership_ids: [1, '', 'm1', 'a/b', null, 'm1', 'm3', 'm2'],
        display_name: 'Lan',
      });

      await redeem(seeded.code, uid, true);

      const member = (await memberRef.get()).data()!;
      assert.deepEqual(member.past_membership_ids, ['m1', 'm2', 'm3']);
    });

    it('a join back with a past_membership_ids that is not a list keeps only the last membership_id (Story 6.6)', async () => {
      const seeded = await seedInvite();
      const uid = newUid();
      const memberRef = householdDoc(seeded.hid).collection('members').doc(uid);
      await memberRef.set({ uid, role: 'editor', status: 'left', membership_id: 'm1', past_membership_ids: 'x' });

      await redeem(seeded.code, uid, true);

      assert.deepEqual((await memberRef.get()).data()!.past_membership_ids, ['m1']);
    });

    it('a member document without a valid membership_id writes no past_membership_ids (Story 6.6)', async () => {
      const seeded = await seedInvite();
      const uid = newUid();
      const memberRef = householdDoc(seeded.hid).collection('members').doc(uid);
      await memberRef.set({ uid, role: 'editor', status: 'left', membership_id: 42, past_membership_ids: ['m1'] });

      await redeem(seeded.code, uid, true);

      assert.equal((await memberRef.get()).data()!.past_membership_ids, undefined);
    });
  });

  describe('two people using one invite at the same time', () => {
    it('lets exactly one join; the other finds it used', async () => {
      const seeded = await seedInvite();
      const first = newUid();
      const second = newUid();

      const results = await Promise.allSettled([redeem(seeded.code, first, true), redeem(seeded.code, second, true)]);

      const joined = results.filter((r) => r.status === 'fulfilled');
      const refused = results.filter((r) => r.status === 'rejected');
      assert.equal(joined.length, 1);
      assert.equal(refused.length, 1);
      assert.equal((joined[0] as PromiseFulfilledResult<Answer>).value.status, 'joined');
      const error = (refused[0] as PromiseRejectedResult).reason as { code?: string; details?: unknown };
      assert.equal(error.code, 'failed-precondition');
      assert.deepEqual(error.details, { reason: 'used' });

      const members = await documentsOf(seeded.hid, 'members');
      assert.equal(members.length, 1);
      assert.equal((await inviteOf(seeded)).used_by, members[0]!.uid);
      assert.equal((await documentsOf(seeded.hid, 'memberships')).length, 1);
    });
  });

  describe('wrong data', () => {
    const code = newCode();
    const cases: [string, unknown][] = [
      ['a code in lower case', { code: code.toLowerCase(), join: false }],
      ['a code with dashes', { code: `${code.slice(0, 4)}-${code.slice(4)}`, join: false }],
      ['a code of 27 characters', { code: code.slice(1), join: false }],
      ['a code of 29 characters', { code: `${code}A`, join: false }],
      ['a code with U', { code: `U${code.slice(1)}`, join: false }],
      ['a code that is not a string', { code: 42, join: false }],
      ['join as a string', { code, join: 'true' }],
      ['a missing key', { code }],
      ['an extra key', { code, join: true, role: 'owner' }],
      ['an array', [{ code, join: true }]],
      ['no data', null],
    ];

    for (const [label, data] of cases) {
      it(`refuses ${label} with invalid-argument and counts nothing`, async () => {
        const uid = newUid();

        await assert.rejects(callRedeemInvite(request(data, uid)), {
          code: 'invalid-argument',
          message: 'Invalid invite request.',
        });

        assert.equal((await attemptsDoc(uid).get()).exists, false);
        const rows = await auditRowsOf(uid);
        assert.equal(rows.length, 1);
        assert.equal(rows[0]!.failure_code, 'invalid-argument');
        assertNoSecrets(rows, code);
      });
    }

    it('parseRedeemInviteRequest returns the typed request', () => {
      assert.deepEqual(parseRedeemInviteRequest({ code, join: true }), { code, join: true });
    });

    it('never puts the code into the error message', () => {
      assert.throws(
        () => parseRedeemInviteRequest({ code: code.toLowerCase(), join: false }),
        (error: Error) => !error.message.toUpperCase().includes(code),
      );
    });
  });

  describe('caller not signed in', () => {
    it('fails with unauthenticated and writes nothing', async () => {
      const seeded = await seedInvite();

      await assert.rejects(callRedeemInvite(request({ code: seeded.code, join: true })), { code: 'unauthenticated' });

      assert.equal((await documentsOf(seeded.hid, 'members')).length, 0);
      assert.equal((await inviteOf(seeded)).used_at, undefined);
    });
  });
});
