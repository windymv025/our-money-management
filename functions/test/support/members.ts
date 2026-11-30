// Seeds households and members on the Firestore Emulator for the tests of
// the member Commands (`changeRole`, `transferOwnership`, Story 2.6), as
// `createHousehold` and `redeemInvite` write them. Every call makes its own
// household and uids, since `node --test` runs the test files in parallel
// against the same Emulator.
import { getFirestore, Timestamp, type DocumentData } from 'firebase-admin/firestore';
import type { CallableRequest } from 'firebase-functions/https';
import { v7 as uuidv7 } from 'uuid';

import { AUDIT_LOG_COLLECTION } from '../../src/command/audit_log.ts';

/** The household name the seeds use: it must never reach an audit row or a log. */
export const SEED_HOUSEHOLD_NAME = 'Nhà Minh';

/** The display names the seeds give, for the same check. */
export const SEED_NAMES = ['Minh', 'Lan', 'Hùng', 'Mai'] as const;

/** A request of a caller signed in as [uid], or not signed in without one. */
export function request(data: unknown, uid?: string): CallableRequest {
  const auth = uid === undefined ? undefined : { uid, token: { uid }, rawToken: 'test-token' };
  return { data, auth, rawRequest: {}, acceptsStreaming: false } as unknown as CallableRequest;
}

export function householdDoc(hid: string) {
  return getFirestore().collection('households').doc(hid);
}

export function memberDoc(hid: string, uid: string) {
  return householdDoc(hid).collection('members').doc(uid);
}

/** One member to seed: role, status and `write_locked`. */
export interface SeedMember {
  readonly role: string;
  readonly status?: string;
  readonly writeLocked?: boolean;
}

/** A seeded household: its ID and the uid of each member by name. */
export interface SeededHousehold {
  readonly hid: string;
  readonly uids: Readonly<Record<string, string>>;
}

/**
 * Seeds a household whose owner is the member named `owner` (its
 * `owner_uid`), with [members] by name; [household] overrides the
 * household's fields.
 */
export async function seedHousehold(
  members: Readonly<Record<string, SeedMember>>,
  household: DocumentData = {},
): Promise<SeededHousehold> {
  const hid = uuidv7();
  const uids: Record<string, string> = {};
  for (const name of Object.keys(members)) uids[name] = `${name}-${uuidv7()}`;
  const now = Timestamp.now();
  await householdDoc(hid).set({
    id: hid,
    name: SEED_HOUSEHOLD_NAME,
    owner_uid: uids.owner ?? 'nobody',
    created_by: uids.owner ?? 'nobody',
    created_at: now,
    deleted_at: null,
    schema_version: 1,
    ...household,
  });
  let index = 0;
  for (const [name, member] of Object.entries(members)) {
    const uid = uids[name]!;
    await memberDoc(hid, uid).set({
      uid,
      role: member.role,
      status: member.status ?? 'active',
      membership_id: uuidv7(),
      write_locked: member.writeLocked ?? false,
      is_child: false,
      display_name: SEED_NAMES[index % SEED_NAMES.length],
      joined_at: now,
    });
    index++;
  }
  return { hid, uids };
}

/** The data of `members/{uid}` of household [hid]. */
export async function memberOf(hid: string, uid: string): Promise<DocumentData | undefined> {
  return (await memberDoc(hid, uid).get()).data();
}

/** The update time of `members/{uid}` of household [hid], to tell whether it was written. */
export async function memberVersion(hid: string, uid: string): Promise<string | undefined> {
  return (await memberDoc(hid, uid).get()).updateTime?.toDate().toISOString();
}

/** A copy of [data] without [keys]. */
export function without(data: DocumentData, ...keys: string[]): DocumentData {
  const copy = { ...data };
  for (const key of keys) delete copy[key];
  return copy;
}

/** Every audit row of the caller [uid]. */
export async function auditRowsOf(uid: string): Promise<DocumentData[]> {
  const snapshot = await getFirestore().collection(AUDIT_LOG_COLLECTION).where('uid', '==', uid).get();
  return snapshot.docs.map((doc) => doc.data());
}

/** Fails when [value], as JSON, holds the household name or a member's name. */
export function assertNoNames(value: unknown): void {
  const text = JSON.stringify(value);
  for (const name of [SEED_HOUSEHOLD_NAME, ...SEED_NAMES]) {
    if (text.includes(name)) throw new Error(`name leaked: ${name} in ${text}`);
  }
}
