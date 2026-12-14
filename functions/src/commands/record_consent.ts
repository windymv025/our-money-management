// `recordConsent` (Story 1.6, AD-24): stores the user's consent as evidence,
// one `consents/{id}` document per purpose (`core`, `analytics`,
// `error_reports`; and `mcp`, Story 14.1, AD-26, recorded alone by a second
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
import { hasExactKeys, isOneOf, isPlainObject } from './request_checks.ts';

/** Root collection of the consent records. */
export const CONSENTS_COLLECTION = 'consents';

/** The purposes a user consents to, in the order the records are written. */
export const CONSENT_PURPOSES = ['core', 'analytics', 'error_reports'] as const;

/** One purpose of [CONSENT_PURPOSES]. */
export type ConsentPurpose = (typeof CONSENT_PURPOSES)[number];

/** The purpose of AI connections (MCP): asked on its own, when a member first creates a token. */
export const MCP_CONSENT_PURPOSE = 'mcp';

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

/** A checked `recordConsent` request. */
export interface ConsentRequest {
  readonly policyVersion: number;
  readonly locale: (typeof LOCALES)[number];
  readonly platform: (typeof PLATFORMS)[number];
  readonly appVersion: string;
  /** Whether each purpose was accepted; `core` is always `true`. Absent for an `mcp` request. */
  readonly choices?: Readonly<Record<ConsentPurpose, boolean>>;
  /** Set for the request that records the `mcp` consent alone. */
  readonly purpose?: typeof MCP_CONSENT_PURPOSE;
}

/** What `recordConsent` returns: the IDs of the records, in purpose order. */
export interface ConsentResponse {
  readonly consent_ids: string[];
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
 * Checks a `recordConsent` request: exactly `{policy_version, locale,
 * platform, app_version, choices: {core, analytics, error_reports}}`, with
 * `core` accepted. Throws `invalid-argument` otherwise.
 */
export function parseConsentRequest(data: unknown): ConsentRequest {
  if (isPlainObject(data) && hasExactKeys(data, MCP_REQUEST_KEYS)) return parseMcpConsentRequest(data);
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
  async handler({ data, db, uid, writes }) {
    const config = await writes.get(db.collection(APP_CONFIG_PATH.collection).doc(APP_CONFIG_PATH.id));
    if (data.policyVersion !== currentPolicyVersion(config.data())) {
      throw new HttpsError('failed-precondition', 'The terms changed. Consent again.');
    }
    const choices = data.choices;
    const records: [string, boolean][] =
      choices === undefined
        ? [[MCP_CONSENT_PURPOSE, true]]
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
      });
      return id;
    });
    return { consent_ids: ids };
  },
});
