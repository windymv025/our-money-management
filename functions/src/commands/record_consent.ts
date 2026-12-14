// `recordConsent` (Story 1.6, AD-24): stores the user's consent as evidence,
// one `consents/{id}` document per purpose (`core`, `analytics`,
// `error_reports`; and `mcp`, Story 14.1, AD-26, `nutrition` and
// `nutrition_profile`, Story 21.2, AD-35, each recorded alone by its own
// request shape), each with who (`uid`), when (`server_time`, the server's
// clock), which terms (`policy_version`), and the language, platform and app
// version of the screen the user saw.
//
// Only this Command writes `consents` (firestore.rules); a client may read its
// own records. The current terms version is `config/app.policy_version`, read
// in the same transaction: a call for another version fails with
// `failed-precondition` and writes nothing. The audit row (written by
// `defineCommand`) holds only the three consent IDs.
import type { DocumentData } from 'firebase-admin/firestore';
import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/https';
import { v7 as uuidv7 } from 'uuid';

import { defineCommand } from '../command/define_command.ts';
import { requireHouseholdPermission } from '../command/household_access.ts';
import { hasExactKeys, isOneOf, isPlainObject, UUID_V7 } from './request_checks.ts';

/** Root collection of the consent records. */
export const CONSENTS_COLLECTION = 'consents';

/** The purposes a user consents to, in the order the records are written. */
export const CONSENT_PURPOSES = ['core', 'analytics', 'error_reports'] as const;

/** One purpose of [CONSENT_PURPOSES]. */
export type ConsentPurpose = (typeof CONSENT_PURPOSES)[number];

/** The purpose of AI connections (MCP): asked on its own, when a member first creates a token. */
export const MCP_CONSENT_PURPOSE = 'mcp';

/**
 * The purpose of the household owner turning on Ăn uống (AD-35): the owner
 * confirms that the household may store health data. Needs `manage_members`.
 */
export const NUTRITION_CONSENT_PURPOSE = 'nutrition';

/**
 * The purpose of a nutrition profile (AD-35): the person who creates it
 * confirms the consent of the person it is for. The owner or an editor who is
 * not write-locked (`record_transactions`).
 */
export const NUTRITION_PROFILE_CONSENT_PURPOSE = 'nutrition_profile';

/** The terms version when `config/app.policy_version` is missing or not valid. */
export const DEFAULT_POLICY_VERSION = 1;

/** Path of the app-wide settings document that holds `policy_version`. */
export const APP_CONFIG_PATH = { collection: 'config', id: 'app' } as const;

const LOCALES = ['vi', 'en'] as const;
const PLATFORMS = ['android', 'web'] as const;
const APP_VERSION = /^[0-9A-Za-z.+-]{1,32}$/;
const REQUEST_KEYS = ['app_version', 'choices', 'locale', 'platform', 'policy_version'];
const CHOICE_KEYS = ['analytics', 'core', 'error_reports'];
const MCP_REQUEST_KEYS = ['app_version', 'locale', 'platform', 'policy_version', 'purpose'];
const NUTRITION_REQUEST_KEYS = ['app_version', 'household_id', 'locale', 'platform', 'policy_version', 'purpose'];
const NUTRITION_PROFILE_REQUEST_KEYS = [
  ...NUTRITION_REQUEST_KEYS,
  'subject_is_self',
  'subject_profile_id',
];
/** Longest profile ID a request may name (the document IDs are UUIDs of 36 characters). */
const PROFILE_ID_MAX_LENGTH = 36;

/** A checked `recordConsent` request. */
export interface ConsentRequest {
  readonly policyVersion: number;
  readonly locale: (typeof LOCALES)[number];
  readonly platform: (typeof PLATFORMS)[number];
  readonly appVersion: string;
  /** Whether each purpose was accepted; `core` is always `true`. Absent for an `mcp` request. */
  readonly choices?: Readonly<Record<ConsentPurpose, boolean>>;
  /** Set for the request that records one of the single-purpose consents alone. */
  readonly purpose?:
    | typeof MCP_CONSENT_PURPOSE
    | typeof NUTRITION_CONSENT_PURPOSE
    | typeof NUTRITION_PROFILE_CONSENT_PURPOSE;
  /** The household of a `nutrition` or `nutrition_profile` request. */
  readonly householdId?: string;
  /** The profile a `nutrition_profile` consent is for. */
  readonly subjectProfileId?: string;
  /** Whether the profile is the caller's own, in a `nutrition_profile` request. */
  readonly subjectIsSelf?: boolean;
}

/** What `recordConsent` returns: the IDs of the records, in purpose order. */
export interface ConsentResponse {
  readonly consent_ids: string[];
  /** The one record of a `nutrition` or `nutrition_profile` request, for the document that cites it. */
  readonly consent_id?: string;
}

function invalid(): HttpsError {
  // A fixed message: the request data never goes back into the error.
  return new HttpsError('invalid-argument', 'Invalid consent request.');
}

function isPositiveInteger(value: unknown): value is number {
  return typeof value === 'number' && Number.isSafeInteger(value) && value > 0;
}

/** Checks the `mcp` request: `{policy_version, locale, platform, app_version, purpose: 'mcp'}`. */
function parseMcpConsentRequest(data: Record<string, unknown>): ConsentRequest {
  const { policy_version: policyVersion, locale, platform, app_version: appVersion, purpose } = data;
  if (
    purpose !== MCP_CONSENT_PURPOSE ||
    !isPositiveInteger(policyVersion) ||
    !isOneOf(LOCALES, locale) ||
    !isOneOf(PLATFORMS, platform) ||
    typeof appVersion !== 'string' ||
    !APP_VERSION.test(appVersion)
  ) {
    throw invalid();
  }
  return { policyVersion, locale, platform, appVersion, purpose };
}

/**
 * Checks a `nutrition` or `nutrition_profile` request: the `mcp` keys plus
 * `household_id` (a lowercase UUID v7) and, for a profile, `subject_profile_id`
 * (1 to 36 characters without `/`) and `subject_is_self` (a boolean).
 */
function parseNutritionConsentRequest(data: Record<string, unknown>): ConsentRequest {
  const { policy_version: policyVersion, locale, platform, app_version: appVersion, purpose } = data;
  const householdId = data.household_id;
  if (
    !isPositiveInteger(policyVersion) ||
    !isOneOf(LOCALES, locale) ||
    !isOneOf(PLATFORMS, platform) ||
    typeof appVersion !== 'string' ||
    !APP_VERSION.test(appVersion) ||
    typeof householdId !== 'string' ||
    !UUID_V7.test(householdId)
  ) {
    throw invalid();
  }
  if (purpose === NUTRITION_CONSENT_PURPOSE) {
    if (!hasExactKeys(data, NUTRITION_REQUEST_KEYS)) throw invalid();
    return { policyVersion, locale, platform, appVersion, purpose, householdId };
  }
  const subjectProfileId = data.subject_profile_id;
  const subjectIsSelf = data.subject_is_self;
  if (
    purpose !== NUTRITION_PROFILE_CONSENT_PURPOSE ||
    !hasExactKeys(data, NUTRITION_PROFILE_REQUEST_KEYS) ||
    typeof subjectProfileId !== 'string' ||
    subjectProfileId.length < 1 ||
    subjectProfileId.length > PROFILE_ID_MAX_LENGTH ||
    subjectProfileId.includes('/') ||
    typeof subjectIsSelf !== 'boolean'
  ) {
    throw invalid();
  }
  return { policyVersion, locale, platform, appVersion, purpose, householdId, subjectProfileId, subjectIsSelf };
}

/**
 * Checks a `recordConsent` request: exactly `{policy_version, locale,
 * platform, app_version, choices: {core, analytics, error_reports}}`, with
 * `core` accepted. Throws `invalid-argument` otherwise.
 */
export function parseConsentRequest(data: unknown): ConsentRequest {
  if (isPlainObject(data) && hasExactKeys(data, MCP_REQUEST_KEYS)) return parseMcpConsentRequest(data);
  if (
    isPlainObject(data) &&
    (data.purpose === NUTRITION_CONSENT_PURPOSE || data.purpose === NUTRITION_PROFILE_CONSENT_PURPOSE)
  ) {
    return parseNutritionConsentRequest(data);
  }
  if (!isPlainObject(data) || !hasExactKeys(data, REQUEST_KEYS)) throw invalid();
  const { policy_version: policyVersion, locale, platform, app_version: appVersion, choices } = data;
  if (
    !isPositiveInteger(policyVersion) ||
    !isOneOf(LOCALES, locale) ||
    !isOneOf(PLATFORMS, platform) ||
    typeof appVersion !== 'string' ||
    !APP_VERSION.test(appVersion) ||
    !isPlainObject(choices) ||
    !hasExactKeys(choices, CHOICE_KEYS)
  ) {
    throw invalid();
  }
  const { core, analytics, error_reports: errorReports } = choices;
  if (core !== true || typeof analytics !== 'boolean' || typeof errorReports !== 'boolean') {
    throw invalid();
  }
  return {
    policyVersion,
    locale,
    platform,
    appVersion,
    choices: { core, analytics, error_reports: errorReports },
  };
}

/**
 * The current terms version from the `config/app` data: `policy_version`
 * when it is a positive integer, otherwise [DEFAULT_POLICY_VERSION]. The app
 * reads it with the same rule (`policyVersionFrom`).
 */
export function currentPolicyVersion(config: DocumentData | undefined): number {
  const value: unknown = config?.policy_version;
  return isPositiveInteger(value) ? value : DEFAULT_POLICY_VERSION;
}

/** Records the caller's consent for the current terms version. */
export const recordConsent = defineCommand<ConsentRequest, ConsentResponse>({
  name: 'recordConsent',
  parse: parseConsentRequest,
  async handler({ data, db, uid, writes, setHouseholdId }) {
    const config = await writes.get(db.collection(APP_CONFIG_PATH.collection).doc(APP_CONFIG_PATH.id));
    if (data.policyVersion !== currentPolicyVersion(config.data())) {
      throw new HttpsError('failed-precondition', 'The terms changed. Consent again.');
    }
    const nutritionHouseholdId = data.householdId;
    if (nutritionHouseholdId !== undefined) {
      setHouseholdId(nutritionHouseholdId);
      // The owner turns the module on; the owner or an editor who may record creates a profile.
      await requireHouseholdPermission({
        db,
        writes,
        uid,
        householdId: nutritionHouseholdId,
        permission: data.purpose === NUTRITION_CONSENT_PURPOSE ? 'manage_members' : 'record_transactions',
      });
    }
    const choices = data.choices;
    const records: [string, boolean][] =
      choices === undefined
        ? [[data.purpose ?? MCP_CONSENT_PURPOSE, true]]
        : CONSENT_PURPOSES.map((purpose) => [purpose, choices[purpose]]);
    const ids = records.map(([purpose, accepted]) => {
      const id = uuidv7();
      writes.create(db.collection(CONSENTS_COLLECTION).doc(id), {
        id,
        uid,
        purpose,
        accepted,
        policy_version: data.policyVersion,
        locale: data.locale,
        platform: data.platform,
        app_version: data.appVersion,
        server_time: FieldValue.serverTimestamp(),
        ...(nutritionHouseholdId === undefined ? {} : { household_id: nutritionHouseholdId }),
        ...(data.subjectProfileId === undefined
          ? {}
          : { subject_profile_id: data.subjectProfileId, subject_is_self: data.subjectIsSelf }),
      });
      return id;
    });
    const consentId = ids[0];
    return nutritionHouseholdId === undefined || consentId === undefined
      ? { consent_ids: ids }
      : { consent_ids: ids, consent_id: consentId };
  },
});
