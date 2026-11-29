// The FR-5 permission table on the server side (Story 2.2, AD-6), for the
// Commands of Story 2.3 and later. The app applies the same table in
// `lib/domain/household/permissions.dart` and the rules in
// `firestore.rules`; all three are checked against
// `test/fixtures/role_permissions.json`.
//
// A Command checks the caller with `requireHouseholdPermission` before any
// write, inside its own transaction:
//
//   const caller = await requireHouseholdPermission({
//     db, writes, uid, householdId: data.householdId, permission: 'manage_members',
//   });
//
// The role comes only from `members/{uid}.role` and `write_locked`, never
// from the household's `owner_uid` (a copy the Commands write).
import type { Firestore } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/https';

import { UUID_V7 } from '../commands/request_checks.ts';
import type { CommandWrites } from './define_command.ts';

/** Root collection of the households. */
const HOUSEHOLDS_COLLECTION = 'households';

/**
 * The permissions of FR-5, by their fixture codes. `read_book` never covers
 * another member's private zone (FR-13).
 */
export const HOUSEHOLD_PERMISSIONS = [
  'read_book',
  'record_transactions',
  'manage_accounts_and_categories',
  'manage_own_private_funds',
  'manage_members',
  'buy_plan',
] as const;

export type HouseholdPermission = (typeof HOUSEHOLD_PERMISSIONS)[number];

/** The stored roles of `members/{uid}.role`. */
export const HOUSEHOLD_ROLES = ['owner', 'editor', 'viewer'] as const;

export type HouseholdRole = (typeof HOUSEHOLD_ROLES)[number];

/** The effective role: the stored role plus `write_locked` for an editor. */
export type HouseholdAccess = 'owner' | 'editor' | 'locked_editor' | 'viewer';

/** The FR-5 table, written out row by row. */
export const PERMISSIONS_BY_ACCESS: Readonly<Record<HouseholdAccess, readonly HouseholdPermission[]>> = {
  owner: [
    'read_book',
    'record_transactions',
    'manage_accounts_and_categories',
    'manage_own_private_funds',
    'manage_members',
    'buy_plan',
  ],
  // An editor does not manage categories [ASSUMPTION].
  editor: ['read_book', 'record_transactions', 'manage_own_private_funds', 'buy_plan'],
  locked_editor: ['read_book', 'buy_plan'],
  viewer: ['read_book'],
};

/**
 * The effective role of a member with [role] and `write_locked`
 * [writeLocked]. Only an editor can be locked; the flag on an owner or a
 * viewer changes nothing.
 */
export function accessOf(role: HouseholdRole, writeLocked: boolean): HouseholdAccess {
  if (role === 'editor' && writeLocked) return 'locked_editor';
  return role;
}

/** Whether [access] has [permission]. */
export function hasPermission(access: HouseholdAccess, permission: HouseholdPermission): boolean {
  return PERMISSIONS_BY_ACCESS[access].includes(permission);
}

function isHouseholdPermission(value: unknown): value is HouseholdPermission {
  return typeof value === 'string' && (HOUSEHOLD_PERMISSIONS as readonly string[]).includes(value);
}

function isHouseholdRole(value: unknown): value is HouseholdRole {
  return typeof value === 'string' && (HOUSEHOLD_ROLES as readonly string[]).includes(value);
}

/** What `requireHouseholdPermission` returns about the caller. */
export interface HouseholdCaller {
  readonly role: HouseholdRole;
  readonly writeLocked: boolean;
  readonly membershipId: string;
}

/** Arguments of `requireHouseholdPermission`, taken from the Command context. */
export interface HouseholdPermissionCheck {
  readonly db: Firestore;
  readonly writes: CommandWrites;
  readonly uid: string;
  readonly householdId: string;
  /** Typed as `string` so an unknown code is refused, not trusted. */
  readonly permission: string;
}

/**
 * The one refusal for every reason, so the caller cannot tell whether the
 * household exists or what their membership looks like.
 */
function denied(): HttpsError {
  return new HttpsError('permission-denied', 'Not allowed in this household.');
}

/**
 * Checks that [uid] is an active member of the live household [householdId]
 * whose effective role has [permission], reading `households/{hid}` and then
 * `members/{uid}` through the Command's transaction ([writes]), so call it
 * before the first write. Returns the caller's role, `write_locked` and
 * `membership_id`.
 *
 * Throws `permission-denied`, with the same message for every reason, when
 * [householdId] is not a lowercase UUID v7, the household is missing or
 * deleted (`deleted_at` set), the member document is missing, not `active`
 * or holds an unknown role, the permission is unknown, or the role does not
 * have it.
 */
export async function requireHouseholdPermission(check: HouseholdPermissionCheck): Promise<HouseholdCaller> {
  const { db, writes, uid, householdId, permission } = check;
  if (!isHouseholdPermission(permission)) throw denied();
  // Every `hid` is a UUID v7 (AD-7); anything else could not be read as a
  // document ID and would fail as `internal`.
  if (!UUID_V7.test(householdId)) throw denied();
  const householdRef = db.collection(HOUSEHOLDS_COLLECTION).doc(householdId);
  const household = await writes.get(householdRef);
  const deletedAt: unknown = household.get('deleted_at');
  if (!household.exists || (deletedAt !== undefined && deletedAt !== null)) throw denied();

  const member = await writes.get(householdRef.collection('members').doc(uid));
  const role: unknown = member.get('role');
  const membershipId: unknown = member.get('membership_id');
  if (
    !member.exists ||
    member.get('status') !== 'active' ||
    !isHouseholdRole(role) ||
    typeof membershipId !== 'string'
  ) {
    throw denied();
  }
  const writeLocked = member.get('write_locked') === true;
  if (!hasPermission(accessOf(role, writeLocked), permission)) throw denied();
  return { role, writeLocked, membershipId };
}
