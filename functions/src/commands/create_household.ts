// `createHousehold` (Story 2.1, AD-5, AD-7, AD-23): creates a household with
// the caller as its owner, in one transaction:
// - `households/{hid}`: `id`, `name`, `owner_uid` (only a copy, AD-6),
//   `created_by`, `created_at`, `deleted_at: null`, `schema_version`;
// - `households/{hid}/members/{uid}`: `uid` (the collection-group query of
//   the app filters on it), `role: owner`, `status: active`, a new
//   `membership_id`, `write_locked`, `is_child`, `display_name`, `joined_at`;
// - `households/{hid}/memberships/{membership_id}`: `id`, `uid`, `status`,
//   `created_at`;
// - `households/{hid}/settings/period` (`start_day`) and
//   `households/{hid}/settings/currency` (`main_currency`);
// - the default categories in the caller's language
//   (`default_categories.ts`).
// `defineCommand` adds `server_updated_at` to each document and writes the
// audit row, which holds only IDs: never the household or category names
// (AD-15).
//
// The app generates `hid` (UUID v7) once per visit of S3 and sends the same
// one on "Thử lại", so the Command is idempotent on `hid`: a second call by
// the owner of that household returns the same IDs and writes no household
// document (`defineCommand` still writes its `succeeded` audit row, with no
// target IDs); a call for a household that is someone else's fails with
// `already-exists`.
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/https';
import { v7 as uuidv7 } from 'uuid';

import { defineCommand, type CommandAuth } from '../command/define_command.ts';
import { readMemberPlanChange, writePlanChange } from '../plan/entitlement_apply.ts';
import { defaultCategories, type CategoryLocale } from './default_categories.ts';
import { hasExactKeys, isOneOf, isPlainObject, runeLength, takeRunes, UUID_V7 } from './request_checks.ts';

/** Root collection of the households. */
export const HOUSEHOLDS_COLLECTION = 'households';

/** Longest household name, in code points, after trimming. */
export const HOUSEHOLD_NAME_MAX_LENGTH = 50;

/** Longest `display_name` copied from the caller's profile, in code points. */
export const DISPLAY_NAME_MAX_LENGTH = 50;

/** The main currencies S3 offers. */
export const MAIN_CURRENCIES = ['VND', 'USD', 'EUR'] as const;

/** `schema_version` of the documents this Command writes. */
export const HOUSEHOLD_SCHEMA_VERSION = 1;

const LOCALES = ['vi', 'en'] as const;
const REQUEST_KEYS = ['household_id', 'name', 'period_start_day', 'main_currency', 'locale'];

/** A checked `createHousehold` request. */
export interface CreateHouseholdRequest {
  readonly householdId: string;
  /** Trimmed, 1 to [HOUSEHOLD_NAME_MAX_LENGTH] code points. */
  readonly name: string;
  /** First day of a period, 1 to 28. */
  readonly periodStartDay: number;
  readonly mainCurrency: (typeof MAIN_CURRENCIES)[number];
  /** Language of the default categories. */
  readonly locale: CategoryLocale;
}

/** What `createHousehold` returns. */
export interface CreateHouseholdResponse {
  readonly household_id: string;
  readonly membership_id: string;
}

function invalid(): HttpsError {
  // A fixed message: the request data never goes back into the error.
  return new HttpsError('invalid-argument', 'Invalid household request.');
}

/**
 * Checks a `createHousehold` request: exactly `{household_id, name,
 * period_start_day, main_currency, locale}`. Throws `invalid-argument`
 * otherwise.
 */
export function parseCreateHouseholdRequest(data: unknown): CreateHouseholdRequest {
  if (!isPlainObject(data) || !hasExactKeys(data, REQUEST_KEYS)) throw invalid();
  const {
    household_id: householdId,
    name,
    period_start_day: periodStartDay,
    main_currency: mainCurrency,
    locale,
  } = data;
  if (typeof householdId !== 'string' || !UUID_V7.test(householdId)) throw invalid();
  if (typeof name !== 'string') throw invalid();
  const trimmed = name.trim();
  const length = runeLength(trimmed);
  if (length < 1 || length > HOUSEHOLD_NAME_MAX_LENGTH) throw invalid();
  if (
    typeof periodStartDay !== 'number' ||
    !Number.isInteger(periodStartDay) ||
    periodStartDay < 1 ||
    periodStartDay > 28
  ) {
    throw invalid();
  }
  if (!isOneOf(MAIN_CURRENCIES, mainCurrency) || !isOneOf(LOCALES, locale)) throw invalid();
  return { householdId, name: trimmed, periodStartDay, mainCurrency, locale };
}

/**
 * The `display_name` of the new member: the caller's profile name, trimmed
 * and cut to [DISPLAY_NAME_MAX_LENGTH] code points, or `null` when there is
 * none.
 */
export function displayNameOf(auth: CommandAuth): string | null {
  const name: unknown = (auth.token as unknown as Record<string, unknown>).name;
  if (typeof name !== 'string') return null;
  const trimmed = name.trim();
  return trimmed === '' ? null : takeRunes(trimmed, DISPLAY_NAME_MAX_LENGTH);
}

/** Creates a household with the caller as its owner. */
export const createHousehold = defineCommand<CreateHouseholdRequest, CreateHouseholdResponse>({
  name: 'createHousehold',
  parse: parseCreateHouseholdRequest,
  async handler({ auth, data, db, uid, writes, setHouseholdId }) {
    const hid = data.householdId;
    const householdRef = db.collection(HOUSEHOLDS_COLLECTION).doc(hid);
    const memberRef = householdRef.collection('members').doc(uid);
    const household = await writes.get(householdRef);
    const member = await writes.get(memberRef);

    if (household.exists) {
      const membershipId: unknown = member.get('membership_id');
      if (
        member.exists &&
        member.get('role') === 'owner' &&
        member.get('status') === 'active' &&
        typeof membershipId === 'string'
      ) {
        // A repeated call (for example "Thử lại" after a lost answer): no
        // household document is written, only the audit row, with no target
        // IDs.
        setHouseholdId(hid);
        return { household_id: hid, membership_id: membershipId };
      }
      throw new HttpsError('already-exists', 'The household already exists.');
    }

    setHouseholdId(hid);
    // The owner's unapplied plan sources apply here when this is their only
    // household (Story 18.1, AD-33).
    const planNow = new Date();
    const planChange = await readMemberPlanChange({
      db,
      writes,
      now: planNow,
      uid,
      hid,
      eligibleAfter: true,
      activeAfter: true,
    });
    const now = FieldValue.serverTimestamp();
    const membershipId = uuidv7();

    writes.create(householdRef, {
      id: hid,
      name: data.name,
      owner_uid: uid,
      created_by: uid,
      created_at: now,
      deleted_at: null,
      schema_version: HOUSEHOLD_SCHEMA_VERSION,
    });
    writes.create(memberRef, {
      uid,
      role: 'owner',
      status: 'active',
      membership_id: membershipId,
      write_locked: false,
      is_child: false,
      display_name: displayNameOf(auth),
      joined_at: now,
    });
    writes.create(householdRef.collection('memberships').doc(membershipId), {
      id: membershipId,
      uid,
      status: 'active',
      created_at: now,
    });
    const settings = householdRef.collection('settings');
    writes.create(settings.doc('period'), { start_day: data.periodStartDay });
    writes.create(settings.doc('currency'), { main_currency: data.mainCurrency });

    // The categories are ledger documents (Story 3.6): they carry the write
    // protocol of AD-12 so the app's sync reads them. One write ID for the
    // whole seed, like one client batch.
    const seedWriteId = uuidv7();
    // The rules take a client update only when its device-clock `edited_at`
    // is later than the stored one: a fixed past time, not the server time,
    // so the first edit works even on a phone whose clock lags.
    const seedEditedAt = Timestamp.fromMillis(0);
    const nextSortOrder = { expense: 0, income: 0 };
    for (const category of defaultCategories(data.locale)) {
      const id = uuidv7();
      const sortOrder = nextSortOrder[category.kind];
      nextSortOrder[category.kind] = sortOrder + 1;
      writes.create(householdRef.collection('categories').doc(id), {
        id,
        name: category.name,
        icon: category.icon,
        kind: category.kind,
        parent_id: null,
        sort_order: sortOrder,
        hidden: false,
        created_by: uid,
        created_at: now,
        edited_at: seedEditedAt,
        deleted_at: null,
        write_op: 'create',
        write_id: seedWriteId,
        updated_by: uid,
        schema_version: HOUSEHOLD_SCHEMA_VERSION,
      });
    }

    writePlanChange(db, writes, planChange, planNow);
    return { household_id: hid, membership_id: membershipId };
  },
});
