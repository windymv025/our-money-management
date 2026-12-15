// Tests of the Ăn uống rules of firestore.rules (Story 21.2, AD-35, AD-6,
// AD-12) on the Firestore Emulator: the five household collections
// (`nutrition_foods`, `nutrition_profiles`, `nutrition_plan_items`,
// `nutrition_weights`, `nutrition_shopping_ticks`) and `settings/nutrition`.
// Who reads and writes (the role table), the self-write exception of a member
// whose own profile is linked to them, every check of the write protocol and
// of the content, and the consent a profile and the module cite.
// "Admin" seeds run with the rules disabled, as the Commands do.
import { after, before, describe, it } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  type RulesTestEnvironment,
} from '@firebase/rules-unit-testing';

import { serverTimestamp, setLogLevel, Timestamp } from 'firebase/firestore';

import { firestoreEmulator, PROJECT_ID, rulesFile } from './emulator.ts';
import {
  expectRoleAccess,
  membershipIdOf,
  NOBODY,
  OTHER_MEMBER_UID,
  OWNER_ONLY,
  READERS,
  RECORDERS,
  ROLE_UIDS,
  seedRoleHousehold,
  type AdminDb,
  type RoleDb,
} from './roles.ts';

// Refused writes are the point of these tests; keep the SDK from logging each one.
setLogLevel('error');

let testEnv: RulesTestEnvironment;

/** Makes the household IDs of this run unique on a reused Emulator. */
const RUN_ID = Date.now().toString(36);

const OWNER = ROLE_UIDS.owner;
const EDITOR = ROLE_UIDS.editor;
const LOCKED = ROLE_UIDS.locked_editor;
const VIEWER = ROLE_UIDS.viewer;

const FOOD = 'food-1';
const PROFILE_VIEWER = 'profile-viewer';
const PROFILE_LOCKED = 'profile-locked';
const PROFILE_OTHER = 'profile-other';
const PROFILE_NOBODY = 'profile-nobody';
const ITEM_PLANNED = 'item-planned';
const ITEM_UNPLANNED = 'item-unplanned';
const ITEM_OTHERS = 'item-others';
const WEIGHT_VIEWER = 'weight-viewer';
const WEIGHT_OTHERS = 'weight-others';
const TICK = 'tick-1';
const CONSENT = 'consent-1';
/** The module consent the settings document cites, and one of another household and purpose. */
const MODULE_CONSENT = 'consent-module';
const OTHER_CONSENT = 'consent-other';

const MINUTE = 60 * 1000;
const DAY = 24 * 60 * MINUTE;

function ago(ms: number): Timestamp {
  return Timestamp.fromMillis(Date.now() - ms);
}

let writeCount = 0;

/** The protocol fields of a client write (AD-12), with a new `write_id` unless given. */
function stamp(
  op: string,
  uid: string,
  { writeId = `w-${op}-${++writeCount}`, editedAt = ago(0) }: { writeId?: string; editedAt?: Timestamp } = {},
): Record<string, unknown> {
  return {
    write_op: op,
    write_id: writeId,
    edited_at: editedAt,
    updated_by: uid,
    schema_version: 1,
    server_updated_at: serverTimestamp(),
  };
}

/** The stored protocol fields of a seeded document. */
function stored(op: string, uid: string, { serverAt = ago(10 * MINUTE) } = {}): Record<string, unknown> {
  return {
    write_op: op,
    write_id: 'w-stored',
    edited_at: ago(10 * MINUTE),
    updated_by: uid,
    schema_version: 1,
    server_updated_at: serverAt,
  };
}

function created(uid: string): Record<string, unknown> {
  return { created_by: uid, created_at: ago(DAY), deleted_at: null };
}

function foodContent(id: string, uid: string, extra: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    id,
    name: 'Cơm trắng',
    short_name: null,
    unit: 'bát',
    grams_per_unit: 150,
    kcal_per_100g: 130,
    protein_per_100g: 2.7,
    carb_per_100g: 28,
    fat_per_100g: 0.3,
    group: 'Tinh bột',
    portion_g: null,
    favorite: false,
    sort_order: null,
    shopping: 'cook',
    note: null,
    import_batch_id: null,
    ...created(uid),
    ...extra,
  };
}

function profileContent(id: string, uid: string, membership: string | null, extra: Record<string, unknown> = {}) {
  return {
    id,
    display_name: 'Người A',
    membership_id: membership,
    sex: 'female',
    age: 30,
    height_cm: 160,
    start_weight_kg: 65,
    activity: 'moderate',
    plan_start_on: '2026-12-01',
    goal_weight_kg: 60,
    plan_weeks: 10,
    min_kcal_override: null,
    tolerance_pct: 10,
    protein_g_per_kg: 1.6,
    fat_pct: 25,
    consent_id: CONSENT,
    import_batch_id: null,
    ...created(uid),
    ...extra,
  };
}

function itemContent(id: string, uid: string, profile: string, extra: Record<string, unknown> = {}) {
  return {
    id,
    profile_id: profile,
    occurred_on: '2026-12-14',
    meal: 'lunch',
    food_id: FOOD,
    quantity: 1,
    status: 'open',
    unplanned: false,
    cooking: null,
    note: null,
    sort_order: null,
    origin: 'manual',
    proposal_id: null,
    import_batch_id: null,
    ...created(uid),
    ...extra,
  };
}

function weightContent(id: string, uid: string, profile: string, extra: Record<string, unknown> = {}) {
  return {
    id,
    profile_id: profile,
    occurred_on: '2026-12-14',
    weight_kg: 64.5,
    note: null,
    import_batch_id: null,
    ...created(uid),
    ...extra,
  };
}

function tickContent(id: string, uid: string, extra: Record<string, unknown> = {}): Record<string, unknown> {
  return { id, range_key: '202612141-202612204', food_id: FOOD, bought: true, ...created(uid), ...extra };
}

const path = (hid: string, collection: string, id: string): string => `households/${hid}/${collection}/${id}`;
const foodPath = (hid: string, id = FOOD): string => path(hid, 'nutrition_foods', id);
const profilePath = (hid: string, id = PROFILE_VIEWER): string => path(hid, 'nutrition_profiles', id);
const itemPath = (hid: string, id = ITEM_PLANNED): string => path(hid, 'nutrition_plan_items', id);
const weightPath = (hid: string, id = WEIGHT_VIEWER): string => path(hid, 'nutrition_weights', id);
const tickPath = (hid: string, id = TICK): string => path(hid, 'nutrition_shopping_ticks', id);

/** A new document as the app writes it. */
function newDoc(content: Record<string, unknown>, uid: string): Record<string, unknown> {
  return { ...content, ...stamp('create', uid) };
}

/** Seeds the documents every household of a test has. */
async function seedBase(admin: AdminDb, hid: string): Promise<void> {
  const consent = { uid: OWNER, accepted: true, household_id: hid };
  await admin.doc(`consents/${CONSENT}`).set({ ...consent, id: CONSENT, purpose: 'nutrition_profile' });
  await admin.doc(`consents/${MODULE_CONSENT}`).set({ ...consent, id: MODULE_CONSENT, purpose: 'nutrition' });
  await admin
    .doc(`consents/${OTHER_CONSENT}`)
    .set({ ...consent, id: OTHER_CONSENT, purpose: 'nutrition', household_id: 'another-household' });
  await admin.doc(foodPath(hid)).set({ ...foodContent(FOOD, OWNER), ...stored('create', OWNER) });
  const profiles: [string, string | null][] = [
    [PROFILE_VIEWER, membershipIdOf(VIEWER)],
    [PROFILE_LOCKED, membershipIdOf(LOCKED)],
    [PROFILE_OTHER, membershipIdOf(OTHER_MEMBER_UID)],
    [PROFILE_NOBODY, null],
  ];
  for (const [id, membership] of profiles) {
    await admin.doc(profilePath(hid, id)).set({ ...profileContent(id, OWNER, membership), ...stored('create', OWNER) });
  }
  await admin
    .doc(itemPath(hid, ITEM_PLANNED))
    .set({ ...itemContent(ITEM_PLANNED, OWNER, PROFILE_VIEWER), ...stored('create', OWNER) });
  await admin.doc(itemPath(hid, ITEM_UNPLANNED)).set({
    ...itemContent(ITEM_UNPLANNED, VIEWER, PROFILE_VIEWER, { unplanned: true, status: 'eaten' }),
    ...stored('create', VIEWER),
  });
  await admin
    .doc(itemPath(hid, ITEM_OTHERS))
    .set({ ...itemContent(ITEM_OTHERS, OWNER, PROFILE_OTHER), ...stored('create', OWNER) });
  await admin
    .doc(weightPath(hid, WEIGHT_VIEWER))
    .set({ ...weightContent(WEIGHT_VIEWER, VIEWER, PROFILE_VIEWER), ...stored('create', VIEWER) });
  await admin
    .doc(weightPath(hid, WEIGHT_OTHERS))
    .set({ ...weightContent(WEIGHT_OTHERS, OWNER, PROFILE_OTHER), ...stored('create', OWNER) });
  await admin.doc(tickPath(hid)).set({ ...tickContent(TICK, OWNER), ...stored('create', OWNER) });
}

/** The household of one test, seeded with the base documents and [seed]. */
async function household(name: string, seed?: (admin: AdminDb, hid: string) => Promise<void>): Promise<string> {
  const hid = `nutrition-${name}-${RUN_ID}`;
  await seedRoleHousehold(testEnv, hid, {
    seed: async (admin, id) => {
      await seedBase(admin, id);
      if (seed !== undefined) await seed(admin, id);
    },
  });
  return hid;
}

function dbOf(uid: string): RoleDb {
  return testEnv.authenticatedContext(uid).firestore();
}

/** An update of fields of a stored document. */
function change(
  db: RoleDb,
  docPath: string,
  uid: string,
  fields: Record<string, unknown>,
  options: { editedAt?: Timestamp; op?: string } = {},
): Promise<void> {
  const { editedAt = ago(0), op = 'update' } = options;
  return db.doc(docPath).set({ ...fields, ...stamp(op, uid, { editedAt }) }, { merge: true });
}

function softDelete(db: RoleDb, docPath: string, uid: string): Promise<void> {
  return change(db, docPath, uid, { deleted_at: ago(0) }, { op: 'delete' });
}

function restore(db: RoleDb, docPath: string, uid: string): Promise<void> {
  return change(db, docPath, uid, { deleted_at: null }, { op: 'restore' });
}

/** The consent record the profiles cite, and `config/app` the write stamp reads (AD-12). */
async function seedAppDocuments(): Promise<void> {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await db.doc('config/app').set({ min_write_schema: 1 }, { merge: true });
  });
}

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: rulesFile('firestore.rules'), ...firestoreEmulator() },
  });
  await testEnv.clearFirestore();
  await seedAppDocuments();
});

after(async () => {
  await testEnv.cleanup();
});

describe('nutrition role table (Story 21.2)', () => {
  const collections: [string, (hid: string) => string][] = [
    ['foods', (hid) => foodPath(hid)],
    ['profiles', (hid) => profilePath(hid)],
    ['items', (hid) => itemPath(hid, ITEM_OTHERS)],
    ['weights', (hid) => weightPath(hid, WEIGHT_OTHERS)],
    ['ticks', (hid) => tickPath(hid)],
  ];
  const collectionNames: Record<string, string> = {
    foods: 'nutrition_foods',
    profiles: 'nutrition_profiles',
    items: 'nutrition_plan_items',
    weights: 'nutrition_weights',
    ticks: 'nutrition_shopping_ticks',
  };

  for (const [name, docPath] of collections) {
    it(`${name}: every active member reads a document and the collection`, async () => {
      await expectRoleAccess(testEnv, {
        prefix: `nut-get-${name}`,
        allowed: READERS,
        seed: seedBase,
        attempt: ({ db, hid }) => db.doc(docPath(hid)).get(),
      });
      await expectRoleAccess(testEnv, {
        prefix: `nut-list-${name}`,
        allowed: READERS,
        seed: seedBase,
        attempt: ({ db, hid }) => db.collection(`households/${hid}/${collectionNames[name]}`).get(),
      });
    });

    it(`${name}: the owner and an unlocked editor soft-delete and restore; nobody deletes for real`, async () => {
      await expectRoleAccess(testEnv, {
        prefix: `nut-del-${name}`,
        allowed: RECORDERS,
        seed: seedBase,
        attempt: ({ db, hid, uid }) => softDelete(db, docPath(hid), uid),
      });
      await expectRoleAccess(testEnv, {
        prefix: `nut-hard-${name}`,
        allowed: NOBODY,
        seed: seedBase,
        attempt: ({ db, hid }) => db.doc(docPath(hid)).delete(),
      });
      await expectRoleAccess(testEnv, {
        prefix: `nut-res-${name}`,
        allowed: RECORDERS,
        seed: async (admin, hid) => {
          await seedBase(admin, hid);
          await admin.doc(docPath(hid)).set({ deleted_at: ago(DAY), server_updated_at: ago(DAY) }, { merge: true });
        },
        attempt: ({ db, hid, uid }) => restore(db, docPath(hid), uid),
      });
    });
  }

  it('foods, items, weights and ticks: the owner and an unlocked editor create, a viewer and a locked editor cannot', async () => {
    await expectRoleAccess(testEnv, {
      prefix: 'nut-new-food',
      allowed: RECORDERS,
      seed: seedBase,
      attempt: ({ db, hid, uid }) => db.doc(foodPath(hid, 'f-new')).set(newDoc(foodContent('f-new', uid), uid)),
    });
    await expectRoleAccess(testEnv, {
      prefix: 'nut-new-item',
      allowed: RECORDERS,
      seed: seedBase,
      attempt: ({ db, hid, uid }) =>
        db.doc(itemPath(hid, 'i-new')).set(newDoc(itemContent('i-new', uid, PROFILE_NOBODY), uid)),
    });
    await expectRoleAccess(testEnv, {
      prefix: 'nut-new-weight',
      allowed: RECORDERS,
      seed: seedBase,
      attempt: ({ db, hid, uid }) =>
        db.doc(weightPath(hid, 'w-new')).set(newDoc(weightContent('w-new', uid, PROFILE_NOBODY), uid)),
    });
    await expectRoleAccess(testEnv, {
      prefix: 'nut-new-tick',
      allowed: RECORDERS,
      seed: seedBase,
      attempt: ({ db, hid, uid }) => db.doc(tickPath(hid, 't-new')).set(newDoc(tickContent('t-new', uid), uid)),
    });
  });

  it('profiles: the owner and an unlocked editor create with an existing consent; nobody else, nor without one', async () => {
    await expectRoleAccess(testEnv, {
      prefix: 'nut-new-profile',
      allowed: RECORDERS,
      seed: seedBase,
      attempt: ({ db, hid, uid }) =>
        db.doc(profilePath(hid, 'p-new')).set(newDoc(profileContent('p-new', uid, null), uid)),
    });
    await expectRoleAccess(testEnv, {
      prefix: 'nut-new-profile-noconsent',
      allowed: NOBODY,
      seed: seedBase,
      attempt: ({ db, hid, uid }) =>
        db
          .doc(profilePath(hid, 'p-new'))
          .set(newDoc(profileContent('p-new', uid, null, { consent_id: 'consent-missing' }), uid)),
    });
  });

  it('settings/nutrition: only the owner writes, and enabling needs an existing consent', async () => {
    const settings = (hid: string): string => `households/${hid}/settings/nutrition`;
    await expectRoleAccess(testEnv, {
      prefix: 'nut-settings-on',
      allowed: OWNER_ONLY,
      seed: seedBase,
      attempt: ({ db, hid }) =>
        db.doc(settings(hid)).set({ enabled: true, consent_id: MODULE_CONSENT, server_updated_at: serverTimestamp() }),
    });
    await expectRoleAccess(testEnv, {
      prefix: 'nut-settings-read',
      allowed: READERS,
      seed: async (admin, hid) => {
        await seedBase(admin, hid);
        await admin.doc(settings(hid)).set({ enabled: true, consent_id: MODULE_CONSENT, server_updated_at: ago(MINUTE) });
      },
      attempt: ({ db, hid }) => db.doc(settings(hid)).get(),
    });
  });
});

describe('nutrition write protocol (AD-12)', () => {
  it('a new document is created once: a second create of the same ID is refused', async () => {
    const hid = await household('proto-dup');
    await assertSucceeds(dbOf(OWNER).doc(foodPath(hid, 'f-a')).set(newDoc(foodContent('f-a', OWNER), OWNER)));
    await assertFails(dbOf(OWNER).doc(foodPath(hid, 'f-a')).set(newDoc(foodContent('f-a', OWNER), OWNER)));
    await assertFails(dbOf(OWNER).doc(foodPath(hid)).set(newDoc(foodContent(FOOD, OWNER), OWNER)));
  });

  it('a create names its own ID, the caller as creator, a live document and a fresh stamp', async () => {
    const hid = await household('proto-create');
    const db = dbOf(OWNER);
    await assertFails(db.doc(foodPath(hid, 'f-a')).set(newDoc(foodContent('f-b', OWNER), OWNER)));
    await assertFails(db.doc(foodPath(hid, 'f-a')).set(newDoc(foodContent('f-a', EDITOR), OWNER)));
    await assertFails(
      db.doc(foodPath(hid, 'f-a')).set(newDoc(foodContent('f-a', OWNER, { deleted_at: ago(0) }), OWNER)),
    );
    await assertFails(db.doc(foodPath(hid, 'f-a')).set({ ...foodContent('f-a', OWNER), ...stamp('update', OWNER) }));
    await assertFails(
      db.doc(foodPath(hid, 'f-a')).set({ ...newDoc(foodContent('f-a', OWNER), OWNER), updated_by: EDITOR }),
    );
    await assertFails(
      db.doc(foodPath(hid, 'f-a')).set({ ...newDoc(foodContent('f-a', OWNER), OWNER), server_updated_at: ago(0) }),
    );
    await assertFails(
      db
        .doc(foodPath(hid, 'f-a'))
        .set({ ...foodContent('f-a', OWNER), ...stamp('create', OWNER, { editedAt: ago(-10 * MINUTE) }) }),
    );
    await assertSucceeds(
      db
        .doc(foodPath(hid, 'f-a'))
        .set({ ...foodContent('f-a', OWNER), ...stamp('create', OWNER, { editedAt: ago(-2 * MINUTE) }) }),
    );
  });

  it('an update needs a later edited_at; an older one is refused', async () => {
    const hid = await household('proto-update');
    const db = dbOf(OWNER);
    await assertFails(change(db, foodPath(hid), OWNER, { name: 'Cũ' }, { editedAt: ago(DAY) }));
    await assertFails(change(db, foodPath(hid), OWNER, { name: 'Cũ' }, { editedAt: ago(11 * MINUTE) }));
    await assertSucceeds(change(db, foodPath(hid), OWNER, { name: 'Mới' }));
  });

  it('the same write sent again is not a conflict', async () => {
    const hid = await household('proto-resend');
    const db = dbOf(OWNER);
    const editedAt = ago(MINUTE);
    const fields = { name: 'Mới', ...stamp('update', OWNER, { writeId: 'w-resend', editedAt }) };
    await assertSucceeds(db.doc(foodPath(hid)).set(fields, { merge: true }));
    await assertSucceeds(db.doc(foodPath(hid)).set(fields, { merge: true }));
  });

  it('id, created_by and created_at never change; schema_version never goes back', async () => {
    const hid = await household('proto-identity');
    const db = dbOf(OWNER);
    await assertFails(change(db, foodPath(hid), OWNER, { id: 'other' }));
    await assertFails(change(db, foodPath(hid), OWNER, { created_by: EDITOR }));
    await assertFails(change(db, foodPath(hid), OWNER, { created_at: ago(0) }));
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await context.firestore().doc(foodPath(hid)).set({ schema_version: 3 }, { merge: true });
    });
    await assertFails(change(db, foodPath(hid), OWNER, { name: 'Mới' }));
  });

  it('a deleted document takes no update; a restore works within 30 days only', async () => {
    const hid = await household('proto-restore', async (admin, id) => {
      for (const [doc, days] of [
        ['f-recent', 29],
        ['f-old', 31],
      ] as const) {
        await admin.doc(foodPath(id, doc)).set({
          ...foodContent(doc, OWNER),
          ...stored('delete', OWNER, { serverAt: ago(days * DAY) }),
          deleted_at: ago(days * DAY),
        });
      }
    });
    const db = dbOf(OWNER);
    await assertFails(change(db, foodPath(hid, 'f-recent'), OWNER, { name: 'Sửa' }));
    await assertSucceeds(restore(db, foodPath(hid, 'f-recent'), OWNER));
    await assertFails(restore(db, foodPath(hid, 'f-old'), OWNER));
  });

  it('a live document takes no restore; a deleted one takes no second delete', async () => {
    const hid = await household('proto-state');
    const db = dbOf(OWNER);
    await assertFails(restore(db, foodPath(hid), OWNER));
    await assertSucceeds(softDelete(db, foodPath(hid), OWNER));
    await assertFails(softDelete(db, foodPath(hid), OWNER));
  });

  it('a delete changes only deleted_at and the stamp', async () => {
    const hid = await household('proto-delete');
    await assertFails(
      change(dbOf(OWNER), foodPath(hid), OWNER, { deleted_at: ago(0), name: 'Đổi tên' }, { op: 'delete' }),
    );
  });

  it('a member who left or was removed, and a signed-out user, write nothing', async () => {
    const hid = await household('proto-ended');
    for (const uid of [ROLE_UIDS.left, ROLE_UIDS.removed, ROLE_UIDS.outsider]) {
      await assertFails(dbOf(uid).doc(foodPath(hid, 'f-x')).set(newDoc(foodContent('f-x', uid), uid)));
      await assertFails(dbOf(uid).doc(foodPath(hid)).get());
    }
    await assertFails(testEnv.unauthenticatedContext().firestore().doc(foodPath(hid)).get());
  });

  it('no rule reads settings/nutrition: writes work with the module off or no document', async () => {
    const hid = await household('proto-disabled', async (admin, id) => {
      await admin.doc(`households/${id}/settings/nutrition`).set({ enabled: false, server_updated_at: ago(MINUTE) });
    });
    await assertSucceeds(dbOf(OWNER).doc(foodPath(hid, 'f-a')).set(newDoc(foodContent('f-a', OWNER), OWNER)));
    await assertSucceeds(dbOf(OWNER).doc(itemPath(hid, 'i-a')).set(newDoc(itemContent('i-a', OWNER, PROFILE_NOBODY), OWNER)));
  });
});

describe('nutrition content checks', () => {
  async function refused(
    _hid: string,
    docPath: string,
    build: (extra: Record<string, unknown>) => Record<string, unknown>,
    bad: Record<string, unknown>[],
  ): Promise<void> {
    for (const extra of bad) {
      await assertFails(dbOf(OWNER).doc(docPath).set(newDoc(build(extra), OWNER)));
    }
  }

  it('foods: a name, unit, grams, kcal, macros, group, portion, flag, order, shopping or note out of range is refused', async () => {
    const hid = await household('food-shape');
    const id = 'f-shape';
    const build = (extra: Record<string, unknown>) => foodContent(id, OWNER, extra);
    await assertSucceeds(dbOf(OWNER).doc(foodPath(hid, id)).set(newDoc(build({}), OWNER)));
    await assertSucceeds(
      dbOf(OWNER)
        .doc(foodPath(hid, 'f-edge'))
        .set(
          newDoc(
            foodContent('f-edge', OWNER, {
              name: 'a'.repeat(80),
              short_name: 'b'.repeat(40),
              unit: 'c'.repeat(20),
              grams_per_unit: 5000,
              kcal_per_100g: 900,
              protein_per_100g: 100,
              carb_per_100g: 0,
              fat_per_100g: 100,
              group: 'g'.repeat(40),
              portion_g: 5000,
              sort_order: 3,
              note: 'n'.repeat(500),
              shopping: 'ready_made',
              favorite: true,
              import_batch_id: 'i'.repeat(36),
            }),
            OWNER,
          ),
        ),
    );
    await refused(hid, foodPath(hid, 'f-bad'), (extra) => foodContent('f-bad', OWNER, extra), [
      { name: '' },
      { name: '   ' },
      { name: 'a'.repeat(81) },
      { name: 5 },
      { short_name: 'b'.repeat(41) },
      { short_name: 5 },
      { unit: '' },
      { unit: 'c'.repeat(21) },
      { grams_per_unit: 0 },
      { grams_per_unit: 5001 },
      { grams_per_unit: '150' },
      { kcal_per_100g: -1 },
      { kcal_per_100g: 901 },
      { protein_per_100g: 101 },
      { carb_per_100g: -0.1 },
      { fat_per_100g: 100.5 },
      { fat_per_100g: null },
      { group: 'g'.repeat(41) },
      { group: null },
      { portion_g: 0 },
      { portion_g: 5001 },
      { favorite: 'yes' },
      { favorite: null },
      { sort_order: 1.5 },
      { shopping: 'sometimes' },
      { shopping: null },
      { note: 'n'.repeat(501) },
      { import_batch_id: 'i'.repeat(37) },
    ]);
  });

  it('profiles: every field is typed and within its range', async () => {
    const hid = await household('profile-shape');
    await assertSucceeds(
      dbOf(OWNER)
        .doc(profilePath(hid, 'p-edge'))
        .set(
          newDoc(
            profileContent('p-edge', OWNER, 'm'.repeat(36), {
              display_name: 'n'.repeat(40),
              age: 10,
              height_cm: 250,
              start_weight_kg: 20,
              goal_weight_kg: 300,
              plan_weeks: 104,
              min_kcal_override: 800,
              tolerance_pct: 50,
              protein_g_per_kg: 0.5,
              fat_pct: 50,
              activity: 'very_active',
              sex: 'male',
            }),
            OWNER,
          ),
        ),
    );
    await refused(hid, profilePath(hid, 'p-bad'), (extra) => profileContent('p-bad', OWNER, null, extra), [
      { display_name: '' },
      { display_name: ' ' },
      { display_name: 'n'.repeat(41) },
      { membership_id: 'm'.repeat(37) },
      { membership_id: '' },
      { sex: 'other' },
      { age: 9 },
      { age: 101 },
      { age: 30.5 },
      { height_cm: 99 },
      { height_cm: 251 },
      { start_weight_kg: 19 },
      { start_weight_kg: 301 },
      { activity: 'extreme' },
      { plan_start_on: '2026-13-01' },
      { plan_start_on: '20261201' },
      { goal_weight_kg: 301 },
      { plan_weeks: 0 },
      { plan_weeks: 105 },
      { min_kcal_override: 799 },
      { min_kcal_override: 3001 },
      { tolerance_pct: -1 },
      { tolerance_pct: 51 },
      { protein_g_per_kg: 0.4 },
      { protein_g_per_kg: 3.1 },
      { fat_pct: 9 },
      { fat_pct: 51 },
      { consent_id: '' },
      { consent_id: 'c'.repeat(37) },
      { consent_id: 'a/b' },
      { import_batch_id: 'i'.repeat(37) },
    ]);
  });

  it('items: every field is typed and within its range; an unplanned item is eaten', async () => {
    const hid = await household('item-shape');
    await assertSucceeds(
      dbOf(OWNER)
        .doc(itemPath(hid, 'i-edge'))
        .set(
          newDoc(
            itemContent('i-edge', OWNER, 'p'.repeat(36), {
              food_id: 'f'.repeat(36),
              quantity: 10000,
              cooking: 'c'.repeat(80),
              note: 'n'.repeat(500),
              sort_order: 2,
              origin: 'ai',
              proposal_id: 'p'.repeat(36),
              unplanned: true,
              status: 'eaten',
              meal: 'snack',
            }),
            OWNER,
          ),
        ),
    );
    await refused(hid, itemPath(hid, 'i-bad'), (extra) => itemContent('i-bad', OWNER, PROFILE_NOBODY, extra), [
      { profile_id: '' },
      { profile_id: 'p'.repeat(37) },
      { profile_id: 5 },
      { food_id: 'f'.repeat(37) },
      { food_id: null },
      { occurred_on: '2026-12-32' },
      { occurred_on: '14/12/2026' },
      { meal: 'brunch' },
      { quantity: 0 },
      { quantity: 10001 },
      { quantity: '1' },
      { status: 'done' },
      { unplanned: 'no' },
      { unplanned: true, status: 'open' },
      { unplanned: true, status: 'skipped' },
      { cooking: 'c'.repeat(81) },
      { note: 'n'.repeat(501) },
      { sort_order: 1.5 },
      { origin: 'robot' },
      { proposal_id: 'p'.repeat(37) },
      { import_batch_id: 'i'.repeat(37) },
    ]);
  });

  it('weights and ticks: every field is typed and within its range', async () => {
    const hid = await household('weight-shape');
    await assertSucceeds(
      dbOf(OWNER)
        .doc(weightPath(hid, 'w-edge'))
        .set(newDoc(weightContent('w-edge', OWNER, PROFILE_NOBODY, { weight_kg: 300, note: 'n'.repeat(200) }), OWNER)),
    );
    await refused(hid, weightPath(hid, 'w-bad'), (extra) => weightContent('w-bad', OWNER, PROFILE_NOBODY, extra), [
      { profile_id: '' },
      { occurred_on: 'today' },
      { weight_kg: 19.9 },
      { weight_kg: 300.1 },
      { weight_kg: '64' },
      { note: 'n'.repeat(201) },
      { import_batch_id: 'i'.repeat(37) },
    ]);
    await assertSucceeds(
      dbOf(OWNER).doc(tickPath(hid, 't-edge')).set(newDoc(tickContent('t-edge', OWNER, { bought: false }), OWNER)),
    );
    await refused(hid, tickPath(hid, 't-bad'), (extra) => tickContent('t-bad', OWNER, extra), [
      { range_key: '20261214-20261220' },
      { range_key: '202612145-202612204' },
      { range_key: '202612140-202612204' },
      { range_key: null },
      { food_id: '' },
      { food_id: 'f'.repeat(37) },
      { bought: 'yes' },
      { bought: null },
    ]);
  });

  it('ticks: any ID shape is accepted, and unmarking sets bought to false without deleting', async () => {
    const hid = await household('tick-ids');
    // The ID is a UUID v5 the app computes; the rules do not check its shape.
    for (const id of ['3b0c6c0e-5e0a-5a4e-9d3c-2f6f0a1b9c11', 'not-a-uuid']) {
      await assertSucceeds(dbOf(OWNER).doc(tickPath(hid, id)).set(newDoc(tickContent(id, OWNER), OWNER)));
    }
    await assertSucceeds(change(dbOf(OWNER), tickPath(hid), OWNER, { bought: false }));
    await assertFails(dbOf(OWNER).doc(tickPath(hid)).delete());
  });

  it('an item keeps its profile and a weight keeps its profile', async () => {
    const hid = await household('immutable-profile');
    await assertFails(change(dbOf(OWNER), itemPath(hid), OWNER, { profile_id: PROFILE_OTHER }));
    await assertFails(change(dbOf(OWNER), weightPath(hid), OWNER, { profile_id: PROFILE_OTHER }));
    await assertSucceeds(change(dbOf(OWNER), itemPath(hid), OWNER, { food_id: 'food-2' }));
  });

  it('an item on a profile or food that does not exist is accepted: the rules do not look it up', async () => {
    const hid = await household('item-dangling');
    await assertSucceeds(
      dbOf(OWNER)
        .doc(itemPath(hid, 'i-dangling'))
        .set(newDoc(itemContent('i-dangling', OWNER, 'profile-gone', { food_id: 'food-gone' }), OWNER)),
    );
  });

  it('a profile cites an existing consent; the consent is not looked up again on update', async () => {
    const hid = await household('profile-consent');
    await assertFails(
      dbOf(OWNER)
        .doc(profilePath(hid, 'p-a'))
        .set(newDoc(profileContent('p-a', OWNER, null, { consent_id: 'consent-missing' }), OWNER)),
    );
    // A consent of another purpose is no consent for a profile.
    await assertFails(
      dbOf(OWNER)
        .doc(profilePath(hid, 'p-a'))
        .set(newDoc(profileContent('p-a', OWNER, null, { consent_id: MODULE_CONSENT }), OWNER)),
    );
    await assertSucceeds(
      dbOf(OWNER).doc(profilePath(hid, 'p-a')).set(newDoc(profileContent('p-a', OWNER, null), OWNER)),
    );
    await assertSucceeds(change(dbOf(OWNER), profilePath(hid, 'p-a'), OWNER, { age: 31 }));
    await assertFails(change(dbOf(OWNER), profilePath(hid, 'p-a'), OWNER, { consent_id: MODULE_CONSENT }));
  });
});

describe('nutrition settings document', () => {
  const settingsPath = (hid: string): string => `households/${hid}/settings/nutrition`;

  it('the owner turns the module on with a consent that exists, and off without one', async () => {
    const hid = await household('settings-on');
    const db = dbOf(OWNER);
    await assertSucceeds(
      db.doc(settingsPath(hid)).set({ enabled: true, consent_id: MODULE_CONSENT, server_updated_at: serverTimestamp() }),
    );
    await assertSucceeds(
      db.doc(settingsPath(hid)).set({ enabled: false, server_updated_at: serverTimestamp() }, { merge: true }),
    );
    await assertSucceeds(
      db
        .doc(settingsPath(hid))
        .set({ enabled: true, ai_enabled: true, server_updated_at: serverTimestamp() }, { merge: true }),
    );
  });

  it('refuses enabling with no consent, a missing consent or a bad value', async () => {
    const hid = await household('settings-bad');
    const db = dbOf(OWNER);
    const at = serverTimestamp();
    await assertFails(db.doc(settingsPath(hid)).set({ enabled: true, server_updated_at: at }));
    await assertFails(db.doc(settingsPath(hid)).set({ enabled: true, consent_id: null, server_updated_at: at }));
    await assertFails(
      db.doc(settingsPath(hid)).set({ enabled: true, consent_id: 'consent-missing', server_updated_at: at }),
    );
    // A consent of another purpose, or of another household.
    await assertFails(db.doc(settingsPath(hid)).set({ enabled: true, consent_id: CONSENT, server_updated_at: at }));
    await assertFails(db.doc(settingsPath(hid)).set({ enabled: true, consent_id: OTHER_CONSENT, server_updated_at: at }));
    await assertFails(db.doc(settingsPath(hid)).set({ enabled: 'yes', consent_id: MODULE_CONSENT, server_updated_at: at }));
    await assertFails(
      db.doc(settingsPath(hid)).set({ enabled: false, ai_enabled: 'no', server_updated_at: at }),
    );
    await assertFails(
      db.doc(settingsPath(hid)).set({ enabled: true, consent_id: 'c'.repeat(37), server_updated_at: at }),
    );
    await assertFails(
      db.doc(settingsPath(hid)).set({ enabled: false, extra: 1, server_updated_at: at }),
    );
    await assertFails(db.doc(settingsPath(hid)).set({ enabled: false }));
    await assertFails(db.doc(settingsPath(hid)).delete());
  });

  it('an editor, a viewer and a locked editor cannot write it', async () => {
    const hid = await household('settings-roles');
    for (const uid of [EDITOR, VIEWER, LOCKED]) {
      await assertFails(
        dbOf(uid).doc(settingsPath(hid)).set({ enabled: false, server_updated_at: serverTimestamp() }),
      );
    }
  });
});

describe('nutrition self-write of a member linked to a profile (Q-NUT-2)', () => {
  // The viewer and the locked editor each have a profile linked to them.
  const SELF: [string, string][] = [
    [VIEWER, PROFILE_VIEWER],
    [LOCKED, PROFILE_LOCKED],
  ];

  async function selfHousehold(name: string): Promise<string> {
    return household(name, async (admin, hid) => {
      await admin.doc(itemPath(hid, 'item-locked')).set({
        ...itemContent('item-locked', OWNER, PROFILE_LOCKED),
        ...stored('create', OWNER),
      });
      await admin.doc(itemPath(hid, 'item-locked-unplanned')).set({
        ...itemContent('item-locked-unplanned', LOCKED, PROFILE_LOCKED, { unplanned: true, status: 'eaten' }),
        ...stored('create', LOCKED),
      });
      await admin.doc(weightPath(hid, 'weight-locked')).set({
        ...weightContent('weight-locked', LOCKED, PROFILE_LOCKED),
        ...stored('create', LOCKED),
      });
    });
  }

  const ownItem = (profile: string): string => (profile === PROFILE_VIEWER ? ITEM_PLANNED : 'item-locked');
  const ownUnplanned = (profile: string): string =>
    profile === PROFILE_VIEWER ? ITEM_UNPLANNED : 'item-locked-unplanned';
  const ownWeight = (profile: string): string => (profile === PROFILE_VIEWER ? WEIGHT_VIEWER : 'weight-locked');

  it('changes status and quantity of an item of their own profile', async () => {
    const hid = await selfHousehold('self-update');
    for (const [uid, profile] of SELF) {
      const db = dbOf(uid);
      await assertSucceeds(change(db, itemPath(hid, ownItem(profile)), uid, { status: 'eaten', quantity: 2 }));
      await assertSucceeds(change(db, itemPath(hid, ownItem(profile)), uid, { status: 'skipped' }));
      await assertSucceeds(change(db, itemPath(hid, ownItem(profile)), uid, { quantity: 1.5 }));
    }
  });

  it('cannot change anything else of an item: food, day, meal, profile, note, cooking, origin', async () => {
    const hid = await selfHousehold('self-fields');
    const db = dbOf(VIEWER);
    for (const fields of [
      { food_id: 'food-2' },
      { occurred_on: '2026-12-15' },
      { meal: 'dinner' },
      { profile_id: PROFILE_OTHER },
      { note: 'Ăn ít' },
      { cooking: 'Luộc' },
      { sort_order: 3 },
      { origin: 'import' },
      { unplanned: true, status: 'eaten' },
      { status: 'eaten', note: 'Ăn ít' },
    ]) {
      await assertFails(change(db, itemPath(hid, ITEM_PLANNED), VIEWER, fields));
    }
  });

  it('keeps an unplanned item eaten, and keeps the values in range', async () => {
    const hid = await selfHousehold('self-unplanned-status');
    const db = dbOf(VIEWER);
    await assertFails(change(db, itemPath(hid, ITEM_UNPLANNED), VIEWER, { status: 'open' }));
    await assertFails(change(db, itemPath(hid, ITEM_UNPLANNED), VIEWER, { status: 'skipped' }));
    await assertFails(change(db, itemPath(hid, ITEM_PLANNED), VIEWER, { quantity: 0 }));
    await assertFails(change(db, itemPath(hid, ITEM_PLANNED), VIEWER, { quantity: 10001 }));
    await assertFails(change(db, itemPath(hid, ITEM_PLANNED), VIEWER, { status: 'done' }));
  });

  it('cannot change an item of another profile, linked to nobody, or to someone else', async () => {
    const hid = await selfHousehold('self-others');
    const db = dbOf(VIEWER);
    await assertFails(change(db, itemPath(hid, ITEM_OTHERS), VIEWER, { status: 'eaten' }));
    // The locked editor's own item is another person's to the viewer.
    await assertFails(change(db, itemPath(hid, 'item-locked'), VIEWER, { status: 'eaten' }));
    await assertFails(change(dbOf(LOCKED), itemPath(hid, ITEM_PLANNED), LOCKED, { status: 'eaten' }));
    await testEnv.withSecurityRulesDisabled(async (context) => {
      await context
        .firestore()
        .doc(itemPath(hid, 'item-nobody'))
        .set({ ...itemContent('item-nobody', OWNER, PROFILE_NOBODY), ...stored('create', OWNER) });
    });
    await assertFails(change(db, itemPath(hid, 'item-nobody'), VIEWER, { status: 'eaten' }));
  });

  it('a member linked to no profile changes nothing', async () => {
    const hid = await selfHousehold('self-unlinked');
    // The other member has a linked profile; the removed and left members and an outsider have none.
    for (const uid of [ROLE_UIDS.left, ROLE_UIDS.removed, ROLE_UIDS.outsider]) {
      await assertFails(change(dbOf(uid), itemPath(hid, ITEM_PLANNED), uid, { status: 'eaten' }));
      await assertFails(
        dbOf(uid)
          .doc(weightPath(hid, `w-${uid}`))
          .set(newDoc(weightContent(`w-${uid}`, uid, PROFILE_VIEWER), uid)),
      );
    }
  });

  it('creates an unplanned, eaten, manual item on their own profile only', async () => {
    const hid = await selfHousehold('self-create');
    for (const [uid, profile] of SELF) {
      const db = dbOf(uid);
      const create = (id: string, extra: Record<string, unknown>, onProfile = profile) =>
        db.doc(itemPath(hid, id)).set(newDoc(itemContent(id, uid, onProfile, extra), uid));
      await assertSucceeds(create(`new-${uid}`, { unplanned: true, status: 'eaten' }));
      await assertFails(create(`planned-${uid}`, { unplanned: false, status: 'eaten' }));
      await assertFails(create(`open-${uid}`, { unplanned: true, status: 'open' }));
      await assertFails(create(`skipped-${uid}`, { unplanned: true, status: 'skipped' }));
      await assertFails(create(`import-${uid}`, { unplanned: true, status: 'eaten', origin: 'import' }));
      await assertFails(create(`ai-${uid}`, { unplanned: true, status: 'eaten', origin: 'ai' }));
      await assertFails(create(`other-${uid}`, { unplanned: true, status: 'eaten' }, PROFILE_OTHER));
      await assertFails(create(`nobody-${uid}`, { unplanned: true, status: 'eaten' }, PROFILE_NOBODY));
      await assertFails(create(`gone-${uid}`, { unplanned: true, status: 'eaten' }, 'profile-gone'));
    }
  });

  it('deletes and restores their unplanned items, never a planned one', async () => {
    const hid = await selfHousehold('self-delete');
    for (const [uid, profile] of SELF) {
      const db = dbOf(uid);
      await assertFails(softDelete(db, itemPath(hid, ownItem(profile)), uid));
      await assertSucceeds(softDelete(db, itemPath(hid, ownUnplanned(profile)), uid));
      await assertSucceeds(restore(db, itemPath(hid, ownUnplanned(profile)), uid));
    }
    await assertFails(softDelete(dbOf(VIEWER), itemPath(hid, ITEM_OTHERS), VIEWER));
  });

  it('a planned item the owner deleted stays out of reach: no restore for a self-writer', async () => {
    const hid = await household('self-restore-planned', async (admin, id) => {
      await admin
        .doc(itemPath(id, 'item-gone'))
        .set({ ...itemContent('item-gone', OWNER, PROFILE_VIEWER), ...stored('delete', OWNER), deleted_at: ago(DAY) });
    });
    await assertFails(restore(dbOf(VIEWER), itemPath(hid, 'item-gone'), VIEWER));
    await assertSucceeds(restore(dbOf(OWNER), itemPath(hid, 'item-gone'), OWNER));
  });

  it('writes, edits, deletes and restores the weights of their own profile', async () => {
    const hid = await selfHousehold('self-weights');
    for (const [uid, profile] of SELF) {
      const db = dbOf(uid);
      const id = `new-weight-${uid}`;
      await assertSucceeds(db.doc(weightPath(hid, id)).set(newDoc(weightContent(id, uid, profile), uid)));
      await assertSucceeds(change(db, weightPath(hid, ownWeight(profile)), uid, { weight_kg: 63.2 }));
      await assertSucceeds(softDelete(db, weightPath(hid, ownWeight(profile)), uid));
      await assertSucceeds(restore(db, weightPath(hid, ownWeight(profile)), uid));
    }
  });

  it('cannot write the weights of another profile or move one to it', async () => {
    const hid = await selfHousehold('self-weights-others');
    const db = dbOf(VIEWER);
    await assertFails(db.doc(weightPath(hid, 'w-x')).set(newDoc(weightContent('w-x', VIEWER, PROFILE_OTHER), VIEWER)));
    await assertFails(db.doc(weightPath(hid, 'w-y')).set(newDoc(weightContent('w-y', VIEWER, PROFILE_NOBODY), VIEWER)));
    await assertFails(change(db, weightPath(hid, WEIGHT_OTHERS), VIEWER, { weight_kg: 60 }));
    await assertFails(softDelete(db, weightPath(hid, WEIGHT_OTHERS), VIEWER));
    await assertFails(change(db, weightPath(hid, WEIGHT_VIEWER), VIEWER, { profile_id: PROFILE_OTHER }));
    await assertFails(
      db.doc(weightPath(hid, 'w-z')).set(newDoc(weightContent('w-z', VIEWER, PROFILE_VIEWER, { weight_kg: 400 }), VIEWER)),
    );
  });

  it('cannot write profiles, foods, ticks or the settings, their own profile included', async () => {
    const hid = await selfHousehold('self-refused');
    for (const [uid, profile] of SELF) {
      const db = dbOf(uid);
      await assertFails(change(db, profilePath(hid, profile), uid, { age: 31 }));
      await assertFails(softDelete(db, profilePath(hid, profile), uid));
      await assertFails(
        db.doc(profilePath(hid, `p-${uid}`)).set(newDoc(profileContent(`p-${uid}`, uid, membershipIdOf(uid)), uid)),
      );
      await assertFails(db.doc(foodPath(hid, `f-${uid}`)).set(newDoc(foodContent(`f-${uid}`, uid), uid)));
      await assertFails(change(db, foodPath(hid), uid, { name: 'Đổi' }));
      await assertFails(db.doc(tickPath(hid, `t-${uid}`)).set(newDoc(tickContent(`t-${uid}`, uid), uid)));
      await assertFails(change(db, tickPath(hid), uid, { bought: false }));
      await assertFails(
        db
          .doc(`households/${hid}/settings/nutrition`)
          .set({ enabled: false, server_updated_at: serverTimestamp() }),
      );
    }
  });

  it('loses the exception when the profile is deleted or linked to someone else', async () => {
    const hid = await selfHousehold('self-profile-gone');
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await db.doc(profilePath(hid, PROFILE_VIEWER)).set({ deleted_at: ago(MINUTE) }, { merge: true });
      await db.doc(profilePath(hid, PROFILE_LOCKED)).set({ membership_id: membershipIdOf(OWNER) }, { merge: true });
    });
    await assertFails(change(dbOf(VIEWER), itemPath(hid, ITEM_PLANNED), VIEWER, { status: 'eaten' }));
    await assertFails(change(dbOf(LOCKED), itemPath(hid, 'item-locked'), LOCKED, { status: 'eaten' }));
  });

  it('the owner and an editor still write everything, whether or not a profile is linked to them', async () => {
    const hid = await selfHousehold('self-recorders');
    await assertSucceeds(change(dbOf(OWNER), itemPath(hid, ITEM_PLANNED), OWNER, { note: 'Ghi chú', status: 'eaten' }));
    await assertSucceeds(change(dbOf(EDITOR), itemPath(hid, ITEM_OTHERS), EDITOR, { meal: 'dinner' }));
    await assertSucceeds(change(dbOf(EDITOR), weightPath(hid, WEIGHT_OTHERS), EDITOR, { weight_kg: 59 }));
  });
});
