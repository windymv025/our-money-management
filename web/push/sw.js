// OurMoney Web Push worker (Story 12.3, FR-24): shows the daily bookkeeping
// reminder the server sends (`sendDueReminders`) and opens the app on tap.
//
// It lives in `push/`, so its scope is `/push/` and it never replaces the app
// shell worker of Story 1.9 (`/sw.js`, scope `/`). The browser registers it
// through `firebase_messaging` (`serviceWorkerScriptPath`).
//
// The server sends a data-only message: `title` and `body` in the language of
// the user, never an amount or a name (AD-15). The place the tap opens is
// fixed here and never taken from the message: the expense form of S11, which
// the app's router opens only after sign-in, consent, household, role and
// the app lock (AD-28).
'use strict';

/** Where a tap goes, relative to the site root. */
const RECORD_PATH = '/transaction/new/expense?source=reminder';

/** Shown when a message carries no readable text. */
const FALLBACK_TITLE = 'OurMoney';

/** At most this many characters of a title or body are shown. */
const MAX_TEXT_LENGTH = 200;

/** One notification at a time: a new reminder replaces the old one. */
const NOTIFICATION_TAG = 'daily-reminder';

function text(value, fallback) {
  if (typeof value !== 'string' || value.length === 0) return fallback;
  return value.slice(0, MAX_TEXT_LENGTH);
}

/** The `data` of a push message, or an empty object. */
function messageData(event) {
  try {
    const payload = event.data ? event.data.json() : null;
    if (payload && typeof payload === 'object') {
      return payload.data && typeof payload.data === 'object'
        ? payload.data
        : payload;
    }
  } catch (_) {
    // Not JSON: the fallback text is shown.
  }
  return {};
}

self.addEventListener('install', () => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(self.clients.claim());
});

self.addEventListener('push', (event) => {
  const data = messageData(event);
  // A visible notification for every push is a browser rule (iOS drops the
  // subscription of a worker that shows none).
  event.waitUntil(
    self.registration.showNotification(text(data.title, FALLBACK_TITLE), {
      body: text(data.body, ''),
      icon: '/icons/Icon-192.png',
      tag: NOTIFICATION_TAG,
    }),
  );
});

async function openRecordForm() {
  const target = new URL(RECORD_PATH, self.location.origin).href;
  const windows = await self.clients.matchAll({
    type: 'window',
    includeUncontrolled: true,
  });
  for (const client of windows) {
    if (new URL(client.url).origin !== self.location.origin) continue;
    try {
      const navigated = await client.navigate(target);
      await (navigated || client).focus();
      return;
    } catch (_) {
      // Cannot navigate this window (iOS): open a new one.
    }
  }
  await self.clients.openWindow(target);
}

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  event.waitUntil(openRecordForm());
});
