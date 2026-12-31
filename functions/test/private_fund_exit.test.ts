// Story 6.6 on the Firestore and Auth Emulators: when a membership ends
// (`leaveHousehold`, `removeMember`, `deleteAccount` with its job), the
// private zone is deleted for good, while a transfer between the shared book
// and the private fund (`pf:{membership_id}`) and its edit history stay in
// the shared book unchanged, and `members/{uid}` stays so others still see
// "Tài khoản riêng của <tên>". Every test seeds its own household and uids
// (support/members.ts).
import { PROJECT_ID, requireFirestoreEmulator } from './support/emulator.ts';

import assert from 'node:assert/strict';
import { after, afterEach, before, beforeEach, describe, it, mock } from 'node:test';

import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { Timestamp, type DocumentData, type DocumentReference } from 'firebase-admin/firestore';
import functionsTest from 'firebase-functions-test';
import { v7 as uuidv7 } from 'uuid';

import { commandLog } from '../src/command/logger.ts';
import { deleteAccount, FORMER_MEMBER_NAME } from '../src/commands/delete_account.ts';
import { leaveHousehold } from '../src/commands/leave_household.ts';
import { removeMember } from '../src/commands/remove_member.ts';
import {
  householdDoc,
  memberOf,
  privateZoneDocs,
  request,
  seedHousehold,
  seedPrivateZone,
  type SeededHousehold,
} from './support/members.ts';

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callLeave = testEnv.wrap(leaveHousehold);
const callRemove = testEnv.wrap(removeMember);
const callDelete = testEnv.wrap(deleteAccount);

/** The shared-book documents of a transfer into the member's private fund. */
interface SharedTransfer {
  readonly transfer: DocumentReference;
  readonly history: DocumentReference;
}

/**
 * Seeds, in the shared book of [seeded], a transfer from a shared account
 * into `pf:{membership_id}` of [member] and one `history` entry of it.
 */
async function seedSharedTransfer(seeded: SeededHousehold, member: string): Promise<SharedTransfer> {
  const hid = seeded.hid;
  const membershipId = seeded.membershipIds[member]!;
  const accountId = uuidv7();
  const transactionId = uuidv7();
  const now = Timestamp.now();
  const transfer = householdDoc(hid).collection('transactions').doc(transactionId);
  await transfer.set({
    id: transactionId,
    kind: 'transfer',
    account_id: accountId,
    to_account_id: `pf:${membershipId}`,
    amount: 500000,
    currency: 'VND',
    occurred_on: '2026-12-01',
    occurred_at: now,
    created_by: seeded.uids.owner!,
    created_at: now,
    edited_at: now,
    deleted_at: null,
    write_op: 'create',
    schema_version: 1,
  });
  const historyId = uuidv7();
  const history = householdDoc(hid).collection('history').doc(historyId);
  await history.set({
    id: historyId,
    transaction_id: transactionId,
    action: 'create',
    after: { account_id: accountId, to_account_id: `pf:${membershipId}`, amount: 500000 },
    created_by: seeded.uids.owner!,
    created_at: now,
  });
  return { transfer, history };
}

async function dataOf(refs: SharedTransfer): Promise<[DocumentData | undefined, DocumentData | undefined]> {
  return [(await refs.transfer.get()).data(), (await refs.history.get()).data()];
}

describe('Story 6.6: a private fund when the membership ends', () => {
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

  after(() => {
    testEnv.cleanup();
  });

  /**
   * Seeds a household where member `lan` (an editor) has a private zone with
   * data and a transfer into it in the shared book; [end] ends her
   * membership; then checks the zone is gone and the shared book is not.
   */
  async function check(
    end: (seeded: SeededHousehold) => Promise<unknown>,
    expected: { readonly status: string; readonly displayName?: string },
    lanUid?: string,
  ): Promise<void> {
    const seeded = await seedHousehold({
      owner: { role: 'owner' },
      lan: { role: 'editor', ...(lanUid === undefined ? {} : { uid: lanUid }) },
    });
    const lan = seeded.uids.lan!;
    const membershipId = seeded.membershipIds.lan!;
    const zone = await seedPrivateZone(seeded.hid, membershipId);
    assert.ok(zone.length > 1);
    const shared = await seedSharedTransfer(seeded, 'lan');
    const before = await dataOf(shared);
    const nameBefore = (await memberOf(seeded.hid, lan))!.display_name as string;

    await end(seeded);

    assert.deepEqual(await privateZoneDocs(seeded.hid, membershipId), []);
    assert.deepEqual(await dataOf(shared), before);
    const member = (await memberOf(seeded.hid, lan))!;
    assert.equal(member.status, expected.status);
    assert.equal(member.membership_id, membershipId);
    assert.equal(member.display_name, expected.displayName ?? nameBefore);
  }

  it('leaveHousehold: the zone is gone, the shared transfer and its history stay', async () => {
    await check((seeded) => callLeave(request({ household_id: seeded.hid }, seeded.uids.lan)), {
      status: 'left',
    });
  });

  it('removeMember: the zone is gone, the shared transfer and its history stay', async () => {
    await check(
      (seeded) =>
        callRemove(request({ household_id: seeded.hid, member_uid: seeded.uids.lan! }, seeded.uids.owner)),
      { status: 'removed' },
    );
  });

  it('deleteAccount (with its job): the zone is gone, the shared book stays, the name is "Thành viên cũ"', async () => {
    const lan = `lan-${uuidv7()}`;
    await getAuth().createUser({ uid: lan });
    const authTime = Math.floor(Date.now() / 1000) - 60;
    await check(
      () => callDelete(request({ new_owners: {} }, lan, { authTime })),
      { status: 'left', displayName: FORMER_MEMBER_NAME },
      lan,
    );
  });
});
