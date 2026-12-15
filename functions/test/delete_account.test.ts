// Tests of the `deleteAccount` Command (Story 5.4) on the Firestore and Auth
// Emulators, called through firebase-functions-test like the other Command
// tests. Every test seeds its own households and uids (support/members.ts)
// and its own Auth user.
import { PROJECT_ID, requireFirestoreEmulator } from "./support/emulator.ts";

import assert from "node:assert/strict";
import {
  after,
  afterEach,
  before,
  beforeEach,
  describe,
  it,
  mock,
} from "node:test";

import { getApps, initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import {
  getFirestore,
  Timestamp,
  type DocumentReference,
} from "firebase-admin/firestore";
import functionsTest from "firebase-functions-test";
import { v7 as uuidv7 } from "uuid";

import { commandLog, type CommandLogEntry } from "../src/command/logger.ts";
import { createHousehold } from "../src/commands/create_household.ts";
import {
  chooseNewOwner,
  DELETE_ACCOUNT_TIMEOUT_SECONDS,
  deleteAccount,
  deleteAccountJobRef,
  FORMER_MEMBER_NAME,
  MAX_NEW_OWNERS,
  parseDeleteAccountRequest,
  type OwnerCandidate,
} from "../src/commands/delete_account.ts";
import {
  assertNoNames,
  auditRowsOf,
  existingPaths,
  SEED_PROFILE_NAME,
  seedNutritionProfile,
  householdDoc,
  memberOf,
  membershipOf,
  privateZoneDocs,
  request,
  seedHousehold,
  seedNoteSuggestion,
  seedPrivateZone,
  type SeededHousehold,
  type SeedMember,
} from "./support/members.ts";

const testEnv = functionsTest({ projectId: PROJECT_ID });
const callDelete = testEnv.wrap(deleteAccount);
const callCreateHousehold = testEnv.wrap(createHousehold);

let logs: CommandLogEntry[] = [];

/** `auth_time` [minutes] ago, in seconds. */
function minutesAgo(minutes: number): number {
  return Math.floor(Date.now() / 1000) - minutes * 60;
}

/** A `joined_at` [days] ago. */
function joinedDaysAgo(days: number): Timestamp {
  return Timestamp.fromMillis(Date.now() - days * 24 * 60 * 60 * 1000);
}

/**
 * Calls the Command as [uid] with [newOwners]; [authTime] `null` sends a
 * token without `auth_time`.
 */
function remove(
  uid: string,
  newOwners: Record<string, string> = {},
  authTime: number | null = minutesAgo(1),
): Promise<unknown> {
  return callDelete(
    request(
      { new_owners: newOwners },
      uid,
      authTime === null ? {} : { authTime },
    ),
  );
}

/** A new user, with an account on the Auth Emulator. */
async function newUser(): Promise<string> {
  const uid = `me-${uuidv7()}`;
  await getAuth().createUser({ uid });
  return uid;
}

async function authUserExists(uid: string): Promise<boolean> {
  try {
    await getAuth().getUser(uid);
    return true;
  } catch (error) {
    if ((error as { code?: unknown }).code === "auth/user-not-found")
      return false;
    throw error;
  }
}

function userDoc(uid: string): DocumentReference {
  return getFirestore().collection("users").doc(uid);
}

/** The paths of every document under [ref], [ref] included when it exists. */
async function docsUnder(ref: DocumentReference): Promise<string[]> {
  const paths: string[] = [];
  if ((await ref.get()).exists) paths.push(ref.path);
  for (const collection of await ref.listCollections()) {
    for (const doc of await collection.listDocuments())
      paths.push(...(await docsUnder(doc)));
  }
  return paths.sort();
}

async function jobOf(uid: string) {
  return (await deleteAccountJobRef(getFirestore(), uid).get()).data();
}

/** The user's own data: settings, the clock, a note suggestion and the invite counter. */
async function seedUserData(uid: string, householdId: string): Promise<void> {
  await userDoc(uid).set({
    locale: "vi",
    theme_mode: "dark",
    last_household_id: householdId,
  });
  await userDoc(uid)
    .collection("clock")
    .doc("now")
    .set({ at: Timestamp.now() });
  await seedNoteSuggestion(uid, householdId, "Học phí Bin");
  await getFirestore().collection("invite_attempts").doc(uid).set({ count: 2 });
}

/** The households of the full matrix row, with [me] in each. */
interface Family {
  /** [me] alone. */
  readonly alone: SeededHousehold;
  /** [me] the owner, with an editor who joined after a viewer. */
  readonly owned: SeededHousehold;
  /** [me] an editor. */
  readonly member: SeededHousehold;
  /** [me] left earlier. */
  readonly former: SeededHousehold;
}

async function seedFamily(me: string): Promise<Family> {
  const alone = await seedHousehold({ owner: { role: "owner", uid: me } });
  const owned = await seedHousehold({
    owner: { role: "owner", uid: me, joinedAt: joinedDaysAgo(30) },
    editor: { role: "editor", joinedAt: joinedDaysAgo(10) },
    viewer: { role: "viewer", joinedAt: joinedDaysAgo(20) },
  });
  const member = await seedHousehold({
    owner: { role: "owner" },
    me: { role: "editor", uid: me },
  });
  const former = await seedHousehold({
    owner: { role: "owner" },
    me: { role: "editor", uid: me, status: "left" },
  });
  return { alone, owned, member, former };
}

/** The state of everything a refused call must leave as it was. */
async function snapshotOf(
  me: string,
  households: readonly SeededHousehold[],
): Promise<unknown> {
  const trees = [];
  for (const household of households) {
    const tree: Record<string, unknown> = {};
    for (const path of await docsUnder(householdDoc(household.hid))) {
      const data = (await getFirestore().doc(path).get()).data();
      tree[path] = data;
    }
    trees.push(tree);
  }
  return {
    trees,
    user: (await userDoc(me).get()).data(),
    job: await jobOf(me),
  };
}

describe("deleteAccount", () => {
  before(async () => {
    await requireFirestoreEmulator();
    if (getApps().length === 0) initializeApp({ projectId: PROJECT_ID });
  });

  beforeEach(() => {
    logs = [];
    mock.method(commandLog, "write", (entry: CommandLogEntry) => {
      logs.push(entry);
    });
  });

  afterEach(() => {
    mock.restoreAll();
  });

  after(() => {
    testEnv.cleanup();
  });

  it("runs for up to 540 seconds", () => {
    assert.equal(
      deleteAccount.__endpoint.timeoutSeconds,
      DELETE_ACCOUNT_TIMEOUT_SECONDS,
    );
    assert.equal(DELETE_ACCOUNT_TIMEOUT_SECONDS, 540);
  });

  it("deletes the account across every kind of household", async () => {
    const me = await newUser();
    const { alone, owned, member, former } = await seedFamily(me);
    await seedPrivateZone(alone.hid, alone.membershipIds.owner!);
    await seedPrivateZone(owned.hid, owned.membershipIds.owner!);
    const editorZone = await seedPrivateZone(
      owned.hid,
      owned.membershipIds.editor!,
    );
    await seedPrivateZone(member.hid, member.membershipIds.me!);
    await seedUserData(me, owned.hid);
    await seedNoteSuggestion(me, alone.hid, "Đi chợ");
    const consentRef = getFirestore().collection("consents").doc(uuidv7());
    await consentRef.set({ uid: me, purpose: "core", accepted: true });
    const editor = owned.uids.editor!;

    assert.deepEqual(await remove(me), {});

    // The household of one: gone, as deleteHousehold deletes it.
    assert.deepEqual(await docsUnder(householdDoc(alone.hid)), []);

    // The household with others that the user owned: the editor owns it.
    assert.equal((await memberOf(owned.hid, editor))!.role, "owner");
    assert.equal(
      (await householdDoc(owned.hid).get()).get("owner_uid"),
      editor,
    );
    assert.equal(
      (await memberOf(owned.hid, owned.uids.viewer!))!.role,
      "viewer",
    );
    for (const [household, role] of [
      [owned, "editor"],
      [member, "editor"],
    ] as const) {
      const mine = (await memberOf(household.hid, me))!;
      assert.equal(mine.status, "left");
      assert.equal(mine.role, role);
      assert.equal(mine.display_name, FORMER_MEMBER_NAME);
      assert.ok(mine.ended_at instanceof Timestamp);
      assert.ok(mine.server_updated_at instanceof Timestamp);
      const membershipId =
        household === owned
          ? owned.membershipIds.owner!
          : member.membershipIds.me!;
      const membership = (await membershipOf(household.hid, membershipId))!;
      assert.equal(membership.status, "left");
      assert.ok(membership.ended_at instanceof Timestamp);
      assert.deepEqual(await privateZoneDocs(household.hid, membershipId), []);
    }
    assert.deepEqual(
      await privateZoneDocs(owned.hid, owned.membershipIds.editor!),
      [...editorZone].sort(),
    );

    // The household left earlier: only the name.
    const old = (await memberOf(former.hid, me))!;
    assert.equal(old.status, "left");
    assert.equal(old.display_name, FORMER_MEMBER_NAME);

    // The user document keeps only the tombstone.
    const user = (await userDoc(me).get()).data()!;
    assert.deepEqual(Object.keys(user).sort(), [
      "deleted_at",
      "server_updated_at",
    ]);
    assert.ok(user.deleted_at instanceof Timestamp);
    assert.deepEqual(await userDoc(me).listCollections(), []);
    assert.equal(
      (await getFirestore().collection("invite_attempts").doc(me).get()).exists,
      false,
    );
    assert.equal(await authUserExists(me), false);
    assert.equal((await consentRef.get()).exists, true);

    const job = (await jobOf(me))!;
    assert.equal(job.kind, "delete_account");
    assert.equal(job.uid, me);
    assert.equal(job.status, "done");
    assert.equal(job.household_ids, undefined);
    assert.equal(job.private_zones, undefined);
    assert.ok(job.created_at instanceof Timestamp);
    assert.ok(job.finished_at instanceof Timestamp);
    assertNoNames(job);

    const rows = await auditRowsOf(me);
    assert.equal(rows.length, 1);
    assert.equal(rows[0]!.command, "deleteAccount");
    assert.equal(rows[0]!.result, "succeeded");
    assert.equal(rows[0]!.household_id, undefined);
    assertNoNames(rows);
    assertNoNames(logs);
    for (const text of ["Học phí", "Đi chợ", FORMER_MEMBER_NAME]) {
      assert.ok(!JSON.stringify(rows).includes(text));
      assert.ok(!JSON.stringify(logs).includes(text));
    }
    assert.deepEqual(
      logs.map((entry) => entry.message),
      ["command_succeeded"],
    );
  });

  it("purges the profiles linked to the user in a household that stays; others stay (Story 23.4)", async () => {
    const me = await newUser();
    const { owned, member } = await seedFamily(me);
    const inOwned = await seedNutritionProfile(owned.hid, owned.membershipIds.owner);
    const inMember = await seedNutritionProfile(member.hid, member.membershipIds.me);
    const unlinked = await seedNutritionProfile(owned.hid, undefined);
    const others = await seedNutritionProfile(owned.hid, owned.membershipIds.editor);
    const paths = (p: typeof inOwned) => [p.profilePath, ...p.itemPaths, ...p.weightPaths];

    assert.deepEqual(await remove(me, { [owned.hid]: owned.uids.editor! }), {});

    assert.deepEqual(await existingPaths(paths(inOwned)), []);
    assert.deepEqual(await existingPaths(paths(inMember)), []);
    assert.equal((await existingPaths(paths(unlinked))).length, 5);
    assert.equal((await existingPaths(paths(others))).length, 5);
    const job = (await jobOf(me))!;
    assert.equal(job.status, "done");
    assert.equal(job.nutrition_profiles, undefined);
    assert.ok(!JSON.stringify(await auditRowsOf(me)).includes(SEED_PROFILE_NAME));
    assert.ok(!JSON.stringify(logs).includes(SEED_PROFILE_NAME));
  });

  it("a new owner chosen by the user", async () => {
    const me = await newUser();
    const { owned } = await seedFamily(me);
    const viewer = owned.uids.viewer!;

    assert.deepEqual(await remove(me, { [owned.hid]: viewer }), {});

    assert.equal((await memberOf(owned.hid, viewer))!.role, "owner");
    assert.equal(
      (await memberOf(owned.hid, owned.uids.editor!))!.role,
      "editor",
    );
    assert.equal(
      (await householdDoc(owned.hid).get()).get("owner_uid"),
      viewer,
    );
  });

  it("no editor left: the member who joined first, never a child", async () => {
    const me = await newUser();
    const household = await seedHousehold({
      owner: { role: "owner", uid: me, joinedAt: joinedDaysAgo(40) },
      child: { role: "editor", isChild: true, joinedAt: joinedDaysAgo(35) },
      late: { role: "viewer", joinedAt: joinedDaysAgo(5) },
      early: { role: "viewer", joinedAt: joinedDaysAgo(25) },
    });

    assert.deepEqual(await remove(me), {});

    assert.equal(
      (await memberOf(household.hid, household.uids.early!))!.role,
      "owner",
    );
    assert.equal(
      (await memberOf(household.hid, household.uids.child!))!.role,
      "editor",
    );
    assert.equal(
      (await householdDoc(household.hid).get()).get("owner_uid"),
      household.uids.early,
    );
  });

  describe("a new owner that cannot be", () => {
    const cases: [
      string,
      (me: string, family: Family) => Record<string, string>,
    ][] = [
      [
        "a member who left",
        (_, { owned }) => ({ [owned.hid]: `gone-${uuidv7()}` }),
      ],
      ["the user", (me, { owned }) => ({ [owned.hid]: me })],
      [
        "a household the user does not own",
        (_, { member }) => ({ [member.hid]: member.uids.owner! }),
      ],
      [
        "a household the user is alone in",
        (me, { alone }) => ({ [alone.hid]: me }),
      ],
      ["a household that is not the user’s", () => ({ [uuidv7()]: "someone" })],
    ];

    for (const [label, newOwners] of cases) {
      it(`${label}: failed-precondition, nothing changes`, async () => {
        const me = await newUser();
        const family = await seedFamily(me);
        const households = [
          family.alone,
          family.owned,
          family.member,
          family.former,
        ];
        const before = await snapshotOf(me, households);

        await assert.rejects(remove(me, newOwners(me, family)), {
          code: "failed-precondition",
        });

        assert.deepEqual(await snapshotOf(me, households), before);
        assert.equal(await authUserExists(me), true);
        const rows = await auditRowsOf(me);
        assert.equal(rows.length, 1);
        assert.equal(rows[0]!.failure_code, "failed-precondition");
      });
    }

    for (const [label, seed] of [
      ["a child", { role: "editor", isChild: true }],
      ["a member who left the household", { role: "editor", status: "left" }],
    ] as const satisfies readonly (readonly [string, SeedMember])[]) {
      it(`${label}: failed-precondition, nothing changes`, async () => {
        const me = await newUser();
        const household = await seedHousehold({
          owner: { role: "owner", uid: me },
          other: seed,
          viewer: { role: "viewer" },
        });
        const before = await snapshotOf(me, [household]);

        await assert.rejects(
          remove(me, { [household.hid]: household.uids.other! }),
          {
            code: "failed-precondition",
          },
        );

        assert.deepEqual(await snapshotOf(me, [household]), before);
      });
    }

    it("nobody may own it (only a child is left): failed-precondition", async () => {
      const me = await newUser();
      const household = await seedHousehold({
        owner: { role: "owner", uid: me },
        child: { role: "viewer", isChild: true },
      });

      await assert.rejects(remove(me), { code: "failed-precondition" });

      assert.equal((await memberOf(household.hid, me))!.status, "active");
      assert.equal(await jobOf(me), undefined);
    });
  });

  describe("a sign-in that is not recent", () => {
    for (const [label, authTime] of [
      ["6 minutes ago", minutesAgo(6)],
      ["missing", null],
    ] as const) {
      it(`auth_time ${label}: unauthenticated, nothing changes`, async () => {
        const me = await newUser();
        const family = await seedFamily(me);
        await seedUserData(me, family.owned.hid);
        const households = [
          family.alone,
          family.owned,
          family.member,
          family.former,
        ];
        const before = await snapshotOf(me, households);

        await assert.rejects(remove(me, {}, authTime), {
          code: "unauthenticated",
          message: "Sign in again to continue.",
        });

        assert.deepEqual(await snapshotOf(me, households), before);
        assert.equal(await authUserExists(me), true);
        assert.equal(
          (await auditRowsOf(me))[0]!.failure_code,
          "unauthenticated",
        );
      });
    }
  });

  describe("an interrupted deletion", () => {
    it("Auth fails once: the tombstone and a running job stay, and a second call finishes it", async () => {
      const me = await newUser();
      const { alone, owned, member } = await seedFamily(me);
      const deleteUser = mock.method(getAuth(), "deleteUser");
      deleteUser.mock.mockImplementationOnce(() =>
        Promise.reject(new Error("Deadline exceeded")),
      );
      // Calls through: the Auth Emulator revokes the tokens.
      const revoke = mock.method(getAuth(), "revokeRefreshTokens");

      await assert.rejects(remove(me), {
        code: "internal",
        message: "Internal error.",
      });

      // The sessions end even though the Auth account is still there.
      assert.deepEqual(
        revoke.mock.calls.map((call) => call.arguments),
        [[me]],
      );

      assert.ok(
        (await userDoc(me).get()).get("deleted_at") instanceof Timestamp,
      );
      assert.equal((await memberOf(member.hid, me))!.status, "left");
      const running = (await jobOf(me))!;
      assert.equal(running.status, "running");
      assert.deepEqual(running.household_ids, [alone.hid]);
      const byHousehold = (
        a: { household_id: string },
        b: { household_id: string },
      ) => a.household_id.localeCompare(b.household_id);
      assert.deepEqual(
        [...(running.private_zones as { household_id: string }[])].sort(
          byHousehold,
        ),
        [
          { household_id: owned.hid, membership_id: owned.membershipIds.owner },
          { household_id: member.hid, membership_id: member.membershipIds.me },
        ].sort(byHousehold),
      );
      const failed = logs.find((entry) => entry.message === "command_failed")!;
      assert.equal(failed.severity, "ERROR");
      assert.equal(failed.error_type, "Error");
      assert.equal(await authUserExists(me), true);

      assert.deepEqual(await remove(me, {}, minutesAgo(30)), {});

      assert.equal((await jobOf(me))!.status, "done");
      assert.equal(await authUserExists(me), false);
      assert.deepEqual(await docsUnder(householdDoc(alone.hid)), []);
      assert.equal((await auditRowsOf(me)).length, 2);
      assertNoNames(logs);
    });

    it("the Auth account is already gone: a second call finishes the job", async () => {
      const me = await newUser();
      const { alone } = await seedFamily(me);
      const deleteUser = mock.method(getAuth(), "deleteUser");
      deleteUser.mock.mockImplementationOnce(() =>
        Promise.reject(new Error("Deadline exceeded")),
      );
      await assert.rejects(remove(me), { code: "internal" });
      assert.equal((await jobOf(me))!.status, "running");
      // As if the first run deleted the account and then stopped.
      await getAuth().deleteUser(me);
      assert.equal(await authUserExists(me), false);

      assert.deepEqual(await remove(me, {}, minutesAgo(30)), {});

      assert.equal((await jobOf(me))!.status, "done");
      assert.deepEqual(await docsUnder(householdDoc(alone.hid)), []);
    });

    it("a hard delete fails once: a second call finishes it", async () => {
      const me = await newUser();
      const { alone, member } = await seedFamily(me);
      await seedPrivateZone(member.hid, member.membershipIds.me!);
      const recursiveDelete = mock.method(getFirestore(), "recursiveDelete");
      recursiveDelete.mock.mockImplementationOnce(() =>
        Promise.reject(new Error("Deadline exceeded")),
      );

      await assert.rejects(remove(me), { code: "internal" });
      assert.equal((await jobOf(me))!.status, "running");

      assert.deepEqual(await remove(me, {}, null), {});

      assert.equal((await jobOf(me))!.status, "done");
      assert.deepEqual(
        await privateZoneDocs(member.hid, member.membershipIds.me!),
        [],
      );
      assert.deepEqual(await docsUnder(householdDoc(alone.hid)), []);
      assert.equal(await authUserExists(me), false);
    });

    it("a call after the job is done writes nothing but its audit row", async () => {
      const me = await newUser();
      await seedFamily(me);
      await remove(me);
      const job = await deleteAccountJobRef(getFirestore(), me).get();
      const user = await userDoc(me).get();

      assert.deepEqual(await remove(me, {}, null), {});

      const again = await deleteAccountJobRef(getFirestore(), me).get();
      assert.equal(again.updateTime?.toMillis(), job.updateTime?.toMillis());
      assert.equal(
        (await userDoc(me).get()).updateTime?.toMillis(),
        user.updateTime?.toMillis(),
      );
      const rows = await auditRowsOf(me);
      assert.equal(rows.length, 2);
      assert.ok(rows.every((row) => row.result === "succeeded"));
    });

    it("a household whose deleteHousehold job stopped is finished, not left behind", async () => {
      const me = await newUser();
      const stopped = await seedHousehold({
        owner: { role: "owner", uid: me },
        editor: { role: "editor" },
      });
      await seedPrivateZone(stopped.hid, stopped.membershipIds.owner!);
      await householdDoc(stopped.hid).update({ deleted_at: Timestamp.now() });
      const memberUids = Object.values(stopped.uids);
      for (const uid of memberUids) {
        await householdDoc(stopped.hid)
          .collection("members")
          .doc(uid)
          .update({ household_deleted_at: Timestamp.now() });
      }
      const householdJob = getFirestore()
        .collection("jobs")
        .doc(`delete_household:${stopped.hid}`);
      await householdJob.set({
        kind: "delete_household",
        household_id: stopped.hid,
        uid: me,
        member_uids: memberUids,
        status: "running",
        created_at: Timestamp.now(),
      });

      assert.deepEqual(await remove(me), {});

      assert.deepEqual(await docsUnder(householdDoc(stopped.hid)), []);
      assert.equal((await householdJob.get()).get("status"), "done");
      assert.equal((await jobOf(me))!.status, "done");
      assert.equal(await authUserExists(me), false);
    });

    it("a tombstone without a job: permission-denied", async () => {
      const me = await newUser();
      await userDoc(me).set({ deleted_at: Timestamp.now() });

      await assert.rejects(remove(me), { code: "permission-denied" });

      assert.equal(await jobOf(me), undefined);
      assert.equal(await authUserExists(me), true);
    });
  });

  it("a deleted account calling another Command: permission-denied, nothing written", async () => {
    const me = await newUser();
    await remove(me);
    const hid = uuidv7();

    await assert.rejects(
      callCreateHousehold(
        request(
          {
            household_id: hid,
            name: "Nhà mới",
            period_start_day: 1,
            main_currency: "VND",
            locale: "vi",
          },
          me,
        ),
      ),
      { code: "permission-denied" },
    );

    assert.equal((await householdDoc(hid).get()).exists, false);
  });

  it("a user without any household or user document", async () => {
    const me = await newUser();

    assert.deepEqual(await remove(me), {});

    assert.deepEqual(Object.keys((await userDoc(me).get()).data()!).sort(), [
      "deleted_at",
      "server_updated_at",
    ]);
    assert.equal(await authUserExists(me), false);
    assert.equal((await jobOf(me))!.status, "done");
  });

  describe("wrong data", () => {
    const hid = uuidv7();
    const tooMany = Object.fromEntries(
      Array.from({ length: MAX_NEW_OWNERS + 1 }, () => [uuidv7(), "u"]),
    );
    const cases: [string, unknown][] = [
      ["a missing new_owners", {}],
      ["an extra key", { new_owners: {}, confirm: true }],
      ["new_owners as an array", { new_owners: [] }],
      ["new_owners as null", { new_owners: null }],
      [
        "a key that is not a UUID v7",
        { new_owners: { "019a0000-0000-4000-8000-000000000001": "u" } },
      ],
      ["an upper-case key", { new_owners: { [hid.toUpperCase()]: "u" } }],
      ["an empty member uid", { new_owners: { [hid]: "" } }],
      ["a member uid with a slash", { new_owners: { [hid]: "a/b" } }],
      ["a member uid that is not a string", { new_owners: { [hid]: 7 } }],
      [`more than ${MAX_NEW_OWNERS} households`, { new_owners: tooMany }],
      ["no data", null],
    ];

    for (const [label, data] of cases) {
      it(`refuses ${label} with invalid-argument`, async () => {
        const caller = `caller-${uuidv7()}`;
        await assert.rejects(
          callDelete(request(data, caller, { authTime: minutesAgo(1) })),
          {
            code: "invalid-argument",
            message: "Invalid delete request.",
          },
        );
        assert.equal(
          (await auditRowsOf(caller))[0]!.failure_code,
          "invalid-argument",
        );
      });
    }

    it(`accepts up to ${MAX_NEW_OWNERS} households`, () => {
      const owners = Object.fromEntries(
        Array.from({ length: MAX_NEW_OWNERS }, () => [uuidv7(), "u"]),
      );
      assert.equal(
        parseDeleteAccountRequest({ new_owners: owners }).newOwners.size,
        MAX_NEW_OWNERS,
      );
      assert.deepEqual(
        [
          ...parseDeleteAccountRequest({ new_owners: { [hid]: "u1" } })
            .newOwners,
        ],
        [[hid, "u1"]],
      );
    });
  });

  it("refuses a caller who is not signed in, before any work", async () => {
    await assert.rejects(callDelete(request({ new_owners: {} })), {
      code: "unauthenticated",
    });
    assert.equal(logs.length, 1);
    assert.equal(logs[0]!.message, "command_rejected");
  });

  describe("chooseNewOwner", () => {
    const candidate = (
      uid: string,
      role: string,
      joinedAtMillis?: number,
      isChild = false,
    ): OwnerCandidate => ({
      uid,
      role,
      isChild,
      joinedAtMillis,
    });

    it("the editor who joined first, before an earlier viewer", () => {
      assert.equal(
        chooseNewOwner([
          candidate("v", "viewer", 1),
          candidate("e2", "editor", 30),
          candidate("e1", "editor", 20),
        ]),
        "e1",
      );
    });

    it("without an editor, the member who joined first; ties by uid; a missing time last", () => {
      assert.equal(
        chooseNewOwner([
          candidate("b", "viewer", 5),
          candidate("a", "viewer", 5),
        ]),
        "a",
      );
      assert.equal(
        chooseNewOwner([candidate("a", "viewer"), candidate("b", "viewer", 9)]),
        "b",
      );
    });

    it("never a child, nor an unknown role", () => {
      assert.equal(
        chooseNewOwner([
          candidate("c", "editor", 1, true),
          candidate("v", "viewer", 9),
        ]),
        "v",
      );
      assert.equal(
        chooseNewOwner([
          candidate("x", "admin", 1),
          candidate("c", "viewer", 1, true),
        ]),
        undefined,
      );
      assert.equal(chooseNewOwner([]), undefined);
    });
  });
});
