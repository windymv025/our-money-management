// Rules tests by role (Story 2.2): one call checks an attempt for every kind
// of user, against one of the role sets of the FR-5 table
// (test/fixtures/role_permissions.json, shared with the app and the
// Commands). Later stories use it for each new household collection:
//
//   await expectRoleAccess(testEnv, {
//     prefix: 'settings-period',
//     allowed: ACCOUNT_MANAGERS,
//     attempt: ({ db, hid }) =>
//       db.doc(`households/${hid}/settings/period`)
//         .update({ start_day: 2, server_updated_at: serverTimestamp() }),
//   });
//
// Each actor gets their own household (`${prefix}-${actor}-${RUN_ID}`),
// seeded again just before their attempt, so an allowed write never changes
// what the next actor sees, nor what a later run on the same Emulator sees. Every household has all the members below, the
// `settings/period` and `settings/currency` documents and one category;
// `seed` adds the documents of the collection under test.
import { readFileSync } from 'node:fs';

import type { RulesTestContext, RulesTestEnvironment } from '@firebase/rules-unit-testing';

import { Timestamp } from 'firebase/firestore';

/** Makes the household IDs of this run unique on a reused Emulator. */
const RUN_ID = Date.now().toString(36);

/** The FR-5 table shared with the app and the Commands. */
const fixture = JSON.parse(
  readFileSync(new URL('../fixtures/role_permissions.json', import.meta.url), 'utf8'),
) as { permissions: string[]; access: Record<string, string[]> };

/**
 * The users every call tries:
 * - `owner`, `editor`, `locked_editor` (an editor with `write_locked`),
 *   `viewer`: active members;
 * - `left`, `removed`: their own member document is still there, with an
 *   ended status;
 * - `outsider`: signed in, no member document;
 * - `deleted_owner`: the active owner of a household that has `deleted_at`;
 * - `signed_out`: no sign-in.
 */
export const ACTORS = [
  'owner',
  'editor',
  'locked_editor',
  'viewer',
  'left',
  'removed',
  'outsider',
  'deleted_owner',
  'signed_out',
] as const;

export type Actor = (typeof ACTORS)[number];

/** The effective roles of the FR-5 table, the only actors a role set holds. */
export type RoleActor = 'owner' | 'editor' | 'locked_editor' | 'viewer';

/** The uid of each actor; `signed_out` has one only so attempts can name it. */
export const ROLE_UIDS: Readonly<Record<Actor, string>> = {
  owner: 'role-owner',
  editor: 'role-editor',
  locked_editor: 'role-locked-editor',
  viewer: 'role-viewer',
  left: 'role-left',
  removed: 'role-removed',
  outsider: 'role-outsider',
  deleted_owner: 'role-deleted-owner',
  signed_out: 'role-signed-out',
};

/** An active editor in every household who never acts: "another member". */
export const OTHER_MEMBER_UID = 'role-other';

/** The category every household has. */
export const ROLE_CATEGORY_ID = 'role-category';

/** The `membership_id` of [uid] in every household. */
export function membershipIdOf(uid: string): string {
  return `m-${uid}`;
}

/** The effective roles that have [permission] in the fixture. */
function holdersOf(permission: string): readonly RoleActor[] {
  if (!fixture.permissions.includes(permission)) throw new Error(`Unknown permission: ${permission}`);
  return (Object.keys(fixture.access) as RoleActor[]).filter((access) =>
    fixture.access[access]!.includes(permission),
  );
}

/** Roles that read the book (`read_book`). */
export const READERS = holdersOf('read_book');

/** Roles that record transactions (`record_transactions`). */
export const RECORDERS = holdersOf('record_transactions');

/**
 * Roles that manage money accounts, shared funds, categories and the
 * household settings (`manage_accounts_and_categories`).
 */
export const ACCOUNT_MANAGERS = holdersOf('manage_accounts_and_categories');

/**
 * Roles that manage their own private funds (`manage_own_private_funds`),
 * which is also who writes their own private zone (Story 3.2).
 */
export const PRIVATE_FUND_MANAGERS = holdersOf('manage_own_private_funds');

/** Roles that manage members (`manage_members`): the owner only. */
export const OWNER_ONLY = holdersOf('manage_members');

/** No role at all: only Commands write. */
export const NOBODY: readonly RoleActor[] = [];

/** The client Firestore of one actor. */
export type RoleDb = ReturnType<RulesTestContext['firestore']>;

/** What an attempt gets. */
export interface RoleAttempt {
  readonly actor: Actor;
  /** The actor's uid ([ROLE_UIDS]). */
  readonly uid: string;
  /** The actor's own household. */
  readonly hid: string;
  /** The actor's client, signed in as [uid] (signed out for `signed_out`). */
  readonly db: RoleDb;
}

/** The Firestore with the rules off, as a Command (Admin SDK) has it. */
export type AdminDb = RoleDb;

export interface RoleAccessCase {
  /** Makes the household IDs of this call unique (`${prefix}-${actor}`). */
  readonly prefix: string;
  /** The roles that must succeed; every other actor must be refused. */
  readonly allowed: readonly RoleActor[];
  /** One client read or write; it succeeds or is refused. */
  readonly attempt: (attempt: RoleAttempt) => Promise<unknown>;
  /** Adds documents to the household [hid] after the shared seed. */
  readonly seed?: (admin: AdminDb, hid: string) => Promise<void>;
}

/** Members of every household: uid, role, status, write_locked. */
const MEMBERS: readonly (readonly [string, string, string, boolean])[] = [
  [ROLE_UIDS.owner, 'owner', 'active', false],
  [ROLE_UIDS.editor, 'editor', 'active', false],
  [ROLE_UIDS.locked_editor, 'editor', 'active', true],
  [ROLE_UIDS.viewer, 'viewer', 'active', false],
  [ROLE_UIDS.left, 'editor', 'left', false],
  [ROLE_UIDS.removed, 'editor', 'removed', false],
  [ROLE_UIDS.deleted_owner, 'owner', 'active', false],
  [OTHER_MEMBER_UID, 'editor', 'active', false],
];

/**
 * Seeds household [hid] with the rules off, as `createHousehold` and the
 * member Commands would: the household (deleted when [deleted]), every
 * member with their membership, both settings documents and one category,
 * then [seed]. Documents written earlier are set again to these values.
 */
export async function seedRoleHousehold(
  testEnv: RulesTestEnvironment,
  hid: string,
  { deleted = false, seed }: { deleted?: boolean; seed?: RoleAccessCase['seed'] } = {},
): Promise<void> {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    const at = Timestamp.fromMillis(1);
    const batch = db.batch();
    batch.set(db.doc(`households/${hid}`), {
      id: hid,
      name: 'Nhà Minh',
      owner_uid: ROLE_UIDS.owner,
      deleted_at: deleted ? Timestamp.fromMillis(2) : null,
      server_updated_at: at,
    });
    for (const [uid, role, status, writeLocked] of MEMBERS) {
      const membershipId = membershipIdOf(uid);
      batch.set(db.doc(`households/${hid}/members/${uid}`), {
        uid,
        role,
        status,
        membership_id: membershipId,
        write_locked: writeLocked,
        is_child: false,
        display_name: null,
        joined_at: at,
        server_updated_at: at,
      });
      batch.set(db.doc(`households/${hid}/memberships/${membershipId}`), {
        id: membershipId,
        uid,
        status,
        server_updated_at: at,
      });
    }
    batch.set(db.doc(`households/${hid}/settings/period`), { start_day: 1, server_updated_at: at });
    batch.set(db.doc(`households/${hid}/settings/currency`), { main_currency: 'VND', server_updated_at: at });
    // As `createHousehold` seeds it: with the write protocol (Story 3.6).
    batch.set(db.doc(`households/${hid}/categories/${ROLE_CATEGORY_ID}`), {
      id: ROLE_CATEGORY_ID,
      name: 'Ăn uống',
      kind: 'expense',
      parent_id: null,
      sort_order: 0,
      hidden: false,
      deleted_at: null,
      created_by: ROLE_UIDS.owner,
      created_at: at,
      write_op: 'create',
      write_id: 'w-seed',
      edited_at: at,
      updated_by: ROLE_UIDS.owner,
      schema_version: 1,
      server_updated_at: at,
    });
    await batch.commit();
    if (seed !== undefined) await seed(db, hid);
  });
}

function isPermissionDenied(error: unknown): boolean {
  const code = (error as { code?: unknown } | null)?.code;
  return code === 'permission-denied' || code === 'PERMISSION_DENIED';
}

/**
 * Runs [attempt] once per actor of [ACTORS], each in their own freshly
 * seeded household, and expects it to succeed for the roles in [allowed]
 * and to be refused (`permission-denied`) for every other actor. Collects
 * every wrong outcome and throws once, naming each actor, for example
 * "viewer: expected denied, got allowed".
 */
export async function expectRoleAccess(testEnv: RulesTestEnvironment, testCase: RoleAccessCase): Promise<void> {
  const { prefix, allowed, attempt, seed } = testCase;
  const problems: string[] = [];
  for (const actor of ACTORS) {
    const hid = `${prefix}-${actor}-${RUN_ID}`;
    await seedRoleHousehold(testEnv, hid, { deleted: actor === 'deleted_owner', seed });
    const uid = ROLE_UIDS[actor];
    const context = actor === 'signed_out' ? testEnv.unauthenticatedContext() : testEnv.authenticatedContext(uid);
    const expected = (allowed as readonly string[]).includes(actor) ? 'allowed' : 'denied';
    let outcome: string;
    try {
      await attempt({ actor, uid, hid, db: context.firestore() });
      outcome = 'allowed';
    } catch (error) {
      outcome = isPermissionDenied(error)
        ? 'denied'
        : `error ${String((error as { code?: unknown } | null)?.code ?? error)}`;
    }
    if (outcome !== expected) problems.push(`${actor}: expected ${expected}, got ${outcome}`);
  }
  if (problems.length > 0) {
    throw new Error(`${prefix}: wrong access for ${problems.length} actor(s):\n${problems.join('\n')}`);
  }
}
