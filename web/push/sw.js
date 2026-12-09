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
//
// It also shows the announcements the product owner sends from Firebase
// Console to the topics `announcements_vi` / `announcements_en` (Story 12.9,
// FR-61, AD-29): a message with custom data `announcement_id` and an optional
// `route`. The title and body come from the message (`notification` or
// `data`). A tap opens the same-origin path that ALLOWED_PATHS lets through
// (the list of `parseAnnouncementRoute` in the app), otherwise `/home`; never
// another site. `/plan` opens `/home` until the paid-plan screen exists
// (PLAN_SCREEN_EXISTS, as `planScreenExists` in the app).
'use strict';

/** Where a tap goes, relative to the site root. */
const RECORD_PATH = '/transaction/new/expense?source=reminder';

/** The paths a tap on an announcement may open (AD-29). */
const ALLOWED_PATHS = ['/home', '/book', '/reports', '/accounts', '/plan'];

/** Whether the app has the paid-plan screen (P3). */
const PLAN_SCREEN_EXISTS = false;

/** An offering ID of `/plan?offering=<id>`. */
const OFFERING = /^[A-Za-z0-9_-]{1,64}$/;

/** An announcement ID, as in the app (`[a-z0-9_-]{1,40}`). */
const ANNOUNCEMENT_ID = /^[a-z0-9_-]{1,40}$/;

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
      const data =
        payload.data && typeof payload.data === 'object'
          ? { ...payload.data }
          : { ...payload };
      // A message composed in Firebase Console carries its text in
      // `notification`.
      const notification = payload.notification;
      if (notification && typeof notification === 'object') {
        if (typeof data.title !== 'string') data.title = notification.title;
        if (typeof data.body !== 'string') data.body = notification.body;
      }
      return data;
    }
  } catch (_) {
    // Not JSON: the fallback text is shown.
  }
  return {};
}

/** The ID of the announcement in [data], or `null` for any other message. */
function announcementId(data) {
  const id = data && data.announcement_id;
  return typeof id === 'string' && ANNOUNCEMENT_ID.test(id) ? id : null;
}

/**
 * The same-origin path an announcement tap opens for [route]: one of
 * ALLOWED_PATHS (`/plan` with a valid `offering` at most), otherwise `/home`.
 */
function announcementPath(route) {
  const home = '/home';
  if (typeof route !== 'string' || !route.startsWith('/')) return home;
  if (route.startsWith('//') || route.includes('\\')) return home;
  let url;
  try {
    url = new URL(route, 'https://placeholder.invalid');
  } catch (_) {
    return home;
  }
  if (url.origin !== 'https://placeholder.invalid' || url.hash) return home;
  if (route.split('?')[0].includes('%')) return home;
  if (!ALLOWED_PATHS.includes(url.pathname)) return home;
  const names = Array.from(new Set(Array.from(url.searchParams.keys())));
  if (names.length === 0) {
    if (route.includes('?')) return home;
    return url.pathname === '/plan' && !PLAN_SCREEN_EXISTS ? home : url.pathname;
  }
  const offerings = url.searchParams.getAll('offering');
  if (
    url.pathname !== '/plan' ||
    names.length !== 1 ||
    names[0] !== 'offering' ||
    offerings.length !== 1 ||
    !OFFERING.test(offerings[0])
  ) {
    return home;
  }
  return PLAN_SCREEN_EXISTS ? `/plan?offering=${offerings[0]}` : home;
}

self.addEventListener('install', () => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(self.clients.claim());
});

self.addEventListener('push', (event) => {
  const data = messageData(event);
  const id = announcementId(data);
  // A visible notification for every push is a browser rule (iOS drops the
  // subscription of a worker that shows none).
  event.waitUntil(
    self.registration.showNotification(text(data.title, FALLBACK_TITLE), {
      body: text(data.body, ''),
      icon: '/icons/Icon-192.png',
      tag: id === null ? NOTIFICATION_TAG : `announcement-${id}`,
      // Only an announcement carries data: the place of a reminder is fixed.
      ...(id === null ? {} : { data: { announcement_id: id, route: data.route } }),
    }),
  );
});

async function openPath(path) {
  const target = new URL(path, self.location.origin).href;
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
  const data = event.notification.data;
  // The place of a reminder is never taken from the message; an announcement
  // may name one of ALLOWED_PATHS, nothing else.
  const path =
    announcementId(data) === null ? RECORD_PATH : announcementPath(data.route);
  event.waitUntil(openPath(path));
});
