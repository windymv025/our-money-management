// Tests of `createMcpToken` and `revokeMcpToken` (Story 14.1) and of the
// revocation the member and household Commands do, on the Firestore
// Emulator, called through firebase-functions-test like the other Command
// tests. Every test seeds its own household and uids (support/members.ts).
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp, type DocumentData } from 'firebase-admin/firestore';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { commandLog, type CommandLogEntry } from '../src/command/logger.ts';
import { deleteAccount } from '../src/commands/delete_account.ts';
import { deleteHousehold } from '../src/commands/delete_household.ts';
import { leaveHousehold } from '../src/commands/leave_household.ts';
import { hashMcpToken, MCP_TOKENS_COLLECTION } from '../src/commands/mcp_token_store.ts';
import {
  createMcpToken,
  listMcpTokens,
  MAX_LIVE_TOKENS,
  MCP_DISABLED_DETAILS,
  parseCreateMcpTokenRequest,
  parseRevokeMcpTokenRequest,
  revokeMcpToken,
} from '../src/commands/mcp_tokens.ts';
import { removeMember } from '../src/commands/remove_member.ts';
import {
  assertNoNames,
  auditRowsOf,
  householdDoc,
  request,
  seedHousehold,
  type SeededHousehold,
} from './support/members.ts';

const PEPPER = 'test-pepper-for-mcp-tokens';
process.env.MCP_TOKEN_PEPPER = PEPPER;

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callCreate = testEnv.wrap(createMcpToken);
const callRevoke = testEnv.wrap(revokeMcpToken);
const callList = testEnv.wrap(listMcpTokens);
const callLeave = testEnv.wrap(leaveHousehold);
const callRemove = testEnv.wrap(removeMember);
const callDeleteHousehold = testEnv.wrap(deleteHousehold);
const callDeleteAccount = testEnv.wrap(deleteAccount);

let logs: CommandLogEntry[] = [];

interface CreateResponse {
  token_id: string;
  token: string;
  expires_at: string;
}

function minutesAgo(minutes: number): number {
  return Math.floor(Date.now() / 1000) - minutes * 60;
}

function body(hid: string, overrides: Record<string, unknown> = {}): Record<string, unknown> {
  return { household_id: hid, label: 'Claude trên laptop', expires_in_days: 90, ...overrides };
}

async function setIntegrations(hid: string, enabled: boolean | undefined): Promise<void> {
  const ref = householdDoc(hid).collection('settings').doc('integrations');
  if (enabled === undefined) await ref.delete();
  else await ref.set({ mcp_enabled: enabled });
}

async function setConsent(uid: string, accepted = true, policyVersion = 1): Promise<void> {
  const id = uuidv7();
  await getFirestore().collection('consents').doc(id).set({
    id,
    uid,
    purpose: 'mcp',
    accepted,
    policy_version: policyVersion,
    server_time: Timestamp.now(),
  });
}

/** A household with AI connections on and a consenting owner, editor and viewer. */
async function seedReady(): Promise<SeededHousehold> {
  const seeded = await seedHousehold({
    owner: { role: 'owner' },
    editor: { role: 'editor' },
    locked: { role: 'editor', writeLocked: true },
    viewer: { role: 'viewer' },
  });
  await setIntegrations(seeded.hid, true);
  for (const uid of Object.values(seeded.uids)) await setConsent(uid);
  return seeded;
}

function create(seeded: SeededHousehold, caller: string, overrides: Record<string, unknown> = {}): Promise<unknown> {
  return callCreate(request(body(seeded.hid, overrides), caller));
}

async function tokenDocs(filter: { uid?: string; hid?: string }): Promise<DocumentData[]> {
  let query = getFirestore().collection(MCP_TOKENS_COLLECTION) as FirebaseFirestore.Query;
  if (filter.uid !== undefined) query = query.where('uid', '==', filter.uid);
  if (filter.hid !== undefined) query = query.where('hid', '==', filter.hid);
  return (await query.get()).docs.map((doc) => doc.data());
}

async function createdBy(seeded: SeededHousehold, caller: string): Promise<CreateResponse> {
  return (await create(seeded, caller)) as CreateResponse;
}

describe('createMcpToken', () => {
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

  describe('a valid call', () => {
    it('stores only the HMAC and returns the token once', async () => {
      const seeded = await seedReady();
      const caller = seeded.uids.editor!;

      const response = (await create(seeded, caller)) as CreateResponse;

      assert.match(response.token, /^om_pat_[A-Za-z0-9_-]{43}$/);
      const docs = await tokenDocs({ uid: caller });
      assert.equal(docs.length, 1);
      const stored = docs[0]!;
      assert.equal(stored.id, response.token_id);
      assert.equal(stored.token_hash, hashMcpToken(response.token, PEPPER));
      assert.equal(stored.uid, caller);
      assert.equal(stored.hid, seeded.hid);
      assert.equal(stored.membership_id, seeded.membershipIds.editor);
      assert.equal(stored.label, 'Claude trên laptop');
      assert.equal(stored.last_used_at, null);
      assert.equal(stored.revoked_at, null);
      assert.ok(stored.server_updated_at instanceof Timestamp);
      const lifetimeDays =
        ((stored.expires_at as Timestamp).toMillis() - (stored.created_at as Timestamp).toMillis()) / 86_400_000;
      assert.equal(Math.round(lifetimeDays), 90);
      assert.equal(new Date(response.expires_at).getTime(), (stored.expires_at as Timestamp).toMillis());
      assert.ok(!JSON.stringify(stored).includes(response.token));
    });

    it('offers 30, 90 and 365 days, and trims the label', async () => {
      const seeded = await seedReady();
      const caller = seeded.uids.owner!;
      for (const days of [30, 365]) {
        const response = (await create(seeded, caller, { expires_in_days: days, label: '  Máy bàn  ' })) as CreateResponse;
        const stored = (await tokenDocs({ uid: caller })).find((doc) => doc.id === response.token_id)!;
        assert.equal(stored.label, 'Máy bàn');
        const lifetime = ((stored.expires_at as Timestamp).toMillis() - (stored.created_at as Timestamp).toMillis()) / 86_400_000;
        assert.equal(Math.round(lifetime), days);
      }
    });

    it('works for a viewer and a locked editor too', async () => {
      const seeded = await seedReady();
      await createdBy(seeded, seeded.uids.viewer!);
      await createdBy(seeded, seeded.uids.locked!);
    });

    it('gives every call a different token', async () => {
      const seeded = await seedReady();
      const first = await createdBy(seeded, seeded.uids.owner!);
      const second = await createdBy(seeded, seeded.uids.owner!);
      assert.notEqual(first.token, second.token);
      assert.notEqual(first.token_id, second.token_id);
    });

    it('audits the call without the token, the label or any name, and logs without them', async () => {
      const seeded = await seedReady();
      const caller = seeded.uids.owner!;

      const response = await createdBy(seeded, caller);

      const rows = await auditRowsOf(caller);
      assert.equal(rows.length, 1);
      assert.equal(rows[0]!.command, 'createMcpToken');
      assert.equal(rows[0]!.result, 'succeeded');
      assert.equal(rows[0]!.household_id, seeded.hid);
      assert.deepEqual(rows[0]!.target_ids, [response.token_id]);
      for (const value of [rows, logs]) {
        assert.ok(!JSON.stringify(value).includes(response.token));
        assert.ok(!JSON.stringify(value).includes('Claude trên laptop'));
        assertNoNames(value);
      }
    });
  });

  describe('a refused call', () => {
    async function assertRefused(call: () => Promise<unknown>, code: string, caller: string): Promise<void> {
      await assert.rejects(call(), { code });
      assert.deepEqual(await tokenDocs({ uid: caller }), []);
    }

    it('a missing consent is not the "AI off" refusal', async () => {
      const seeded = await seedHousehold({ owner: { role: 'owner' } });
      await setIntegrations(seeded.hid, true);
      await assert.rejects(create(seeded, seeded.uids.owner!), (error: { code: string; details?: unknown }) => {
        return error.code === 'failed-precondition' && error.details !== MCP_DISABLED_DETAILS;
      });
    });

    it('binds the pepper secret to the function, and only that function', () => {
      const secrets = (command: unknown): unknown =>
        (command as { __endpoint: { secretEnvironmentVariables?: { key: string }[] } }).__endpoint
          .secretEnvironmentVariables?.map((secret) => secret.key);
      assert.deepEqual(secrets(createMcpToken), ['MCP_TOKEN_PEPPER']);
      assert.equal(secrets(revokeMcpToken), undefined);
    });

    it('refuses a caller who is not signed in', async () => {
      const seeded = await seedReady();
      await assert.rejects(callCreate(request(body(seeded.hid))), { code: 'unauthenticated' });
    });

    it('refuses a caller who is not an active member', async () => {
      const seeded = await seedReady();
      const stranger = `stranger-${uuidv7()}`;
      await setConsent(stranger);
      await assertRefused(() => create(seeded, stranger), 'permission-denied', stranger);
      const left = await seedHousehold({ owner: { role: 'owner' }, gone: { role: 'editor', status: 'left' } });
      await setIntegrations(left.hid, true);
      await setConsent(left.uids.gone!);
      await assertRefused(() => create(left, left.uids.gone!), 'permission-denied', left.uids.gone!);
    });

    it('refuses while the owner has AI connections off or never set them', async () => {
      const seeded = await seedReady();
      const caller = seeded.uids.editor!;
      await setIntegrations(seeded.hid, false);
      await assertRefused(() => create(seeded, caller), 'failed-precondition', caller);
      await setIntegrations(seeded.hid, undefined);
      await assertRefused(() => create(seeded, caller), 'failed-precondition', caller);
      // The app tells this refusal from a missing consent by its details.
      await assert.rejects(create(seeded, caller), { details: MCP_DISABLED_DETAILS });
    });

    it('refuses without an accepted mcp consent for the current terms', async () => {
      const seeded = await seedReady();
      const none = `none-${uuidv7()}`;
      const withdrawn = `withdrawn-${uuidv7()}`;
      const old = `old-${uuidv7()}`;
      const other = `other-${uuidv7()}`;
      const hid = seeded.hid;
      const db = getFirestore();
      for (const uid of [none, withdrawn, old, other]) {
        await db.collection('households').doc(hid).collection('members').doc(uid).set({
          uid,
          role: 'viewer',
          status: 'active',
          membership_id: `m-${uid}`,
          write_locked: false,
        });
      }
      await setConsent(withdrawn, true);
      await new Promise((resolve) => setTimeout(resolve, 5));
      await setConsent(withdrawn, false);
      await setConsent(old, true, 0);
      await db.collection('consents').doc(uuidv7()).set({
        uid: other,
        purpose: 'analytics',
        accepted: true,
        policy_version: 1,
        server_time: Timestamp.now(),
      });
      for (const uid of [none, withdrawn, old, other]) {
        await assertRefused(() => callCreate(request(body(hid), uid)), 'failed-precondition', uid);
      }
    });

    it('refuses the sixth live token but not when the others were revoked or expired', async () => {
      const seeded = await seedReady();
      const caller = seeded.uids.owner!;
      const created: CreateResponse[] = [];
      for (let index = 0; index < MAX_LIVE_TOKENS; index++) created.push(await createdBy(seeded, caller));
      await assert.rejects(create(seeded, caller), { code: 'resource-exhausted' });
      assert.equal((await tokenDocs({ uid: caller })).length, MAX_LIVE_TOKENS);
      // Another member's tokens do not count.
      await createdBy(seeded, seeded.uids.editor!);

      await callRevoke(request({ token_id: created[0]!.token_id }, caller));
      await getFirestore()
        .collection(MCP_TOKENS_COLLECTION)
        .doc(created[1]!.token_id)
        .update({ expires_at: Timestamp.fromMillis(Date.now() - 1000) });
      await createdBy(seeded, caller);
      await createdBy(seeded, caller);
      await assert.rejects(create(seeded, caller), { code: 'resource-exhausted' });
    });

    it('refuses an invalid request without echoing it', async () => {
      const seeded = await seedReady();
      const caller = seeded.uids.owner!;
      for (const bad of [
        body(seeded.hid, { expires_in_days: 60 }),
        body(seeded.hid, { expires_in_days: '90' }),
        body(seeded.hid, { label: '' }),
        body(seeded.hid, { label: '   ' }),
        body(seeded.hid, { label: 'a'.repeat(51) }),
        body(seeded.hid, { label: 5 }),
        body('not-a-uuid'),
        body(seeded.hid, { extra: 1 }),
        { household_id: seeded.hid, label: 'x' },
        null,
      ]) {
        await assert.rejects(callCreate(request(bad, caller)), { code: 'invalid-argument' });
      }
      assert.deepEqual(await tokenDocs({ uid: caller }), []);
      assert.throws(
        () => parseCreateMcpTokenRequest(body(seeded.hid, { label: 'secret'.repeat(20) })),
        (error: Error) => !error.message.includes('secret'),
      );
    });

    it('accepts 50 characters, counting code points', () => {
      const parsed = parseCreateMcpTokenRequest(body(uuidv7(), { label: '😀'.repeat(50) }));
      assert.equal([...parsed.label].length, 50);
    });
  });
});

describe('revokeMcpToken', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
  });

  beforeEach(() => {
    mock.method(commandLog, 'write', () => {});
  });

  afterEach(() => {
    mock.restoreAll();
  });

  it('sets revoked_at on the caller’s token and audits only its ID', async () => {
    const seeded = await seedReady();
    const caller = seeded.uids.owner!;
    const { token_id: tokenId, token } = await createdBy(seeded, caller);

    await callRevoke(request({ token_id: tokenId }, caller));

    const stored = (await getFirestore().collection(MCP_TOKENS_COLLECTION).doc(tokenId).get()).data()!;
    assert.ok(stored.revoked_at instanceof Timestamp);
    assert.ok(stored.server_updated_at instanceof Timestamp);
    const rows = (await auditRowsOf(caller)).filter((row) => row.command === 'revokeMcpToken');
    assert.equal(rows.length, 1);
    assert.equal(rows[0]!.result, 'succeeded');
    assert.equal(rows[0]!.household_id, seeded.hid);
    assert.deepEqual(rows[0]!.target_ids, [tokenId]);
    assert.ok(!JSON.stringify(rows).includes(token));
  });

  it('succeeds again without changing a token that is already revoked', async () => {
    const seeded = await seedReady();
    const caller = seeded.uids.owner!;
    const { token_id: tokenId } = await createdBy(seeded, caller);
    await callRevoke(request({ token_id: tokenId }, caller));
    const ref = getFirestore().collection(MCP_TOKENS_COLLECTION).doc(tokenId);
    const first = (await ref.get()).data()!.revoked_at as Timestamp;

    await callRevoke(request({ token_id: tokenId }, caller));

    assert.deepEqual((await ref.get()).data()!.revoked_at, first);
  });

  it('does not find a token of someone else, even the household owner’s', async () => {
    const seeded = await seedReady();
    const { token_id: tokenId } = await createdBy(seeded, seeded.uids.editor!);
    for (const uid of [seeded.uids.owner!, `stranger-${uuidv7()}`]) {
      await assert.rejects(callRevoke(request({ token_id: tokenId }, uid)), { code: 'not-found' });
    }
    const stored = (await getFirestore().collection(MCP_TOKENS_COLLECTION).doc(tokenId).get()).data()!;
    assert.equal(stored.revoked_at, null);
    await assert.rejects(callRevoke(request({ token_id: uuidv7() }, seeded.uids.owner)), { code: 'not-found' });
  });

  it('refuses a caller who is not signed in and an invalid request', async () => {
    await assert.rejects(callRevoke(request({ token_id: uuidv7() })), { code: 'unauthenticated' });
    for (const bad of [{}, { token_id: 'x' }, { token_id: uuidv7(), extra: 1 }, null]) {
      await assert.rejects(callRevoke(request(bad, 'someone')), { code: 'invalid-argument' });
    }
    assert.throws(() => parseRevokeMcpTokenRequest({ token_id: 5 }), { code: 'invalid-argument' });
  });
});

describe('the Commands that end a membership, an account or a household revoke the tokens', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
  });

  beforeEach(() => {
    mock.method(commandLog, 'write', () => {});
  });

  afterEach(() => {
    mock.restoreAll();
  });

  async function revokedOf(filter: { uid?: string; hid?: string }): Promise<boolean[]> {
    return (await tokenDocs(filter)).map((doc) => doc.revoked_at !== null && doc.revoked_at !== undefined);
  }

  it('leaveHousehold revokes the leaver’s tokens of that household only', async () => {
    const seeded = await seedReady();
    const other = await seedHousehold({ owner: { role: 'owner' }, editor: { role: 'editor', uid: seeded.uids.editor! } });
    await setIntegrations(other.hid, true);
    const editor = seeded.uids.editor!;
    await createdBy(seeded, editor);
    await createdBy(seeded, editor);
    await createdBy(other, editor);
    await createdBy(seeded, seeded.uids.viewer!);

    await callLeave(request({ household_id: seeded.hid }, editor));

    assert.deepEqual(await revokedOf({ uid: editor, hid: seeded.hid }), [true, true]);
    assert.deepEqual(await revokedOf({ uid: editor, hid: other.hid }), [false]);
    assert.deepEqual(await revokedOf({ uid: seeded.uids.viewer!, hid: seeded.hid }), [false]);
  });

  it('removeMember revokes the removed member’s tokens', async () => {
    const seeded = await seedReady();
    const viewer = seeded.uids.viewer!;
    await createdBy(seeded, viewer);
    await createdBy(seeded, seeded.uids.editor!);

    await callRemove(request({ household_id: seeded.hid, member_uid: viewer }, seeded.uids.owner));

    assert.deepEqual(await revokedOf({ uid: viewer }), [true]);
    assert.deepEqual(await revokedOf({ uid: seeded.uids.editor! }), [false]);
  });

  it('deleteHousehold revokes the tokens of every member', async () => {
    const seeded = await seedReady();
    await createdBy(seeded, seeded.uids.owner!);
    await createdBy(seeded, seeded.uids.editor!);

    await callDeleteHousehold(
      request({ household_id: seeded.hid }, seeded.uids.owner, { authTime: minutesAgo(1) }),
    );

    assert.deepEqual(await revokedOf({ hid: seeded.hid }), [true, true]);
  });

  it('deleteAccount revokes every token of the user, in every household', async () => {
    const me = `me-${uuidv7()}`;
    await getAuth().createUser({ uid: me });
    const alone = await seedHousehold({ owner: { role: 'owner', uid: me } });
    const shared = await seedHousehold({ owner: { role: 'owner' }, me: { role: 'editor', uid: me } });
    for (const seeded of [alone, shared]) await setIntegrations(seeded.hid, true);
    await setConsent(me);
    await createdBy(alone, me);
    await createdBy(shared, me);
    await setConsent(shared.uids.owner!);
    await createdBy(shared, shared.uids.owner!);

    await callDeleteAccount(request({ new_owners: {} }, me, { authTime: minutesAgo(1) }));

    assert.deepEqual(await revokedOf({ uid: me }), [true, true]);
    assert.deepEqual(await revokedOf({ uid: shared.uids.owner! }), [false]);
  });
});

describe('listMcpTokens', () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
  });

  beforeEach(() => {
    mock.method(commandLog, 'write', () => {});
  });

  afterEach(() => {
    mock.restoreAll();
  });

  it('lists the caller’s live tokens of the household, newest first, without secrets', async () => {
    const seeded = await seedReady();
    const caller = seeded.uids.owner!;
    const first = await createdBy(seeded, caller);
    await new Promise((resolve) => setTimeout(resolve, 5));
    const second = await createdBy(seeded, caller);
    const revoked = await createdBy(seeded, caller);
    await callRevoke(request({ token_id: revoked.token_id }, caller));
    const expired = await createdBy(seeded, caller);
    await getFirestore()
      .collection(MCP_TOKENS_COLLECTION)
      .doc(expired.token_id)
      .update({ expires_at: Timestamp.fromMillis(Date.now() - 1000) });
    await createdBy(seeded, seeded.uids.editor!);

    const response = (await callList(request({ household_id: seeded.hid }, caller))) as unknown as {
      tokens: Record<string, unknown>[];
    };

    assert.deepEqual(
      response.tokens.map((token) => token.token_id),
      [second.token_id, first.token_id],
    );
    for (const token of response.tokens) {
      assert.deepEqual(Object.keys(token).sort(), ['created_at', 'expires_at', 'kind', 'label', 'last_used_at', 'token_id']);
      assert.equal(token.kind, 'token');
      assert.equal(token.label, 'Claude trên laptop');
      assert.equal(token.last_used_at, null);
    }
    assert.ok(!JSON.stringify(response).includes('om_pat_'));
    assert.ok(!JSON.stringify(response).includes('token_hash'));
  });

  it('lists nothing for another household and refuses a bad or unsigned request', async () => {
    const seeded = await seedReady();
    await createdBy(seeded, seeded.uids.owner!);
    const other = await seedReady();
    const empty = (await callList(request({ household_id: other.hid }, seeded.uids.owner))) as { tokens: unknown[] };
    assert.deepEqual(empty.tokens, []);
    await assert.rejects(callList(request({ household_id: seeded.hid })), { code: 'unauthenticated' });
    for (const bad of [{}, { household_id: 'x' }, { household_id: seeded.hid, extra: 1 }, null]) {
      await assert.rejects(callList(request(bad, seeded.uids.owner)), { code: 'invalid-argument' });
    }
  });
});
