// Seeds households and members on the Firestore Emulator for the tests of
// the member Commands (`changeRole`, `transferOwnership`, Story 2.6;
// `removeMember`, `leaveHousehold`, Story 2.7), as `createHousehold` and
// `redeemInvite` write them. Every call makes its own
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

/** Options of [request]. */
export interface RequestOptions {
  /** `auth_time` of the ID token, in seconds; none when unset. */
  readonly authTime?: number;
}

/**
 * A request of a caller signed in as [uid], or not signed in without one;
 * [options] adds `auth_time` to the token.
 */
export function request(data: unknown, uid?: string, options: RequestOptions = {}): CallableRequest {
  const token = options.authTime === undefined ? { uid } : { uid, auth_time: options.authTime };
  const auth = uid === undefined ? undefined : { uid, token, rawToken: 'test-token' };
  return { data, auth, rawRequest: {}, acceptsStreaming: false } as unknown as CallableRequest;
}

export function householdDoc(hid: string) {
  return getFirestore().collection('households').doc(hid);
}

export function memberDoc(hid: string, uid: string) {
  return householdDoc(hid).collection('members').doc(uid);
}

/** One member to seed: role, status, `write_locked`, `is_child` and `joined_at`. */
export interface SeedMember {
  readonly role: string;
  readonly status?: string;
  readonly writeLocked?: boolean;
  readonly isChild?: boolean;
  /** `joined_at`; the seed time when unset. */
  readonly joinedAt?: Timestamp;
  /** The member's uid, to seed one user in several households; a new one when unset. */
  readonly uid?: string;
}

/** A seeded household: its ID, and the uid and `membership_id` of each member by name. */
export interface SeededHousehold {
  readonly hid: string;
  readonly uids: Readonly<Record<string, string>>;
  readonly membershipIds: Readonly<Record<string, string>>;
}

/**
 * Seeds a household whose owner is the member named `owner` (its
 * `owner_uid`), with [members] by name, each with their
 * `memberships/{membership_id}` (of the same status); [household]
 * overrides the household's fields.
 */
export async function seedHousehold(
  members: Readonly<Record<string, SeedMember>>,
  household: DocumentData = {},
): Promise<SeededHousehold> {
  const hid = uuidv7();
  const uids: Record<string, string> = {};
  const membershipIds: Record<string, string> = {};
  for (const [name, member] of Object.entries(members)) {
    uids[name] = member.uid ?? `${name}-${uuidv7()}`;
    membershipIds[name] = uuidv7();
  }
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
    const membershipId = membershipIds[name]!;
    const status = member.status ?? 'active';
    await memberDoc(hid, uid).set({
      uid,
      role: member.role,
      status,
      membership_id: membershipId,
      write_locked: member.writeLocked ?? false,
      is_child: member.isChild ?? false,
      display_name: SEED_NAMES[index % SEED_NAMES.length],
      joined_at: member.joinedAt ?? now,
    });
    await membershipDoc(hid, membershipId).set({ id: membershipId, uid, status, created_at: now });
    index++;
  }
  return { hid, uids, membershipIds };
}

export function membershipDoc(hid: string, membershipId: string) {
  return householdDoc(hid).collection('memberships').doc(membershipId);
}

export function privateZoneDoc(hid: string, membershipId: string) {
  return householdDoc(hid).collection('private').doc(membershipId);
}

/**
 * The collections [seedPrivateZone] fills: every collection of a private
 * zone in the spine ("Đường dẫn Firestore"), written out here rather than
 * imported, so a Command that forgets one fails its tests.
 */
export const SEEDED_PRIVATE_COLLECTIONS = [
  'accounts',
  'account_groups',
  'transactions',
  'transfer_sides',
  'attachments',
  'history',
  'recurring_rules',
  'templates',
  'proposals',
] as const;

/**
 * Seeds the private zone of [membershipId] in household [hid]: its own
 * document (`default_receiving_fund_id`) and one document in each of
 * [SEEDED_PRIVATE_COLLECTIONS]. Returns the paths it wrote.
 */
export async function seedPrivateZone(hid: string, membershipId: string): Promise<string[]> {
  const zone = privateZoneDoc(hid, membershipId);
  const fundId = uuidv7();
  await zone.set({ default_receiving_fund_id: fundId });
  const paths = [zone.path];
  for (const name of SEEDED_PRIVATE_COLLECTIONS) {
    const id = name === 'accounts' ? fundId : uuidv7();
    const ref = zone.collection(name).doc(id);
    await ref.set({ id, created_at: Timestamp.now(), deleted_at: null });
    paths.push(ref.path);
  }
  return paths;
}

/**
 * The paths of every document left in the private zone of [membershipId]
 * of household [hid], its own document included, sorted.
 */
export async function privateZoneDocs(hid: string, membershipId: string): Promise<string[]> {
  const zone = privateZoneDoc(hid, membershipId);
  const paths: string[] = [];
  if ((await zone.get()).exists) paths.push(zone.path);
  for (const collection of await zone.listCollections()) {
    const snapshot = await collection.get();
    for (const doc of snapshot.docs) paths.push(doc.ref.path);
  }
  return paths.sort();
}

/**
 * Seeds one note suggestion (Story 3.15) of user [uid] for household [hid]
 * at `users/{uid}/note_suggestions/{id}`; returns its path.
 */
export async function seedNoteSuggestion(uid: string, hid: string, text = 'Đi chợ'): Promise<string> {
  const id = uuidv7();
  const ref = getFirestore().collection('users').doc(uid).collection('note_suggestions').doc(id);
  await ref.set({ id, household_id: hid, text, last_used_at: Timestamp.now() });
  return ref.path;
}

/** The paths of every note suggestion of user [uid], sorted. */
export async function noteSuggestionDocs(uid: string): Promise<string[]> {
  const snapshot = await getFirestore().collection('users').doc(uid).collection('note_suggestions').get();
  return snapshot.docs.map((doc) => doc.ref.path).sort();
}

/** The data of `memberships/{membershipId}` of household [hid]. */
export async function membershipOf(hid: string, membershipId: string): Promise<DocumentData | undefined> {
  return (await membershipDoc(hid, membershipId).get()).data();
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

/** The nutrition data [seedNutritionProfile] wrote: the paths of its documents. */
export interface SeededNutritionProfile {
  readonly profileId: string;
  readonly profilePath: string;
  readonly itemPaths: string[];
  readonly weightPaths: string[];
}

/** The profile name the seeds use: it must never reach an audit row, a job or a log. */
export const SEED_PROFILE_NAME = 'Hồ sơ Tuyệt Mật';

/**
 * Seeds a nutrition profile of household [hid] linked to [membershipId]
 * (none when `undefined`) with [items] plan items and [weights] weights.
 */
export async function seedNutritionProfile(
  hid: string,
  membershipId: string | undefined,
  items = 2,
  weights = 2,
): Promise<SeededNutritionProfile> {
  const household = householdDoc(hid);
  const profileId = uuidv7();
  const profile = household.collection('nutrition_profiles').doc(profileId);
  await profile.set({
    id: profileId,
    display_name: SEED_PROFILE_NAME,
    ...(membershipId === undefined ? {} : { membership_id: membershipId }),
    created_at: Timestamp.now(),
    deleted_at: null,
  });
  const itemPaths: string[] = [];
  for (let i = 0; i < items; i++) {
    const id = uuidv7();
    const ref = household.collection('nutrition_plan_items').doc(id);
    await ref.set({ id, profile_id: profileId, occurred_on: '2026-12-01', quantity: 1.5 });
    itemPaths.push(ref.path);
  }
  const weightPaths: string[] = [];
  for (let i = 0; i < weights; i++) {
    const id = uuidv7();
    const ref = household.collection('nutrition_weights').doc(id);
    await ref.set({ id, profile_id: profileId, occurred_on: '2026-12-01', weight_kg: 63.5 });
    weightPaths.push(ref.path);
  }
  return { profileId, profilePath: profile.path, itemPaths, weightPaths };
}

/** The paths among [paths] that still exist. */
export async function existingPaths(paths: readonly string[]): Promise<string[]> {
  const found: string[] = [];
  for (const path of paths) {
    if ((await getFirestore().doc(path).get()).exists) found.push(path);
  }
  return found;
}

/** Fails when [value], as JSON, holds the household name or a member's name. */
export function assertNoNames(value: unknown): void {
  const text = JSON.stringify(value);
  for (const name of [SEED_HOUSEHOLD_NAME, ...SEED_NAMES]) {
    if (text.includes(name)) throw new Error(`name leaked: ${name} in ${text}`);
  }
}
