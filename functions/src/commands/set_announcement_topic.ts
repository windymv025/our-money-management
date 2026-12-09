// `setAnnouncementTopic` (Story 12.9, FR-61, AD-5, AD-18, AD-29): puts one
// browser of the caller in, or takes it out of, the FCM topic of the
// announcements (`announcements_vi` or `announcements_en`), so the product
// owner can send a notification to everyone from Firebase Console. The
// Android app subscribes itself on the device and does not use this.
//
// The request is exactly `{device_id, enabled, language}`. The push token is
// never part of it: the Command reads it from the caller's own device
// document, `users/{uid}/devices/{device_id}` (uid from the sign-in), so one
// user can never subscribe another user's token. A device with no document or
// no token does nothing (`applied: false`).
//
// In the transaction: the device document gets `announcement_topic` (the
// topic it is in, removed when it is out), which only the server writes. After
// the commit ([CommandDefinition.afterCommit]) the topic calls run: the topic
// of the other language is always left, the topic of `language` is joined
// when `enabled`. Calling again with the same data changes nothing, so a
// client that asks again after an error is safe. A token FCM no longer knows
// is removed from the document. Nothing of the token goes into the audit row,
// the log or the response.
//
// No Command sends announcements: the owner composes them in Firebase
// Console.
import { getApps, initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';
import { getMessaging } from 'firebase-admin/messaging';
import { HttpsError } from 'firebase-functions/https';

import { defineCommand } from '../command/define_command.ts';
import { hasExactKeys, isOneOf, isPlainObject, UUID_V7 } from './request_checks.ts';

/** Languages of the announcements, one topic each. */
export const ANNOUNCEMENT_LANGUAGES = ['vi', 'en'] as const;

/** One language of [ANNOUNCEMENT_LANGUAGES]. */
export type AnnouncementLanguage = (typeof ANNOUNCEMENT_LANGUAGES)[number];

/** The topic of the announcements in [language]. */
export function announcementTopic(language: AnnouncementLanguage): string {
  return `announcements_${language}`;
}

const REQUEST_KEYS = ['device_id', 'enabled', 'language'];

/** FCM error codes that mean the token will never work again. */
const DEAD_TOKEN_CODES = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
]);

/** A checked `setAnnouncementTopic` request. */
export interface AnnouncementTopicRequest {
  readonly deviceId: string;
  readonly enabled: boolean;
  readonly language: AnnouncementLanguage;
}

/** What the Command returns: whether a token was found to act on. */
export interface AnnouncementTopicResponse {
  readonly applied: boolean;
}

/** The topic calls of FCM that the Command needs; throws the FCM error (with its `code`). */
export interface TopicMessaging {
  subscribe(token: string, topic: string): Promise<void>;
  unsubscribe(token: string, topic: string): Promise<void>;
}

function invalid(): HttpsError {
  // A fixed message: the request data never goes back into the error.
  return new HttpsError('invalid-argument', 'Invalid announcement topic request.');
}

/** Checks a request: exactly `{device_id, enabled, language}`. Throws `invalid-argument` otherwise. */
export function parseAnnouncementTopicRequest(data: unknown): AnnouncementTopicRequest {
  if (!isPlainObject(data) || !hasExactKeys(data, REQUEST_KEYS)) throw invalid();
  const { device_id: deviceId, enabled, language } = data;
  if (
    typeof deviceId !== 'string' ||
    !UUID_V7.test(deviceId) ||
    typeof enabled !== 'boolean' ||
    !isOneOf(ANNOUNCEMENT_LANGUAGES, language)
  ) {
    throw invalid();
  }
  return { deviceId, enabled, language };
}

let messagingOverride: TopicMessaging | undefined;

/** Replaces the FCM calls, for tests; pass `undefined` to use Firebase again. */
export function useTopicMessaging(messaging: TopicMessaging | undefined): void {
  messagingOverride = messaging;
}

/** Throws the first error of a topic management response, if any call failed. */
function throwFailure(response: { failureCount: number; errors: { error: { code: string } }[] }): void {
  if (response.failureCount > 0) {
    throw Object.assign(new Error('topic call failed'), { code: response.errors[0]?.error.code ?? 'unknown' });
  }
}

function adminMessaging(): TopicMessaging {
  return {
    async subscribe(token, topic) {
      throwFailure(await getMessaging().subscribeToTopic(token, topic));
    },
    async unsubscribe(token, topic) {
      throwFailure(await getMessaging().unsubscribeFromTopic(token, topic));
    },
  };
}

function errorCode(error: unknown): string {
  const code = (error as { code?: unknown } | null)?.code;
  return typeof code === 'string' ? code : 'unknown';
}

/** Puts the caller's browser in, or takes it out of, an announcement topic. */
export const setAnnouncementTopic = defineCommand<AnnouncementTopicRequest, AnnouncementTopicResponse>({
  name: 'setAnnouncementTopic',
  parse: parseAnnouncementTopicRequest,
  async handler({ data, db, uid, writes }) {
    const ref = db.collection('users').doc(uid).collection('devices').doc(data.deviceId);
    const device = await writes.get(ref);
    const token: unknown = device.get('push_token');
    if (!device.exists || typeof token !== 'string' || token.length === 0) return { applied: false };
    writes.update(ref, {
      announcement_topic: data.enabled ? announcementTopic(data.language) : FieldValue.delete(),
    });
    return { applied: true };
  },
  async afterCommit({ data, uid, result }) {
    if (!result.applied) return;
    const app = getApps().find((candidate) => candidate.name === '[DEFAULT]') ?? initializeApp();
    const ref = getFirestore(app).collection('users').doc(uid).collection('devices').doc(data.deviceId);
    const token: unknown = (await ref.get()).get('push_token');
    if (typeof token !== 'string' || token.length === 0) return;
    const messaging = messagingOverride ?? adminMessaging();
    const wanted = data.enabled ? announcementTopic(data.language) : undefined;
    try {
      for (const language of ANNOUNCEMENT_LANGUAGES) {
        const topic = announcementTopic(language);
        if (topic !== wanted) await messaging.unsubscribe(token, topic);
      }
      if (wanted !== undefined) await messaging.subscribe(token, wanted);
    } catch (error) {
      if (!DEAD_TOKEN_CODES.has(errorCode(error))) throw error;
      // The browser's token is gone for good: forget it (and its topic).
      // The device may be deleted at the same time (account deletion).
      await ref
        .set({ push_token: FieldValue.delete(), announcement_topic: FieldValue.delete() }, { merge: true })
        .catch(() => undefined);
    }
  },
});
